#!/usr/bin/env bash
# doctor.sh — unified ~/.claude workspace health wrapper.
#
# Purpose:   Run the deterministic health-check suite in one pass and print a
#            consolidated PASS/WARN/FAIL summary. Read-only: runs no tests,
#            builds, or mutations — it only invokes the existing check scripts.
# Usage:     doctor.sh [--quick] [--full]
#              (default)  registry, tool-map, adr, ssh-hosts, workspace checks
#              --quick    skip the slower workspace-check scan
#              --full     also run verify-mcp + vault-health (slower / network)
# Outputs:   Per-check status line + final summary; exits non-zero if any FAIL.
# Verify:    Run after edits — compare against individual scripts' own output.
set -uo pipefail

SCRIPTS="${HOME}/.claude/scripts"
QUICK=0; FULL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --quick) QUICK=1; shift ;;
    --full)  FULL=1; shift ;;
    *) echo "doctor: unknown arg: $1" >&2; exit 64 ;;
  esac
done

pass=0; warn=0; fail=0
declare -a RESULTS

run_check() {
  # $1 = label, $2... = command
  local label="$1"; shift
  local out rc
  if [ ! -x "$1" ] && [ ! -f "$1" ]; then
    RESULTS+=("SKIP  $label (script missing)"); warn=$((warn+1)); return
  fi
  out="$("$@" 2>&1)"; rc=$?
  # Drift-type keywords are WARN (actionable, not fatal) even when the check
  # script exits non-zero. A non-zero exit with no drift keyword is a real FAIL.
  if printf '%s' "$out" | grep -qiE 'DRIFT DETECTED|Drift found|MISSING|UNDOCUMENTED|COLLISION|warnings present|over cap|STALE \('; then
    RESULTS+=("WARN  $label"); warn=$((warn+1))
  elif [ "$rc" -ne 0 ]; then
    RESULTS+=("FAIL  $label"); fail=$((fail+1))
  else
    RESULTS+=("PASS  $label"); pass=$((pass+1))
  fi
  # Stash last 2 meaningful lines for context.
  local tail2; tail2="$(printf '%s' "$out" | grep -viE '^\s*$' | tail -2 | sed 's/^/        /')"
  [ -n "$tail2" ] && RESULTS+=("$tail2")
}

echo "== ~/.claude doctor =="
run_check "agent-registry"  "$SCRIPTS/agent-registry-check.sh"
run_check "tool-map"        "$SCRIPTS/tool-map-check.sh"
run_check "adr-numbers"     "$SCRIPTS/adr-check.sh" --quiet
run_check "ssh-hosts"       "$SCRIPTS/ssh-hosts-check.sh"
[ "$QUICK" -eq 0 ] && run_check "workspace"  "$SCRIPTS/workspace-check.sh" --scope daily

# MEMORY size gate (cap 24400 bytes).
MEM="${HOME}/.claude/projects/-Users-you-Projects/memory/MEMORY.md"
if [ -f "$MEM" ]; then
  sz="$(wc -c < "$MEM" | tr -d ' ')"
  if [ "$sz" -gt 24400 ]; then
    RESULTS+=("WARN  memory-size (${sz}B > 24400 cap)"); warn=$((warn+1))
  else
    RESULTS+=("PASS  memory-size (${sz}B)"); pass=$((pass+1))
  fi
fi

if [ "$FULL" -eq 1 ]; then
  run_check "verify-mcp"   "$SCRIPTS/verify-mcp.sh"
  run_check "vault-health" "$SCRIPTS/vault-health.sh"
fi

echo
printf '%s\n' "${RESULTS[@]}"
echo
echo "Summary: ${pass} pass · ${warn} warn · ${fail} fail"
[ "$fail" -gt 0 ] && exit 1
exit 0
