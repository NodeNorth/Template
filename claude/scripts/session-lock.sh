#!/usr/bin/env bash
# session-lock.sh — cross-session file & system locks for the multi-session
# coordination layer (ADR-0014).
#
# Prevents two LIVE Claude/Codex sessions from editing the same file or operating
# the same infrastructure system (Cloudflare, Proxmox, deploy, secrets, git index)
# at the same time. Atomic mkdir-based lock (same convention as recipe-runner.sh),
# with TTL expiry and dead-holder reclaim so a crashed session never wedges a lock.
#
# This is a COOPERATION mechanism, not a security boundary: it only protects against
# well-behaved sessions that call it. Scripts/agents must opt in (see preflight).
#
# Usage:
#   session-lock.sh acquire <file|system> <key> [--ttl SECS] [--wp ID] [--note T] [--session ID]
#   session-lock.sh release <file|system> <key> [--force] [--session ID]
#   session-lock.sh list [--json]
#   session-lock.sh reap [--json]
#   session-lock.sh --help
#
# Keys:
#   file   <path>     — any path (normalized to an absolute path; need not exist yet)
#   system <name>     — cloudflare | proxmox | github-actions | deploy | secrets
#                       | git-index:<repo> | <any custom name>
#
# Exit codes: 0 ok · 2 usage error · 3 lock held by another live session · 4 internal
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"

DEFAULT_TTL_SYSTEM=7200   # 2h — infra ops are long
DEFAULT_TTL_FILE=1800     # 30m — file edits are short

usage() { sed -n '2,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

die()  { echo "session-lock: $*" >&2; exit 2; }

_abspath() { python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "$1"; }

# lockid for a (type,key) pair -> safe directory name
_lockid() {
  local type="$1" key="$2"
  case "$type" in
    file)
      local abs; abs="$(_abspath "$key")"
      local h; h="$(printf '%s' "$abs" | shasum | awk '{print $1}')"
      printf 'file__%s' "$h"
      ;;
    system)
      local san; san="$(printf '%s' "$key" | tr -c 'A-Za-z0-9._-' '_')"
      printf 'system__%s' "$san"
      ;;
    *) die "type must be 'file' or 'system' (got '$type')";;
  esac
}

_keydisplay() {
  local type="$1" key="$2"
  case "$type" in file) _abspath "$key";; *) printf '%s' "$key";; esac
}

_write_meta() {  # $1=lockdir $2=type $3=keydisp $4=session $5=pid $6=ttl $7=wp $8=note
  local lockdir="$1" type="$2" keydisp="$3" session="$4" pid="$5" ttl="$6" wp="$7" note="$8"
  local now; now="$(coord_now)"
  python3 - "$lockdir/meta.json" "$type" "$keydisp" "$session" "$pid" "$now" "$ttl" "$wp" "$note" "$(hostname)" <<'PY'
import json, sys
(path, type_, keydisp, session, pid, now, ttl, wp, note, host) = sys.argv[1:11]
now = int(now); ttl = int(ttl)
json.dump({
    "type": type_, "key": keydisp, "session": session,
    "pid": (int(pid) if pid.isdigit() else None),
    "acquired_at": now, "ttl": ttl, "expires_at": now + ttl,
    "wp": (wp or None), "note": (note or None), "host": host,
}, open(path, "w"), indent=2)
PY
}

# Is the lock at $1 reclaimable? (holder dead OR expired) -> exit 0 if yes
_reclaimable() {
  local lockdir="$1"
  [ -f "$lockdir/meta.json" ] || return 0   # malformed/empty lock dir => reclaim
  python3 - "$lockdir/meta.json" "$(coord_now)" <<'PY'
import json, sys, os
try:
    d = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(0)            # unreadable -> reclaimable
now = int(sys.argv[2])
pid = d.get("pid")
alive = False
try:
    if pid:
        os.kill(int(pid), 0); alive = True
except Exception:
    alive = False
expired = now > int(d.get("expires_at", 0))
sys.exit(0 if (not alive or expired) else 1)
PY
}

_holder_session() { python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("session",""))' "$1/meta.json" 2>/dev/null || true; }

cmd_acquire() {
  local type="${1:-}" key="${2:-}"; shift 2 2>/dev/null || die "acquire needs <type> <key>"
  [ -n "$type" ] && [ -n "$key" ] || die "acquire needs <type> <key>"
  local ttl="" wp="" note="" session=""
  while [ $# -gt 0 ]; do case "$1" in
    --ttl) ttl="$2"; shift 2;; --wp) wp="$2"; shift 2;;
    --note) note="$2"; shift 2;; --session) session="$2"; shift 2;;
    *) die "unknown flag: $1";; esac; done
  [ -z "$ttl" ] && { [ "$type" = system ] && ttl=$DEFAULT_TTL_SYSTEM || ttl=$DEFAULT_TTL_FILE; }
  local pid
  if [ -n "$session" ]; then pid="$(coord_session_pid "$session")"; else session="$(coord_self_session)"; pid="$(coord_self_pid)"; fi

  local lockid lockdir keydisp
  lockid="$(_lockid "$type" "$key")"; lockdir="$LOCKS_DIR/$lockid.lock"
  keydisp="$(_keydisplay "$type" "$key")"

  if mkdir "$lockdir" 2>/dev/null; then
    _write_meta "$lockdir" "$type" "$keydisp" "$session" "$pid" "$ttl" "$wp" "$note"
    echo "ACQUIRED $type:$keydisp (session ${session:0:8}, ttl ${ttl}s)"; return 0
  fi
  # Lock exists. Self-held? -> refresh. Reclaimable? -> take over. Else -> blocked.
  local holder; holder="$(_holder_session "$lockdir")"
  if [ -n "$holder" ] && [ "$holder" = "$session" ]; then
    _write_meta "$lockdir" "$type" "$keydisp" "$session" "$pid" "$ttl" "$wp" "$note"
    echo "REFRESHED $type:$keydisp (already held by this session)"; return 0
  fi
  if _reclaimable "$lockdir"; then
    rm -rf "$lockdir"
    if mkdir "$lockdir" 2>/dev/null; then
      _write_meta "$lockdir" "$type" "$keydisp" "$session" "$pid" "$ttl" "$wp" "$note"
      echo "ACQUIRED $type:$keydisp (reclaimed stale lock from ${holder:0:8})"; return 0
    fi
  fi
  echo "BLOCKED $type:$keydisp — held by live session ${holder:0:8}" >&2
  [ -f "$lockdir/meta.json" ] && cat "$lockdir/meta.json" >&2
  return 3
}

