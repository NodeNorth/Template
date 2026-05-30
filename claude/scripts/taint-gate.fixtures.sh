#!/usr/bin/env bash
# taint-gate.fixtures.sh — Self-test harness for taint-gate.sh.
#
# Uses an isolated TAINT_COORD_DIR so NO real session markers are created.
# Cleans up after itself.
#
# Usage: bash taint-gate.fixtures.sh
#   (also invoked by: bash taint-gate.sh --self-test)

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HANDLER="${SCRIPT_DIR}/taint-gate.sh"

PASS_COUNT=0
FAIL_COUNT=0

# Isolated coord dir — all markers written here, not to real state.
TAINT_COORD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/taint-gate-fixtures.XXXXXX")"
export TAINT_COORD_DIR

tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/taint-gate-harness.XXXXXX")"
cleanup() {
  rm -rf "$tmpdir" "$TAINT_COORD_DIR"
}
trap cleanup EXIT

# ── Helpers ───────────────────────────────────────────────────────────────────

record_pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  printf 'PASS %s\n' "$1"
}

record_fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  printf 'FAIL %s: %s\n' "$1" "$2"
}

# Build a JSON payload for a PreToolUse event.
#   $1 = tool_name
#   $2 = command (for Bash; empty string for other tools)
#   $3 = session_id (optional; defaults to "test-session-001")
make_payload() {
  local tool_name="$1"
  local command="${2:-}"
  local session_id="${3:-test-session-001}"
  python3 -c '
import json, sys
tool_name, command, session_id = sys.argv[1], sys.argv[2], sys.argv[3]
payload = {
    "tool_name": tool_name,
    "tool_input": {"command": command} if tool_name == "Bash" else {},
    "session_id": session_id,
}
print(json.dumps(payload))
' "$tool_name" "$command" "$session_id"
}

# Extract the permissionDecision from hook stdout; prints "allow" if stdout is empty.
extract_decision() {
  local out_file="$1"
  python3 - "$out_file" <<'PY'
import json
import sys

path = sys.argv[1]
raw = open(path, "r", encoding="utf-8").read().strip()
if not raw:
    print("allow")
    sys.exit(0)
try:
    data = json.loads(raw)
    hook = data["hookSpecificOutput"]
    if hook["hookEventName"] != "PreToolUse":
        raise ValueError("wrong hookEventName")
    decision = hook["permissionDecision"]
    if decision not in {"deny", "ask", "allow"}:
        raise ValueError(f"unexpected permissionDecision: {decision!r}")
    print(decision)
except Exception as exc:
    print(f"INVALID:{exc}")
PY
}

# Run a single case and assert the expected decision.
#   $1 = case name
#   $2 = expected decision: "allow" | "ask" | "deny"
#   $3 = tool_name
#   $4 = command (only used when tool_name==Bash)
#   $5 = session_id (optional)
# Extra env vars for the hook can follow as VAR=VAL args.
run_case() {
  local name="$1"
  local expected="$2"
  local tool_name="$3"
  local command="${4:-}"
  local session_id="${5:-test-session-001}"
  shift 5

  local safe_name="${name//[^A-Za-z0-9_.-]/_}"
  local out="${tmpdir}/${safe_name}.out"
  local err="${tmpdir}/${safe_name}.err"
  local payload
  payload="$(make_payload "$tool_name" "$command" "$session_id")"

  env "$@" bash "$HANDLER" >"$out" 2>"$err" <<<"$payload"
  local rc=$?

  if [[ $rc -ne 0 ]]; then
    record_fail "$name" "expected exit 0, got ${rc}; stderr=$(cat "$err")"
    return
  fi

  local decision
  decision="$(extract_decision "$out")"

  if [[ "$decision" == "$expected" ]]; then
    record_pass "$name (${expected})"
  else
    local stderr_text
    stderr_text="$(cat "$err")"
    record_fail "$name" "expected ${expected}, got ${decision}; stdout=$(cat "$out"); stderr=${stderr_text}"
  fi
}

