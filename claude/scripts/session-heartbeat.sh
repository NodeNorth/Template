#!/usr/bin/env bash
# session-heartbeat.sh — write/update a liveness+activity heartbeat for the current
# session (ADR-0014). Complements the Claude-managed ~/.claude/sessions/*.json (which
# only carries pid/cwd/status) with phase + last-command activity for monitoring.
#
# Usage:
#   session-heartbeat.sh beat [--phase P] [--cmd C] [--note N] [--session ID]
#   session-heartbeat.sh show [--json]
#   session-heartbeat.sh --help
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"
usage() { sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "session-heartbeat: $*" >&2; exit 2; }

cmd_beat() {
  local phase="" cmdv="" note="" session=""
  while [ $# -gt 0 ]; do case "$1" in
    --phase) phase="$2"; shift 2;; --cmd) cmdv="$2"; shift 2;;
    --note) note="$2"; shift 2;; --session) session="$2"; shift 2;;
    *) die "unknown flag: $1";; esac; done
  local pid
  if [ -n "$session" ]; then pid="$(coord_session_pid "$session")"; else session="$(coord_self_session)"; pid="$(coord_self_pid)"; fi
  local f; f="$HEARTBEATS_DIR/$(printf '%s' "$session" | tr -c 'A-Za-z0-9._-' '_').json"
  python3 - "$f.tmp.$$" "$session" "$pid" "$(coord_now)" "$phase" "$cmdv" "$note" "$(hostname)" "$PWD" <<'PY'
import json, sys
path, session, pid, ts, phase, cmdv, note, host, cwd = sys.argv[1:10]
json.dump({"session": session, "pid": (int(pid) if pid.isdigit() else None),
           "ts": int(ts), "phase": (phase or None), "last_command": (cmdv or None),
           "note": (note or None), "host": host, "cwd": cwd}, open(path, "w"), indent=2)
PY
  mv -f "$f.tmp.$$" "$f"
  echo "beat ${session:0:8} @ $(coord_now)${phase:+ phase=$phase}"
}

cmd_show() {
  local as_json=0; [ "${1:-}" = "--json" ] && as_json=1
  python3 - "$HEARTBEATS_DIR" "$(coord_now)" "$as_json" <<'PY'
import json, sys, os, glob
hd, now, as_json = sys.argv[1], int(sys.argv[2]), sys.argv[3] == "1"
def alive(pid):
    try: os.kill(int(pid),0); return True
    except Exception: return False
rows=[]
for f in sorted(glob.glob(os.path.join(hd,"*.json"))):
    try: d=json.load(open(f))
    except Exception: continue
    age=now-int(d.get("ts",now)); live=alive(d.get("pid")) if d.get("pid") else False
    state="active" if (live and age<300) else ("idle" if live else "DEAD")
    rows.append({**d,"age_s":age,"alive":live,"state":state})
if as_json: print(json.dumps(rows, indent=2)); sys.exit(0)
if not rows: print("No heartbeats."); sys.exit(0)
print(f"{'SESSION':10} {'STATE':7} {'AGE':>6} {'PHASE':14} LAST_COMMAND")
for r in rows:
    print(f"{str(r.get('session',''))[:8]:10} {r['state']:7} {r['age_s']:>5}s "
          f"{str(r.get('phase') or ''):14} {str(r.get('last_command') or '')[:40]}")
PY
}

main() {
  local cmd="${1:-}"; shift 2>/dev/null || true
  case "$cmd" in
    beat) cmd_beat "$@";; show) cmd_show "$@";;
    -h|--help|help|"") usage;;
    *) die "unknown command: $cmd (try --help)";;
  esac
}
main "$@"