cmd_release() {
  local type="${1:-}" key="${2:-}"; shift 2 2>/dev/null || die "release needs <type> <key>"
  [ -n "$type" ] && [ -n "$key" ] || die "release needs <type> <key>"
  local force=0 session=""
  while [ $# -gt 0 ]; do case "$1" in
    --force) force=1; shift;; --session) session="$2"; shift 2;;
    *) die "unknown flag: $1";; esac; done
  [ -n "$session" ] || session="$(coord_self_session)"
  local lockid lockdir; lockid="$(_lockid "$type" "$key")"; lockdir="$LOCKS_DIR/$lockid.lock"
  [ -d "$lockdir" ] || { echo "FREE $type:$key (already released)"; return 0; }
  local holder; holder="$(_holder_session "$lockdir")"
  if [ "$force" -eq 0 ] && [ -n "$holder" ] && [ "$holder" != "$session" ] && coord_session_live "$holder"; then
    echo "REFUSED — held by another live session ${holder:0:8}; use --force to override" >&2; return 3
  fi
  rm -rf "$lockdir"; echo "RELEASED $type:$key"; return 0
}

cmd_list() {
  local as_json=0; [ "${1:-}" = "--json" ] && as_json=1
  python3 - "$LOCKS_DIR" "$(coord_now)" "$as_json" "$SESSIONS_DIR" <<'PY'
import json, sys, os, glob
locks_dir, now, as_json, sd = sys.argv[1], int(sys.argv[2]), sys.argv[3] == "1", sys.argv[4]
def alive(pid):
    try: os.kill(int(pid),0); return True
    except Exception: return False
rows=[]
for d in sorted(glob.glob(os.path.join(locks_dir, "*.lock"))):
    m=os.path.join(d,"meta.json")
    try: meta=json.load(open(m))
    except Exception: meta={"key":os.path.basename(d),"session":"?","pid":None,"acquired_at":now,"ttl":0,"expires_at":0,"type":"?"}
    age=now-int(meta.get("acquired_at",now)); rem=int(meta.get("expires_at",0))-now
    live=alive(meta.get("pid")) if meta.get("pid") else False
    rows.append({**meta,"age_s":age,"ttl_remaining_s":rem,"holder_alive":live,
                 "stale":(not live) or rem<0})
if as_json:
    print(json.dumps(rows, indent=2)); sys.exit(0)
if not rows:
    print("No active locks."); sys.exit(0)
print(f"{'TYPE':7} {'KEY':45} {'SESSION':10} {'AGE':>6} {'TTL_LEFT':>9} STATE")
for r in rows:
    key=str(r.get('key',''))[-44:]
    state = "STALE" if r["stale"] else "live"
    print(f"{r.get('type','?'):7} {key:45} {str(r.get('session',''))[:8]:10} "
          f"{r['age_s']:>5}s {r['ttl_remaining_s']:>8}s {state}")
PY
}

cmd_reap() {
  local as_json=0; [ "${1:-}" = "--json" ] && as_json=1
  local reaped=()
  for lockdir in "$LOCKS_DIR"/*.lock; do
    [ -d "$lockdir" ] || continue
    if _reclaimable "$lockdir"; then
      local disp; disp="$(_holder_session "$lockdir")"
      rm -rf "$lockdir"; reaped+=("$(basename "$lockdir") (was ${disp:0:8})")
    fi
  done
  if [ "$as_json" -eq 1 ]; then
    printf '%s\n' "${reaped[@]:-}" | python3 -c 'import sys,json; print(json.dumps([l for l in sys.stdin.read().splitlines() if l]))'
  else
    if [ "${#reaped[@]}" -eq 0 ]; then echo "No stale locks to reap."; else
      echo "Reaped ${#reaped[@]} stale lock(s):"; printf '  - %s\n' "${reaped[@]}"; fi
  fi
}

main() {
  local cmd="${1:-}"; shift 2>/dev/null || true
  case "$cmd" in
    acquire) cmd_acquire "$@";;
    release) cmd_release "$@";;
    list)    cmd_list "$@";;
    reap)    cmd_reap "$@";;
    -h|--help|help|"") usage;;
    *) die "unknown command: $cmd (try --help)";;
  esac
}
main "$@"
