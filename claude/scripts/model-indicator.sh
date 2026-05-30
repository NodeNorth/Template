#!/usr/bin/env bash
# model-indicator.sh — Claude Code status line
# Shows: model badge + name + id | project folder | context % | 5h rate-limit % | effort
# Reads status-line JSON on stdin (see https://code.claude.com/docs/en/statusline).
# Read-only: parses stdin and prints one line. Never mutates state.
input="$(cat)"
j() { printf '%s' "$input" | jq -r "$1"; }

MODEL_NAME="$(j '.model.display_name // "Unknown"')"
MODEL_ID="$(j '.model.id // "unknown-id"')"
DIR="$(j '.workspace.current_dir // .cwd // ""')"
PCT="$(j '.context_window.used_percentage // 0' | cut -d. -f1)"
EFFORT="$(j '.effort.level // empty')"
RL5="$(j '.rate_limits.five_hour.used_percentage // empty' | cut -d. -f1)"

RESET='\033[0m'; BOLD='\033[1m'; DIM='\033[2m'
CYAN='\033[36m'; GREEN='\033[32m'; YELLOW='\033[33m'; RED='\033[31m'

case "$MODEL_ID" in
  *opus*)   BADGE="${RED}● OPUS${RESET}" ;;
  *sonnet*) BADGE="${CYAN}● SONNET${RESET}" ;;
  *haiku*)  BADGE="${GREEN}● HAIKU${RESET}" ;;
  *)        BADGE="${YELLOW}● MODEL${RESET}" ;;
esac

if   [ "$PCT" -ge 90 ]; then CTX="${RED}${PCT}% ctx${RESET}"
elif [ "$PCT" -ge 70 ]; then CTX="${YELLOW}${PCT}% ctx${RESET}"
else CTX="${GREEN}${PCT}% ctx${RESET}"; fi

OUT="${BOLD}${BADGE}${RESET} ${MODEL_NAME} ${DIM}${MODEL_ID}${RESET} | ${DIR##*/} | ${CTX}"

if [ -n "$RL5" ]; then
  if   [ "$RL5" -ge 80 ]; then RLC="$RED"
  elif [ "$RL5" -ge 50 ]; then RLC="$YELLOW"
  else RLC="$GREEN"; fi
  OUT="${OUT} | ${RLC}5h ${RL5}%${RESET}"
fi
[ -n "$EFFORT" ] && OUT="${OUT} | effort: ${EFFORT}"

# Memory / doc-context health badge (cached + non-blocking; empty if absent).
MEMSEG="$("$HOME/.claude/scripts/memory-health-segment.sh" 2>/dev/null)"
[ -n "$MEMSEG" ] && OUT="${OUT} | ${MEMSEG}"

echo -e "$OUT"
