#!/usr/bin/env bash
# session-claim.sh — cross-session claims on queue work-packages (ADR-0014).
#
# A claim reserves a queue WP for ONE live session so two sessions don't both pick
# up the same work. Unlike a lock, a claim has no TTL — it lasts until released or
# until the holding session dies (then it's reclaimable). Advisory/cooperative,
# layered on top of the existing queue.sh (does not modify the queue itself).
#
# Usage:
#   session-claim.sh claim   <wp-id> [--note TEXT] [--session ID]
#   session-claim.sh release <wp-id> [--force] [--session ID]
#   session-claim.sh list [--json]
#   session-claim.sh reap [--json]
#   session-claim.sh --help
#
# Exit codes: 0 ok · 2 usage · 3 claimed by another live session
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"

usage() { sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "session-claim: $*" >&2; exit 2; }

_claimfile() { printf '%s/%s.json' "$CLAIMS_DIR" "$(printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '_')"; }
_holder()    { python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("session",""))' "$1" 2>/dev/null || true; }

_write_claim() {  # $1=file $2=wp $3=session $4=pid $5=note
  local tmp="$1.tmp.$$"
  python3 - "$tmp" "$2" "$3" "$4" "$5" "$(coord_now)" "$(hostname)" <<'PY'
import json, sys
path, wp, session, pid, note, now, host = sys.argv[1:8]
json.dump({"wp": wp, "session": session,
           "pid": (int(pid) if pid.isdigit() else None),
           "claimed_at": int(now), "note": (note or None), "host": host},
          open(path, "w"), indent=2)
PY
  mv -f "$tmp" "$1"   # atomic rename
}

cmd_claim() {
  local wp="${1:-}"; shift 2>/dev/null || true
  [ -n "$wp" ] || die "claim needs <wp-id>"
  local note="" session=""
  while [ $# -gt 0 ]; do case "$1" in
    --note) note="$2"; shift 2;; --session) session="$2"; shift 2;;
    *) die "unknown flag: $1";; esac; done
  local pid
  if [ -n "$session" ]; then pid="$(coord_session_pid "$session")"; else session="$(coord_self_session)"; pid="$(coord_self_pid)"; fi
  local f; f="$(_claimfile "$wp")"
  if [ -f "$f" ]; then
    local h; h="$(_holder "$f")"
    if [ "$h" = "$session" ]; then _write_claim "$f" "$wp" "$session" "$pid" "$note"; echo "REFRESHED claim $wp"; return 0; fi
    if [ -n "$h" ] && coord_session_live "$h"; then
      echo "BLOCKED claim $wp — held by live session ${h:0:8}" >&2; cat "$f" >&2; return 3
    fi
    echo "(reclaiming stale claim from ${h:0:8})"
  fi
  _write_claim "$f" "$wp" "$session" "$pid" "$note"
  echo "CLAIMED $wp (session ${session:0:8})"
}

cmd_release() {
  local wp="${1:-}"; shift 2>/dev/null || true
  [ -n "$wp" ] || die "release needs <wp-id>"
  local force=0 session=""
  while [ $# -gt 0 ]; do case "$1" in
    --force) force=1; shift;; --session) session="$2"; shift 2;;
    *) die "unknown flag: $1";; esac; done
  [ -n "$session" ] || session="$(coord_self_session)"
  local f; f="$(_claimfile "$wp")"
  [ -f "$f" ] || { echo "UNCLAIMED $wp (already free)"; return 0; }
  local h; h="$(_holder "$f")"
  if [ "$force" -eq 0 ] && [ -n "$h" ] && [ "$h" != "$session" ] && coord_session_live "$h"; then
    echo "REFUSED — $wp held by another live session ${h:0:8}; use --force" >&2; return 3
  fi
  rm -f "$f"; echo "RELEASED claim $wp"
}

cmd_list() {
  local as_json=0; [ "${1:-}" = "--json" ] && as_json=1
  python3 - "$CLAIMS_DIR" "$as_json" <<'PY'
import json, sys, os, glob
cd, as_json = sys.argv[1], sys.argv[2] == "1"
def alive(pid):
    try: os.kill(int(pid),0); return True
    except Exception: return False
rows=[]
for f in sorted(glob.glob(os.path.join(cd, "*.json"))):
    try: d=json.load(open(f))
    except Exception: continue
    live=alive(d.get("pid")) if d.get("pid") else False
    rows.append({**d,"holder_alive":live})
if as_json: print(json.dumps(rows, indent=2)); sys.exit(0)
if not rows: print("No active claims."); sys.exit(0)
print(f"{'WP':20} {'SESSION':10} {'HOLDER':8} NOTE")
for r in rows:
    print(f"{str(r.get('wp','')):20} {str(r.get('session',''))[:8]:10} "
          f"{'live' if r['holder_alive'] else 'DEAD':8} {r.get('note') or ''}")
PY
}

cmd_reap() {
  local as_json=0; [ "${1:-}" = "--json" ] && as_json=1
  local reaped=()
  for f in "$CLAIMS_DIR"/*.json; do
    [ -f "$f" ] || continue
    local h; h="$(_holder "$f")"
    if [ -z "$h" ] || ! coord_session_live "$h"; then rm -f "$f"; reaped+=("$(basename "$f" .json) (was ${h:0:8})"); fi
  done
  if [ "$as_json" -eq 1 ]; then
    printf '%s\n' "${reaped[@]:-}" | python3 -c 'import sys,json;print(json.dumps([l for l in sys.stdin.read().splitlines() if l]))'
  else
    if [ "${#reaped[@]}" -eq 0 ]; then echo "No stale claims to reap."; else
      echo "Reaped ${#reaped[@]} stale claim(s):"; printf '  - %s\n' "${reaped[@]}"; fi
  fi
}

main() {
  local cmd="${1:-}"; shift 2>/dev/null || true
  case "$cmd" in
    claim) cmd_claim "$@";; release) cmd_release "$@";;
    list) cmd_list "$@";; reap) cmd_reap "$@";;
    -h|--help|help|"") usage;;
    *) die "unknown command: $cmd (try --help)";;
  esac
}
main "$@"
