#!/usr/bin/env bash
# block-dangerous-bash: Claude Code PreToolUse Bash hook.
#
# Scope and limits:
# - This is defense-in-depth, not a security boundary. It catches accidents and
#   naive injection-shaped commands with conservative string checks.
# - It does NOT police remote/SSH command content; remote command safety belongs
#   to the ssh-operator workflow.
# - It does NOT fire on Codex; Codex runs in its own sandboxed process/engine.
# - It keeps no state, performs no network calls, and never logs command contents.
#
# Signaling contract:
# - deny/ask: exit 0 with hookSpecificOutput JSON on stdout.
# - allow: exit 0 with no stdout.
# - internal error/timeout: fail open with no stdout and a one-line redacted
#   "hook error:" notice on stderr.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "--self-test" ]]; then
  exec bash "${SCRIPT_DIR}/block-dangerous-bash.fixtures.sh"
fi

payload="$(cat)" || {
  printf 'hook error: input read failed; allowing command\n' >&2
  exit 0
}

python3 -c '
import datetime
import json
import os
import re
import shlex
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


def emit(decision, reason):
    sys.stdout.write(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": reason,
        }
    }, separators=(",", ":")))


def shell_tokens(command):
    try:
        return shlex.split(command, posix=True)
    except ValueError:
        return command.split()


def token_basename(token):
    return token.rsplit("/", 1)[-1]


def target_is_root_or_home(token):
    return token in {"/", "/*", "~", "$HOME"}


def has_recursive_force_rm(command):
    tokens = shell_tokens(command)
    for idx, token in enumerate(tokens):
        if token_basename(token) != "rm":
            continue

        flags = set()
        target_start = idx + 1
        while target_start < len(tokens):
            option = tokens[target_start]
            if option == "--":
                target_start += 1
                break
            if not option.startswith("-") or option == "-":
                break
            flags.update(option.lstrip("-"))
            target_start += 1

        if not {"r", "f"}.issubset(flags):
            continue

        for target in tokens[target_start:]:
            if target in {";", "&&", "||", "|"}:
                break
            if target_is_root_or_home(target):
                return True
    return False


def command_position_re(name):
    return re.compile(
        r"(?:(?<=^)|(?<=[;&|])|\b(?:sudo|doas)\s+)(?:[A-Za-z0-9_./-]*/)?"
        + name,
        re.IGNORECASE,
    )


def has_raw_device_dd(command):
    return re.search(
        r"(?:(?<=^)|(?<=[;&|])|\b(?:sudo|doas)\s+)(?:[A-Za-z0-9_./-]*/)?dd\b"
        r"(?=[^;&|]*\bof=/dev/(?:sd|disk|nvme|rdisk)[^\s;&|]*)",
        command,
        re.IGNORECASE,
    ) is not None


def has_raw_device_redirect(command):
    return re.search(r">\s*/dev/sd[^\s;&|]*", command) is not None


def has_disk_erase(command):
    return re.search(
        r"(?:(?<=^)|(?<=[;&|])|\b(?:sudo|doas)\s+)(?:[A-Za-z0-9_./-]*/)?diskutil\b"
        r"[^;&|]*\berase\w*\b",
        command,
        re.IGNORECASE,
    ) is not None


def has_chmod_root(command):
    return re.search(
        r"(?:(?<=^)|(?<=[;&|])|\b(?:sudo|doas)\s+)(?:[A-Za-z0-9_./-]*/)?chmod\b"
        r"(?=[^;&|]*\s-R(?:\s|$))(?=[^;&|]*\b777\b)[^;&|]*\s/(?:\s|$|[;&|])",
        command,
        re.IGNORECASE,
    ) is not None


def has_chown_root(command):
    return re.search(
        r"(?:(?<=^)|(?<=[;&|])|\b(?:sudo|doas)\s+)(?:[A-Za-z0-9_./-]*/)?chown\b"
        r"(?=[^;&|]*\s-R(?:\s|$))[^;&|]*\s/(?:\s|$|[;&|])",
        command,
        re.IGNORECASE,
    ) is not None


def has_fork_bomb(command):
    return re.search(r":\s*\(\s*\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:", command) is not None


def has_curl_pipe_shell(command):
    return re.search(
        r"\bcurl\b[^;&\n]*\|\s*(?:sudo\s+)?(?:[A-Za-z0-9_./-]*/)?(?:sh|bash)(?:\s|$)",
        command,
        re.IGNORECASE,
    ) is not None


def has_sh_c_curl(command):
    return re.search(
        r"\b(?:sh|bash)\s+-c\s+([\"'\'']?)\$\(.*\bcurl\b.*\)",
        command,
        re.IGNORECASE,
    ) is not None


def escape_hatch_active():
    value = os.environ.get("CLAUDE_ALLOW_DESTRUCTIVE", "")
    if not value:
        return False
    today = datetime.datetime.now().strftime("%Y%m%d")
    return value == today or value.startswith(today + ":")


def decide(command):
    if escape_hatch_active():
        return None

    deny_checks = [
        (has_recursive_force_rm, "Blocked dangerous Bash command: root/home recursive delete."),
        (lambda c: command_position_re(r"mkfs[.\w-]*\b").search(c) is not None,
         "Blocked dangerous Bash command: filesystem formatter."),
        (has_raw_device_dd, "Blocked dangerous Bash command: raw-device dd write."),
        (has_raw_device_redirect, "Blocked dangerous Bash command: raw-device redirection."),
        (has_disk_erase, "Blocked dangerous Bash command: disk erase operation."),
        (lambda c: command_position_re(r"newfs[.\w-]*\b").search(c) is not None,
         "Blocked dangerous Bash command: filesystem formatter."),
        (has_chmod_root, "Blocked dangerous Bash command: recursive chmod on root."),
        (has_chown_root, "Blocked dangerous Bash command: recursive chown on root."),
        (has_fork_bomb, "Blocked dangerous Bash command: fork bomb pattern."),
    ]
    for check, reason in deny_checks:
        if check(command):
            return "deny", reason

    ask_checks = [
        (has_curl_pipe_shell, "Command downloads a script and pipes it to a shell; user approval required."),
        (has_sh_c_curl, "Command executes curl output through a shell; user approval required."),
    ]
    for check, reason in ask_checks:
        if check(command):
            return "ask", reason

    return None


try:
    if os.environ.get("BLOCK_DANGEROUS_BASH_INJECT_FAULT"):
        raise RuntimeError("injected fault")
    if os.environ.get("BLOCK_DANGEROUS_BASH_INJECT_SLEEP"):
        time.sleep(float(os.environ["BLOCK_DANGEROUS_BASH_INJECT_SLEEP"]))

    payload = json.loads(sys.stdin.read())
    command = payload.get("tool_input", {}).get("command")
    if not isinstance(command, str):
        raise ValueError("missing command")

    decision = decide(command)
    if decision:
        emit(*decision)
except HookTimeout:
    print("hook error: timeout in block-dangerous-bash; allowing command", file=sys.stderr)
except Exception:
    print("hook error: internal block-dangerous-bash failure; allowing command", file=sys.stderr)
finally:
    try:
        signal.alarm(0)
    except Exception:
        pass
' <<<"$payload" || {
  printf 'hook error: internal block-dangerous-bash failure; allowing command\n' >&2
  exit 0
}