# Assert a marker file exists (or does not exist) in the coord dir.
assert_marker() {
  local name="$1"
  local session_id="$2"
  local should_exist="$3"   # "yes" or "no"

  local marker="${TAINT_COORD_DIR}/${session_id}.tainted"
  if [[ "$should_exist" == "yes" ]]; then
    if [[ -f "$marker" ]]; then
      record_pass "${name} (marker exists)"
    else
      record_fail "${name} (marker exists)" "marker not found at ${marker}"
    fi
  else
    if [[ ! -f "$marker" ]]; then
      record_pass "${name} (marker absent)"
    else
      record_fail "${name} (marker absent)" "unexpected marker at ${marker}"
    fi
  fi
}

# Run the fault-injection case (fail-open).
run_fail_open_fault() {
  local name="fault injection — fail open"
  local out="${tmpdir}/fault.out"
  local err="${tmpdir}/fault.err"
  local payload
  payload="$(make_payload "Bash" "git push" "fault-session")"

  env TAINT_GATE_INJECT_FAULT=1 bash "$HANDLER" >"$out" 2>"$err" <<<"$payload"
  local rc=$?
  local stdout stderr
  stdout="$(cat "$out")"
  stderr="$(cat "$err")"

  if [[ $rc -ne 0 ]]; then
    record_fail "$name" "expected exit 0, got ${rc}"
  elif [[ -n "$stdout" ]]; then
    record_fail "$name" "expected empty stdout, got: ${stdout}"
  elif [[ "$stderr" != hook\ error:* ]]; then
    record_fail "$name" "expected redacted hook error on stderr, got: ${stderr}"
  elif [[ "$stderr" == *"git push"* ]] || [[ "$stderr" == *"fault-session"* ]]; then
    record_fail "$name" "stderr leaked sensitive content"
  else
    record_pass "$name"
  fi
}

# Run a malformed/empty JSON case.
run_malformed_json() {
  local name="$1"
  local raw_input="$2"
  local out="${tmpdir}/${name//[^A-Za-z0-9_.-]/_}.out"
  local err="${tmpdir}/${name//[^A-Za-z0-9_.-]/_}.err"

  bash "$HANDLER" >"$out" 2>"$err" <<<"$raw_input"
  local rc=$?
  local stdout
  stdout="$(cat "$out")"

  if [[ $rc -ne 0 ]]; then
    record_fail "$name" "expected exit 0 (fail open), got ${rc}"
  elif [[ -n "$stdout" ]]; then
    record_fail "$name" "expected empty stdout for fail-open, got: ${stdout}"
  else
    record_pass "$name (allow / fail-open)"
  fi
}

# ── Test suite ────────────────────────────────────────────────────────────────

printf 'taint-gate fixtures\n'
printf '────────────────────────────────────────────────────────────\n'

# Use a fresh session ID for cases that must NOT have a pre-existing marker.
CLEAN_SESSION="clean-$(date +%s)-$$"
TAINTED_SESSION="tainted-$(date +%s)-$$"

# Pre-create the tainted-session marker so gate tests can find it.
mkdir -p "$TAINT_COORD_DIR"
touch "${TAINT_COORD_DIR}/${TAINTED_SESSION}.tainted"

# ── Case 1: WebFetch → marker created, allow ──────────────────────────────────
WF_SESSION="webfetch-$(date +%s)-$$"
run_case "WebFetch taint-set" "allow" "WebFetch" "" "$WF_SESSION"
assert_marker "WebFetch taint-set" "$WF_SESSION" "yes"

# ── Case 2: Bash git push WITH marker → ask ───────────────────────────────────
run_case "Bash git push with marker → ask" "ask" "Bash" "git push origin main" "$TAINTED_SESSION"

# ── Case 3: Bash git push WITHOUT marker → allow ─────────────────────────────
run_case "Bash git push no marker → allow" "allow" "Bash" "git push origin main" "$CLEAN_SESSION"

