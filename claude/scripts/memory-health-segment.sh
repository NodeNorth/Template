#!/usr/bin/env bash
# memory-health-segment.sh — statusline segment for the memory / doc-context
# health score. Prints a single colored token "mem <score>" (no trailing
# newline) for embedding in model-indicator.sh.
#
# Read-mostly + fast: serves a cached score and refreshes it in the background
# at most once per TTL, so the statusline never blocks on the Python scan.
# Prints NOTHING (exit 0) if the memory-system repo/tool is absent, so it is
# safe to call on any machine.
#
# Escapes are emitted as literal \033[..m so the caller's `echo -e` interprets
# them (matching model-indicator.sh's convention). Never mutates repo state.
set -u

REPO="${MEMORY_SYSTEM_ROOT:-$HOME/Projects/memory-system}"
SCORE_TOOL="$REPO/tools/memory-health-score.py"
CACHE_DIR="$HOME/.claude/cache"
CACHE="$CACHE_DIR/memory-health-score.json"
LOCK="$CACHE_DIR/.memory-health-score.lock"
TTL="${MEMORY_HEALTH_TTL:-600}"   # seconds between background refreshes

# Nothing to show if the scorer is not present on this machine.
[ -f "$SCORE_TOOL" ] || exit 0
mkdir -p "$CACHE_DIR" 2>/dev/null || exit 0

PY="$(command -v python3 || true)"
JQ="$(command -v jq || true)"
[ -n "$PY" ] && [ -n "$JQ" ] || exit 0

# Compute the score JSON to stdout-of-a-tempfile, validate, then atomically swap.
refresh() {
  local tmp="$CACHE.tmp.$$"
  if "$PY" "$SCORE_TOOL" --json >"$tmp" 2>/dev/null && "$JQ" -e . "$tmp" >/dev/null 2>&1; then
    mv -f "$tmp" "$CACHE"
  else
    rm -f "$tmp"
    return 1
  fi
}

now="$(date +%s)"
mtime=0
[ -f "$CACHE" ] && mtime="$(stat -f %m "$CACHE" 2>/dev/null || echo 0)"
age=$(( now - mtime ))

if [ ! -f "$CACHE" ]; then
  # One-time synchronous warm-up so the badge appears on first render.
  refresh || exit 0
elif [ "$age" -ge "$TTL" ]; then
  # Stale: refresh in the background, guarded by a mkdir lock.
  # Clear a stale lock left by a crashed refresh (>120s old).
  if [ -d "$LOCK" ]; then
    lmtime="$(stat -f %m "$LOCK" 2>/dev/null || echo 0)"
    [ $(( now - lmtime )) -ge 120 ] && rmdir "$LOCK" 2>/dev/null
  fi
  if mkdir "$LOCK" 2>/dev/null; then
    ( trap 'rmdir "$LOCK" 2>/dev/null' EXIT; refresh ) >/dev/null 2>&1 &
  fi
fi

# Render from whatever is cached (possibly the prior value while a refresh runs).
# Two separate badges: memory quality and doc-context (context drift), each
# colored by its own grade (GREEN>=90 / YELLOW>=75 / ORANGE>=50 / RED<50).
[ -f "$CACHE" ] || exit 0
read -r mem doc < <("$JQ" -r '"\(.components.memory) \(.components.drift)"' "$CACHE" 2>/dev/null)

RESET='\033[0m'

# grade_color <score> -> sets REPLY to a literal escape (interpreted by `echo -e`).
grade_color() {
  case "$1" in
    ''|*[!0-9]*) REPLY='\033[2m'; return ;;   # non-numeric -> dim
  esac
  if   [ "$1" -ge 90 ]; then REPLY='\033[32m'
  elif [ "$1" -ge 75 ]; then REPLY='\033[33m'
  elif [ "$1" -ge 50 ]; then REPLY='\033[38;5;208m'
  else REPLY='\033[31m'
  fi
}

out=""
case "$mem" in ''|*[!0-9]*) : ;; *) grade_color "$mem"; out="${REPLY}mem ${mem}${RESET}" ;; esac
case "$doc" in ''|*[!0-9]*) : ;; *) grade_color "$doc"; sep=""; [ -n "$out" ] && sep=" "; out="${out}${sep}${REPLY}doc ${doc}${RESET}" ;; esac

[ -n "$out" ] || exit 0
printf '%s' "$out"
