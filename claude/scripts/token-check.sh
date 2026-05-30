#!/usr/bin/env bash
# token-check.sh — Token / cost supply check for Claude Code (and Codex/Gemini sessions).
#
# Wraps `ccusage` (run via `npx -y ccusage@latest` so it does not need to be installed).
# Reads local JSONL transcripts in ~/.claude/projects/, ~/.codex/, ~/.gemini/ — no network
# call to Anthropic. Pure observation, no writes.
#
# Modes:
#   --scope active   Active 5-hour billing block (current supply window). DEFAULT.
#   --scope today    Today's usage by agent (Claude / Codex / Gemini).
#   --scope week     Last 7 days.
#   --scope month    Month-to-date.
#   --brief          One-line summary (good for status-line / orchestrator inline use).
#   --json           Machine-readable (passes --json through to ccusage where supported).
#   -h, --help       Show this help.
#
# Exit codes:
#   0  ok
#   1  ccusage failed (npx error, no data, etc.)
#   2  bad usage
#
# Conventions: idempotent, read-only, no secrets.

set -euo pipefail

SCOPE="active"
BRIEF=0
JSON=0

usage() {
  sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --scope)
      SCOPE="${2:-}"; shift 2 ;;
    --brief)
      BRIEF=1; shift ;;
    --json)
      JSON=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "token-check: unknown arg: $1" >&2
      usage >&2
      exit 2 ;;
  esac
done

case "$SCOPE" in
  active|today|week|month) ;;
  *) echo "token-check: --scope must be one of: active today week month" >&2; exit 2 ;;
esac

CCUSAGE="npx -y ccusage@latest"

# Date helpers (BSD date on macOS, GNU date on Linux)
today() {
  date +%Y%m%d
}
days_ago() {
  if date -v-1d >/dev/null 2>&1; then
    date -v-"$1"d +%Y%m%d
  else
    date -d "$1 days ago" +%Y%m%d
  fi
}
month_start() {
  date +%Y%m
}

run_active() {
  if [[ $BRIEF -eq 1 ]]; then
    # Build a one-line brief from ccusage blocks --active --json via jq
    command -v jq >/dev/null 2>&1 || {
      echo "token-check: jq required for --brief mode" >&2; return 1;
    }
    local json
    json="$($CCUSAGE blocks --active --json 2>/dev/null)" || {
      echo "token-check: ccusage blocks failed" >&2; return 1;
    }
    echo "$json" | jq -r '
      .blocks[0] // empty
      | (.startTime | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) as $start
      | "[5h block] elapsed " +
        (((now - $start)/60)|floor|tostring) + "m / 300m" +
        " • in " + (.tokenCounts.inputTokens|tostring) +
        " · out " + (.tokenCounts.outputTokens|tostring) +
        " · cache " + ((.tokenCounts.cacheCreationInputTokens + .tokenCounts.cacheReadInputTokens)|tostring) +
        " • $" + ((.costUSD*100|round)/100|tostring) +
        " · burn " + ((.burnRate.tokensPerMinute|round)|tostring) + " tok/min" +
        " · proj $" + (.projection.totalCost|tostring)
    '
  elif [[ $JSON -eq 1 ]]; then
    $CCUSAGE blocks --active --json
  else
    $CCUSAGE blocks --active
  fi
}

run_today() {
  local d; d="$(today)"
  if [[ $JSON -eq 1 ]]; then
    $CCUSAGE daily --since "$d" --until "$d" --json
  else
    $CCUSAGE daily --since "$d" --until "$d"
  fi
}

run_week() {
  local d; d="$(days_ago 6)"
  if [[ $JSON -eq 1 ]]; then
    $CCUSAGE daily --since "$d" --json
  else
    $CCUSAGE daily --since "$d"
  fi
}

run_month() {
  local m; m="$(month_start)"
  if [[ $JSON -eq 1 ]]; then
    $CCUSAGE monthly --since "$m" --until "$m" --json
  else
    $CCUSAGE monthly --since "$m" --until "$m"
  fi
}

case "$SCOPE" in
  active) run_active ;;
  today)  run_today ;;
  week)   run_week ;;
  month)  run_month ;;
esac
