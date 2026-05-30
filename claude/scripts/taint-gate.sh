#!/usr/bin/env bash
# taint-gate.sh — Claude Code PreToolUse injection review-gate hook.
#
# ══════════════════════════════════════════════════════════════════════════════
# NOT WIRED — pending code-reviewer review + user approval to add to
# settings.json. Do NOT wire before that review is complete.
# ══════════════════════════════════════════════════════════════════════════════
#
# Scope and limits:
# - This is defense-in-depth, NOT a security boundary. It raises a confirmation
#   prompt when a session has consumed untrusted external content and then tries
#   to run an autonomous/external-write action.
# - Session-scoped: the taint marker lives in coord/<session_id>.tainted and is
#   cleared when the session ends (marker directory is not cleaned up by this
#   script; it is the coord layer's responsibility).
# - Fail-open: any internal error (bad JSON, missing jq/python, bad marker dir)
#   allows the tool call silently. One-line redacted notice is sent to stderr.
# - If session_id is absent from the payload, taint-set and ask-gate are both
#   no-ops (fail-open).
# - Logs NOTHING: no command contents, no URLs, no file paths are recorded.
# - Implements WP-009 / WP-010 from ADR-0023 /
#   docs/proposals/injection-review-gate-design.md.
#
# Signaling contract (matches block-dangerous-bash.sh):
# - taint-set (allow): exit 0, no stdout; marker file is written.
# - ask-gate:  exit 0, hookSpecificOutput JSON on stdout (permissionDecision=ask).
# - allow:     exit 0, no stdout.
# - internal error/timeout: fail open; exit 0, no stdout, one-line redacted
#   "hook error:" notice on stderr.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "--self-test" ]]; then
  exec bash "${SCRIPT_DIR}/taint-gate.fixtures.sh"
fi

payload="$(cat)" || {
  printf 'hook error: taint-gate input read failed; allowing\n' >&2
  exit 0
}

python3 -c '
import json
import os
import re
import signal
import sys
import time

TIME_LIMIT_SECONDS = 4


class HookTimeout(Exception):
    pass


def _timeout(_signum, _frame):
    raise HookTimeout()


signal.signal(signal.SIGALRM, _timeout)
signal.alarm(TIME_LIMIT_SECONDS)


# ── Untrusted-content sources ─────────────────────────────────────────────────
# These are exact tool names (WebFetch, WebSearch) or MCP name prefixes.
# MCP entries match any tool_name that starts with the listed string (all MCP
# tool names begin with "mcp__<server-name>__"); exact entries match verbatim.
# When in doubt, extend this list conservatively.
UNTRUSTED_EXACT = {
    "WebFetch",
    "WebSearch",
    # Exact screenshot tool name (specific; the rest of computer-use is not tainted)
    "mcp__computer-use__screenshot",
}
UNTRUSTED_PREFIXES = [
    "mcp__github__",          # GitHub issues, PRs, READMEs — can contain injected text
    "mcp__qmd-your-org__",   # Local vault docs (live qmd server name) — may include inbound / _inbox content
    "mcp__context7__",        # Third-party library docs — external content
    "mcp__fetch",             # Generic fetch MCP
]

# ── Autonomous-action patterns ────────────────────────────────────────────────
# Case-insensitive regex patterns for Bash commands that represent autonomous
# or external-write actions. Conservatively scoped to high-value targets.
# Kept as list of (pattern, label) so the reason string is readable.
AUTONOMOUS_PATTERNS = [
    # 1Password / secrets creation / editing
    (r"op-create\.sh",         "1Password item creation via op-create.sh"),
    (r"\bop\s+item\s+create\b","op item create"),
    (r"\bop\s+item\s+edit\b",  "op item edit"),
    # SSH sessions to remote hosts
    (r"\bssh\b",               "SSH session"),
    # GitHub PR / merge actions
    (r"\bgh\s+pr\s+create\b",  "gh pr create"),
    (r"\bgh\b.*\bmerge\b",     "gh pr/merge action"),
    # Git push (including force); flags may appear between 'git' and 'push'
    # e.g. git push, /usr/bin/git push, git -C /repo push origin main
    (r"\bgit\b[^\n;|&]*\bpush\b", "git push"),
    # Delegate engines (may execute arbitrary code autonomously)
    (r"\bcodex\s+exec\b",      "codex exec"),
    (r"codex-delegate\.sh",    "codex-delegate.sh"),
    (r"gemini-delegate\.sh",   "gemini-delegate.sh"),
    (r"recipe-runner\.sh",     "recipe-runner.sh"),
    # System service management
    (r"\blaunchctl\b",         "launchctl"),
]


