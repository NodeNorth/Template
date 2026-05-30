#!/usr/bin/env bash
# coord-common.sh — shared helpers for the multi-session coordination layer.
#
# SOURCE this file; do not execute it. No external deps beyond `bash`, `python3`
# (stdlib json only — no PyYAML/venv needed), and standard POSIX utils.
#
# Provides: state paths, epoch helper, pid liveness, session registry queries,
# and robust "which session am I?" resolution via parent-process-chain walk.
#
# Part of the multi-session coordination layer (ADR-0014). Reuses the atomic
# mkdir-lock convention from recipe-runner.sh.

# ---- state paths (overridable for tests) -----------------------------------
COORD_DIR="${COORD_DIR:-$HOME/.claude/queue/coord}"
SESSIONS_DIR="${SESSIONS_DIR:-$HOME/.claude/sessions}"
LOCKS_DIR="$COORD_DIR/locks"
CLAIMS_DIR="$COORD_DIR/claims"
HEARTBEATS_DIR="$COORD_DIR/heartbeats"

mkdir -p "$LOCKS_DIR" "$CLAIMS_DIR" "$HEARTBEATS_DIR" 2>/dev/null || true

# ---- basic helpers ----------------------------------------------------------
coord_now() { date +%s; }

# coord_pid_alive <pid> -> exit 0 if the pid is a live process
coord_pid_alive() {
  local pid="${1:-}"
  [ -n "$pid" ] || return 1
  case "$pid" in (*[!0-9]*) return 1;; esac
  kill -0 "$pid" 2>/dev/null
}

# coord_session_pid <sessionId> -> echo the recorded pid for a session (empty if none)
coord_session_pid() {
  local sid="${1:-}"
  [ -n "$sid" ] || return 0
  python3 - "$SESSIONS_DIR" "$sid" <<'PY' 2>/dev/null
import json, sys, os, glob
sd, sid = sys.argv[1], sys.argv[2]
for f in glob.glob(os.path.join(sd, "*.json")):
    try:
        d = json.load(open(f))
    except Exception:
        continue
    if d.get("sessionId") == sid:
        print(d.get("pid", "") or "")
        break
PY
}

# coord_session_live <sessionId> -> exit 0 if that session's recorded pid is alive
coord_session_live() {
  local pid; pid="$(coord_session_pid "$1")"
  coord_pid_alive "$pid"
}

# coord_sessions_json -> JSON array of every known session with liveness computed.
# Fields: sessionId, pid, cwd, status, updatedAt (epoch ms), alive (bool).
coord_sessions_json() {
  python3 - "$SESSIONS_DIR" <<'PY' 2>/dev/null
import json, sys, os, glob
sd = sys.argv[1]
out = []
for f in sorted(glob.glob(os.path.join(sd, "*.json"))):
    try:
        d = json.load(open(f))
    except Exception:
        continue
    pid = d.get("pid")
    alive = False
    try:
        if pid:
            os.kill(int(pid), 0)
            alive = True
    except Exception:
        alive = False
    out.append({
        "sessionId": d.get("sessionId"),
        "pid": pid,
        "cwd": d.get("cwd"),
        "status": d.get("status"),
        "updatedAt": d.get("updatedAt"),
        "alive": alive,
    })
print(json.dumps(out))
PY
}

# coord_self_session -> echo the current session id.
# Resolution order:
#   1. $COORD_SESSION override (explicit, used in tests / non-interactive).
#   2. Walk the parent-process chain from $$ upward; the first pid that matches a
#      pid recorded in a session JSON wins (this is the `claude` process that owns
#      this shell). Robust even with multiple concurrent sessions.
#   3. Fallback: newest busy session, else newest session.
#   4. Last resort: a synthetic id tied to the controlling pid (never empty).
coord_self_session() {
  if [ -n "${COORD_SESSION:-}" ]; then printf '%s' "$COORD_SESSION"; return 0; fi
  local pid=$$ guard=0 sid
  while [ -n "$pid" ] && [ "$pid" -gt 1 ] 2>/dev/null && [ "$guard" -lt 50 ]; do
    sid="$(python3 - "$SESSIONS_DIR" "$pid" <<'PY' 2>/dev/null
import json, sys, os, glob
sd, target = sys.argv[1], sys.argv[2]
for f in glob.glob(os.path.join(sd, "*.json")):
    try:
        d = json.load(open(f))
    except Exception:
        continue
    if str(d.get("pid")) == str(target):
        print(d.get("sessionId", "") or "")
        break
PY
)"
    if [ -n "$sid" ]; then printf '%s' "$sid"; return 0; fi
    pid="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
    guard=$((guard + 1))
  done
  # Fallback: newest busy, else newest, else synthetic.
  sid="$(python3 - "$SESSIONS_DIR" <<'PY' 2>/dev/null
import json, sys, os, glob
sd = sys.argv[1]
rows = []
for f in glob.glob(os.path.join(sd, "*.json")):
    try:
        d = json.load(open(f))
    except Exception:
        continue
    rows.append(d)
busy = [d for d in rows if d.get("status") == "busy"]
pool = busy or rows
if pool:
    pool.sort(key=lambda d: d.get("updatedAt", 0), reverse=True)
    print(pool[0].get("sessionId", "") or "")
PY
)"
  if [ -n "$sid" ]; then printf '%s' "$sid"; return 0; fi
  printf 'unknown-%s' "$$"
}

# coord_self_pid -> the live `claude` pid owning this shell (for heartbeat liveness).
# Mirrors coord_self_session's walk but returns the matched pid.
coord_self_pid() {
  if [ -n "${COORD_SELF_PID:-}" ]; then printf '%s' "$COORD_SELF_PID"; return 0; fi
  local pid=$$ guard=0 match
  while [ -n "$pid" ] && [ "$pid" -gt 1 ] 2>/dev/null && [ "$guard" -lt 50 ]; do
    match="$(python3 - "$SESSIONS_DIR" "$pid" <<'PY' 2>/dev/null
import json, sys, os, glob
sd, target = sys.argv[1], sys.argv[2]
for f in glob.glob(os.path.join(sd, "*.json")):
    try:
        d = json.load(open(f))
    except Exception:
        continue
    if str(d.get("pid")) == str(target):
        print(target); break
PY
)"
    if [ -n "$match" ]; then printf '%s' "$match"; return 0; fi
    pid="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
    guard=$((guard + 1))
  done
  printf '%s' "$$"
}

# coord_json_escape <string> -> emit a JSON-safe string (no surrounding quotes)
coord_json_escape() {
  python3 -c 'import json,sys; print(json.dumps(sys.argv[1])[1:-1])' "$1" 2>/dev/null
}
