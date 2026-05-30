#!/usr/bin/env bash
# adr-check.sh — ADR number collision/gap guard for ~/.claude/docs/decisions/
#
# Purpose:   Detect duplicate ADR numbers (collisions from concurrent sessions)
#            and gaps in the sequence; report the highest number and the next
#            free number to use.
# Usage:     adr-check.sh [--dir DIR] [--quiet]
# Inputs:    ADR files named ADR-NNNN-*.md in the decisions dir.
# Outputs:   Human-readable report on stdout.
# Exit:      0 = OK (contiguous, no collisions); 1 = collision detected;
#            2 = gap detected (warning, non-fatal unless --strict).
# Verify:    Run in a clean tree — should print "next = 00NN" matching `ls`.
set -euo pipefail

DIR="${HOME}/.claude/docs/decisions"
QUIET=0
STRICT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dir) DIR="$2"; shift 2 ;;
    --quiet) QUIET=1; shift ;;
    --strict) STRICT=1; shift ;;
    *) echo "adr-check: unknown arg: $1" >&2; exit 64 ;;
  esac
done

if [ ! -d "$DIR" ]; then
  echo "adr-check: decisions dir not found: $DIR" >&2
  exit 64
fi

# Collect ADR numbers (strip leading zeros for arithmetic, keep raw for display).
nums=()
while IFS= read -r f; do
  base="$(basename "$f")"
  n="$(printf '%s' "$base" | sed -n 's/^ADR-\([0-9]\{4\}\).*/\1/p')"
  [ -n "$n" ] && nums+=("$n")
done < <(find "$DIR" -maxdepth 1 -name 'ADR-*.md' | sort)

if [ "${#nums[@]}" -eq 0 ]; then
  echo "adr-check: no ADR-NNNN-*.md files in $DIR" >&2
  exit 64
fi

# Detect collisions (same number on two files).
dupes="$(printf '%s\n' "${nums[@]}" | sort | uniq -d)"

# Sorted unique numbers.
sorted_unique="$(printf '%s\n' "${nums[@]}" | sort -u)"
highest="$(printf '%s\n' "$sorted_unique" | tail -1)"
lowest="$(printf '%s\n' "$sorted_unique" | head -1)"
next="$(printf '%04d' "$((10#$highest + 1))")"

# Detect gaps in the sequence lowest..highest.
gaps=""
i="$((10#$lowest))"
while [ "$i" -le "$((10#$highest))" ]; do
  pad="$(printf '%04d' "$i")"
  if ! printf '%s\n' "$sorted_unique" | grep -qx "$pad"; then
    gaps="${gaps}${pad} "
  fi
  i="$((i + 1))"
done

rc=0
if [ "$QUIET" -eq 0 ]; then
  echo "adr-check — $DIR"
  echo "  count: ${#nums[@]} files · range: $lowest..$highest"
fi

if [ -n "$dupes" ]; then
  echo "  COLLISION: duplicate ADR number(s): $(echo "$dupes" | tr '\n' ' ')" >&2
  printf '%s\n' "$dupes" | while IFS= read -r d; do
    [ -n "$d" ] && find "$DIR" -maxdepth 1 -name "ADR-$d-*.md" -printf '    - %f\n'
  done >&2
  rc=1
fi

if [ -n "$gaps" ]; then
  if [ "$QUIET" -eq 0 ]; then echo "  GAP: missing number(s): $gaps"; fi
  [ "$STRICT" -eq 1 ] && rc=$(( rc == 0 ? 2 : rc ))
fi

if [ "$rc" -eq 0 ] && [ "$QUIET" -eq 0 ]; then
  echo "  OK — contiguous, no collisions."
fi
echo "  next free ADR = ADR-$next"
exit "$rc"