def emit_ask(reason):
    sys.stdout.write(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": reason,
        }
    }, separators=(",", ":")))


def is_untrusted_source(tool_name):
    """Return True if tool_name matches an untrusted-content source."""
    if tool_name in UNTRUSTED_EXACT:
        return True
    for prefix in UNTRUSTED_PREFIXES:
        if tool_name.startswith(prefix):
            return True
    return False


def matches_autonomous_pattern(command):
    """Return the matched label, or None if no pattern matches."""
    for pattern, label in AUTONOMOUS_PATTERNS:
        if re.search(pattern, command, re.IGNORECASE):
            return label
    return None


def marker_path(coord_dir, session_id):
    return os.path.join(coord_dir, session_id + ".tainted")


def set_taint_marker(coord_dir, session_id):
    """Write the taint marker; mkdir -p the coord dir first."""
    os.makedirs(coord_dir, exist_ok=True)
    path = marker_path(coord_dir, session_id)
    with open(path, "a"):
        os.utime(path, None)


def taint_marker_exists(coord_dir, session_id):
    return os.path.exists(marker_path(coord_dir, session_id))


try:
    if os.environ.get("TAINT_GATE_INJECT_FAULT"):
        raise RuntimeError("injected fault")
    if os.environ.get("TAINT_GATE_INJECT_SLEEP"):
        time.sleep(float(os.environ["TAINT_GATE_INJECT_SLEEP"]))

    coord_dir = os.environ.get(
        "TAINT_COORD_DIR",
        os.path.join(os.path.expanduser("~"), ".claude", "queue", "coord"),
    )

    raw = sys.stdin.read()
    payload = json.loads(raw)
    tool_name = payload.get("tool_name", "")
    tool_input = payload.get("tool_input", {})
    session_id = payload.get("session_id", "")

    if not isinstance(tool_name, str) or not isinstance(session_id, str):
        raise ValueError("missing tool_name or session_id")

    # ── Behavior 1: Taint-set ─────────────────────────────────────────────────
    # If the tool is an untrusted-content source, mark this session as tainted
    # and ALLOW (no stdout).
    if is_untrusted_source(tool_name):
        if session_id:
            set_taint_marker(coord_dir, session_id)
        # Allow silently — no stdout
        sys.exit(0)

    # ── Behavior 2: Ask-gate ──────────────────────────────────────────────────
    # If tool_name is Bash AND the command matches an autonomous-action pattern
    # AND the session is tainted → emit ask.
    if tool_name == "Bash":
        command = tool_input.get("command", "")
        if isinstance(command, str):
            matched_label = matches_autonomous_pattern(command)
            if matched_label and session_id and taint_marker_exists(coord_dir, session_id):
                emit_ask(
                    "session has consumed untrusted external content; "
                    "confirm this autonomous/external-write action "
                    "(" + matched_label + ")"
                )
                sys.exit(0)

    # ── Behavior 3: Allow ─────────────────────────────────────────────────────
    # Everything else: allow silently.

except HookTimeout:
    print("hook error: timeout in taint-gate; allowing", file=sys.stderr)
except Exception:
    print("hook error: internal taint-gate failure; allowing", file=sys.stderr)
finally:
    try:
        signal.alarm(0)
    except Exception:
        pass
' <<<"$payload" || {
  printf 'hook error: internal taint-gate failure; allowing\n' >&2
  exit 0
}
