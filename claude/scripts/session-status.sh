#!/usr/bin/env bash
# session-status.sh — read-only multi-session monitor + orphan reaper (ADR-0014).
#
# Unifies the coordination state into one view: live sessions (with heartbeat
# activity), held file/system locks, queue claims, and orphan warnings (state held
# by a dead session). No tmux dependency — liveness comes from session pids.
#
# Usage:
#   session-status.sh            # human-readable roll-up
#   session-status.sh --json     # machine-readable combined state
#   session-status.sh --reap     # release locks/claims held by dead sessions, then show
#   session-status.sh --help
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"

usage() { sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

MODE="text"
case "${1:-}" in
  --json) MODE="json";;
  --reap) MODE="reap";;
  -h|--help|help) usage; exit 0;;
  "") ;;
  *) echo "session-status: unknown arg $1 (try --help)" >&2; exit 2;;
esac

if [ "$MODE" = "reap" ]; then
  echo "== Reaping orphaned state (dead-session locks + claims) =="
  "$SCRIPT_DIR/session-lock.sh" reap
  "$SCRIPT_DIR/session-claim.sh" reap
  echo
fi

SESSIONS="$(coord_sessions_json)"
HEARTBEATS="$("$SCRIPT_DIR/session-heartbeat.sh" show --json 2>/dev/null || echo '[]')"
LOCKS="$("$SCRIPT_DIR/session-lock.sh" list --json 2>/dev/null || echo '[]')"
CLAIMS="$("$SCRIPT_DIR/session-claim.sh" list --json 2>/dev/null || echo '[]')"

python3 - "$MODE" "$SESSIONS" "$HEARTBEATS" "$LOCKS" "$CLAIMS" <<'PY'
import json, sys
mode = sys.argv[1]
sessions = json.loads(sys.argv[2] or "[]")
beats    = json.loads(sys.argv[3] or "[]")
locks    = json.loads(sys.argv[4] or "[]")
claims   = json.loads(sys.argv[5] or "[]")

beat_by = {b.get("session"): b for b in beats}
live_sessions = {s.get("sessionId") for s in sessions if s.get("alive")}

orphan_locks  = [l for l in locks if l.get("stale")]
orphan_claims = [c for c in claims if not c.get("holder_alive")]

if mode == "json":
    print(json.dumps({
        "sessions": sessions, "heartbeats": beats,
        "locks": locks, "claims": claims,
        "orphans": {"locks": orphan_locks, "claims": orphan_claims},
    }, indent=2))
    sys.exit(0)

def short(x, n=8): return str(x or "")[:n]

print("== SESSIONS ==")
if not sessions: print("  (none registered)")
for s in sessions:
    b = beat_by.get(s.get("sessionId"), {})
    phase = b.get("phase") or "-"
    state = "LIVE" if s.get("alive") else "dead"
    print(f"  {short(s.get('sessionId')):8}  {state:4}  pid={str(s.get('pid')):>6}  "
          f"{(s.get('status') or '-'):6}  phase={phase}  cwd={s.get('cwd')}")

print("\n== LOCKS ==")
if not locks: print("  (none)")
for l in locks:
    flag = "  ⚠ STALE" if l.get("stale") else ""
    print(f"  {l.get('type','?'):6} {str(l.get('key',''))[-50:]:50} "
          f"{short(l.get('session')):8} ttl_left={l.get('ttl_remaining_s')}s{flag}")

print("\n== CLAIMS ==")
if not claims: print("  (none)")
for c in claims:
    flag = "  ⚠ ORPHAN" if not c.get("holder_alive") else ""
    print(f"  {str(c.get('wp','')):20} {short(c.get('session')):8} "
          f"{c.get('note') or ''}{flag}")

if orphan_locks or orphan_claims:
    print(f"\n⚠ ORPHANS: {len(orphan_locks)} lock(s), {len(orphan_claims)} claim(s) "
          f"held by dead sessions. Run: session-status.sh --reap")
else:
    print("\n✓ No orphaned locks or claims.")
PY
