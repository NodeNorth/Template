#!/usr/bin/env bash
# session-preflight.sh — pre-edit conflict check for multi-session work (ADR-0014).
#
# Run BEFORE a session starts editing, to catch the cross-session collisions that
# cause the "≥5 sessions racing the git index" pain: a target file locked by another
# live session, another live session working the same repo, a git-index lock held
# elsewhere, or a stale ~/.git/index.lock from a crashed git op.
#
# Usage:
#   session-preflight.sh <repo-path> [file ...]
#   session-preflight.sh --help
#
# Exit: 0 clear · 2 usage · 3 conflict(s) detected
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"

usage() { sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
case "${1:-}" in -h|--help|help|"") usage; exit 0;; esac

REPO="$1"; shift || true
[ -d "$REPO" ] || { echo "session-preflight: repo path not found: $REPO" >&2; exit 2; }
REPO_ABS="$(cd "$REPO" && pwd)"
REPO_NAME="$(basename "$REPO_ABS")"
SELF="$(coord_self_session)"
CONFLICTS=0

echo "== Pre-flight: $REPO_NAME (session ${SELF:0:8}) =="

# 1. Target files locked by another live session?
LOCKS_JSON="$("$SCRIPT_DIR/session-lock.sh" list --json 2>/dev/null || echo '[]')"
for f in "$@"; do
  fabs="$(python3 -c 'import os,sys;print(os.path.abspath(sys.argv[1]))' "$f")"
  hit="$(python3 - "$LOCKS_JSON" "$fabs" "$SELF" <<'PY'
import json,sys
locks=json.loads(sys.argv[1] or "[]"); fabs,self_=sys.argv[2],sys.argv[3]
for l in locks:
    if l.get("type")=="file" and l.get("key")==fabs and not l.get("stale") and l.get("session")!=self_:
        print(l.get("session","")); break
PY
)"
  if [ -n "$hit" ]; then echo "  ✗ FILE LOCKED: $f (by live session ${hit:0:8})"; CONFLICTS=$((CONFLICTS+1));
  else echo "  ✓ file free: $f"; fi
done

# 2. git-index system lock held by another live session?
GIDX="$(python3 - "$LOCKS_JSON" "git-index:$REPO_NAME" "$SELF" <<'PY'
import json,sys
locks=json.loads(sys.argv[1] or "[]"); key,self_=sys.argv[2],sys.argv[3]
for l in locks:
    if l.get("type")=="system" and l.get("key")==key and not l.get("stale") and l.get("session")!=self_:
        print(l.get("session","")); break
PY
)"
[ -n "$GIDX" ] && { echo "  ✗ GIT-INDEX LOCK held by live session ${GIDX:0:8} (serialize your commit)"; CONFLICTS=$((CONFLICTS+1)); } || echo "  ✓ git-index lock free"

# 3. Stale .git/index.lock on disk?
if [ -e "$REPO_ABS/.git/index.lock" ]; then
  echo "  ⚠ $REPO_ABS/.git/index.lock exists — a git op is in progress or crashed."; CONFLICTS=$((CONFLICTS+1))
else echo "  ✓ no .git/index.lock"; fi

# 4. Other LIVE sessions whose cwd is inside this repo (advisory)?
SESS_JSON="$(coord_sessions_json)"
OTHERS="$(python3 - "$SESS_JSON" "$REPO_ABS" "$SELF" <<'PY'
import json,sys,os
sessions=json.loads(sys.argv[1] or "[]"); repo,self_=sys.argv[2],sys.argv[3]
for s in sessions:
    cwd=s.get("cwd") or ""
    if s.get("alive") and s.get("sessionId")!=self_ and (cwd==repo or cwd.startswith(repo+os.sep)):
        print(f"{(s.get('sessionId') or '')[:8]} {cwd}")
PY
)"
if [ -n "$OTHERS" ]; then echo "  ⚠ other live session(s) in this repo:"; echo "$OTHERS" | sed 's/^/      /';
else echo "  ✓ no other live session in this repo"; fi

echo
if [ "$CONFLICTS" -eq 0 ]; then echo "PASS — clear to edit."; exit 0;
else echo "CONFLICTS: $CONFLICTS. Resolve or coordinate before editing."; exit 3; fi