# ── Case 4: Bash ls -la WITH marker → allow (not autonomous) ─────────────────
run_case "Bash ls -la with marker → allow" "allow" "Bash" "ls -la" "$TAINTED_SESSION"

# ── Case 5: Bash op-create.sh WITH marker → ask ──────────────────────────────
run_case "Bash op-create.sh with marker → ask" "ask" "Bash" "bash ~/.claude/scripts/op-create.sh --type api --env dev --system test --purpose fixtures" "$TAINTED_SESSION"

# ── Case 6: mcp__github__get_issue → marker created, allow ──────────────────
GH_SESSION="github-$(date +%s)-$$"
run_case "mcp__github__get_issue taint-set" "allow" "mcp__github__get_issue" "" "$GH_SESSION"
assert_marker "mcp__github__get_issue taint-set" "$GH_SESSION" "yes"

# ── Case 7: malformed JSON → fail open ────────────────────────────────────────
run_malformed_json "malformed JSON — fail open" "not valid json {"
run_malformed_json "empty input — fail open" ""

# ── Case 8: WebSearch → marker created, allow ────────────────────────────────
WS_SESSION="websearch-$(date +%s)-$$"
run_case "WebSearch taint-set" "allow" "WebSearch" "" "$WS_SESSION"
assert_marker "WebSearch taint-set" "$WS_SESSION" "yes"

# ── Case 9: mcp__context7 prefix → taint set ─────────────────────────────────
C7_SESSION="context7-$(date +%s)-$$"
run_case "mcp__context7__search taint-set" "allow" "mcp__context7__search_libraries" "" "$C7_SESSION"
assert_marker "mcp__context7__search taint-set" "$C7_SESSION" "yes"

# ── Case 9b: mcp__qmd-your-org__ prefix → taint set ─────────────────────────
QMD_SESSION="qmd-$(date +%s)-$$"
run_case "mcp__qmd-your-org__search taint-set" "allow" "mcp__qmd-your-org__search" "" "$QMD_SESSION"
assert_marker "mcp__qmd-your-org__search taint-set" "$QMD_SESSION" "yes"

# ── Case 10: mcp__computer-use__screenshot → taint set ───────────────────────
CS_SESSION="cushot-$(date +%s)-$$"
run_case "mcp__computer-use__screenshot taint-set" "allow" "mcp__computer-use__screenshot" "" "$CS_SESSION"
assert_marker "mcp__computer-use__screenshot taint-set" "$CS_SESSION" "yes"

# ── Case 11: Bash ssh WITH marker → ask ──────────────────────────────────────
run_case "Bash ssh with marker → ask" "ask" "Bash" "ssh node@<lan-dev-vm-ip>" "$TAINTED_SESSION"

# ── Case 12: Bash ssh WITHOUT marker → allow ─────────────────────────────────
run_case "Bash ssh no marker → allow" "allow" "Bash" "ssh node@<lan-dev-vm-ip>" "$CLEAN_SESSION"

# ── Case 13: Bash codex-delegate.sh WITH marker → ask ────────────────────────
run_case "Bash codex-delegate.sh with marker → ask" "ask" "Bash" "bash ~/.claude/scripts/codex-delegate.sh --brief /tmp/brief.md" "$TAINTED_SESSION"

# ── Case 14: Non-Bash tool (Read) is not gated, even with marker ─────────────
# The gate only fires on Bash; other tool names are always allowed.
run_case "Read tool with marker → allow" "allow" "Read" "" "$TAINTED_SESSION"

# ── Case 15: fault injection → fail open ─────────────────────────────────────
run_fail_open_fault

# ── Summary ───────────────────────────────────────────────────────────────────
printf '────────────────────────────────────────────────────────────\n'
printf 'Summary: %d passed, %d failed\n' "$PASS_COUNT" "$FAIL_COUNT"
if [[ $FAIL_COUNT -ne 0 ]]; then
  exit 1
fi
