#!/usr/bin/env bash
# verify-mcp.sh — Read-only smoke-test for configured MCP servers.
#
# Closes the "does this MCP actually work / why is it -32000?" gap. Parses the
# real MCP config from ~/.claude.json (user scope + per-project scopes) and runs
# deterministic, safe checks per server:
#
#   1. Binary present   — for stdio servers, is the launch command on PATH?
#                         (`op run -- X` is unwrapped → checks both `op` and X.)
#   2. Secret resolves  — for each `op://` env ref, `op read` exit-code only.
#                         This is the #1 cause of MCP `-32000` (unresolved field).
#                         NEVER prints secret values. Gates on `op vault list`
#                         (not `op whoami`, which false-negatives under the
#                         1Password desktop-app integration).
#   3. Endpoint reachable — for http servers, curl reachability (status code).
#
# Optional deeper check (--handshake): for stdio servers, attempt a real MCP
# JSON-RPC `initialize` over a perl-alarm-bounded pipe (macOS has no `timeout`)
# and confirm the server replies. Off by default — it may spawn npx/uvx
# downloads on first run and is slower.
#
# Usage:
#   verify-mcp.sh [--server NAME] [--handshake] [--timeout SECS] [--json] [-h]
#
# Options:
#   --server NAME    Check only the named server (default: all).
#   --handshake      Also run the stdio initialize handshake (experimental).
#   --timeout SECS   Handshake timeout per server (default: 20; env MCP_HS_TIMEOUT).
#   --json           Emit machine-readable JSON instead of the Markdown report.
#   -h, --help       Show this header.
#
# Env overrides:
#   CLAUDE_JSON      Path to the Claude config (default: ~/.claude.json).
#   MCP_HS_TIMEOUT   Default handshake timeout in seconds.
#
# Exit codes:
#   0  all checked servers OK
#   1  warnings (e.g. op not signed in, http non-2xx, handshake timeout)
#   2  broken (missing binary or unresolved op:// secret) or bad usage
#
# Read-only: spawns `op read`, `curl`, and (only with --handshake) the MCP
# server processes. Makes no writes and never prints secret values.

set -euo pipefail

CLAUDE_JSON="${CLAUDE_JSON:-$HOME/.claude.json}"
DO_HANDSHAKE=0
DO_JSON=0
ONLY_SERVER=""
HS_TIMEOUT="${MCP_HS_TIMEOUT:-20}"

# ── arg parse ────────────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)    sed -n '2,45p' "$0"; exit 0 ;;
    --handshake)  DO_HANDSHAKE=1; shift ;;
    --json)       DO_JSON=1; shift ;;
    --server)     ONLY_SERVER="${2:-}"; shift 2 ;;
    --timeout)    HS_TIMEOUT="${2:-20}"; shift 2 ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

command -v python3 >/dev/null 2>&1 || { printf 'ERROR: python3 not found\n' >&2; exit 2; }
[[ -f "$CLAUDE_JSON" ]] || { printf 'ERROR: config not found: %s\n' "$CLAUDE_JSON" >&2; exit 2; }

# ── op auth state (checked once; gate on `op vault list`, not `op whoami`) ─────
# `op whoami` false-negatives under the desktop-app CLI integration even when
# `op read` works, so we probe with `op vault list` instead.
OP_AVAILABLE=0
OP_SIGNED_IN=0
if command -v op >/dev/null 2>&1; then
  OP_AVAILABLE=1
  if op vault list >/dev/null 2>&1; then OP_SIGNED_IN=1; fi
fi

# ── parse server records from the config (no secret values, op:// refs are safe) ─
# Emits one record per server, fields joined by the ASCII Unit Separator (\x1f)
# — a non-whitespace delimiter so `read` preserves EMPTY fields (a plain \t is
# IFS-whitespace and would collapse the empty url field, shifting columns):
#   scope <US> name <US> transport <US> oprun(0|1) <US> effbin <US> url
#     <US> envspec   (envspec = "K1=V1;;K2=V2", values are op:// refs or plain)
RECORDS="$(python3 - "$CLAUDE_JSON" <<'PY'
import json, os, sys
data = json.load(open(sys.argv[1]))

def effective_binary(cfg):
    """Real executable to look for; unwrap `op run -- X ...`."""
    cmd = cfg.get("command", "") or ""
    args = cfg.get("args", []) or []
    oprun = 0
    effbin = cmd
    if cmd == "op" and args[:1] == ["run"]:
        oprun = 1
        # token after the first standalone "--"
        if "--" in args:
            i = args.index("--")
            rest = args[i+1:]
            effbin = rest[0] if rest else "op"
        else:
            effbin = "op"
    return oprun, effbin

def emit(scope, servers):
    for name, cfg in (servers or {}).items():
        transport = cfg.get("type") or ("stdio" if "command" in cfg else "?")
        url = cfg.get("url", "") or ""
        oprun, effbin = effective_binary(cfg)
        env = cfg.get("env") or {}
        envspec = ";;".join(f"{k}={v}" for k, v in env.items() if isinstance(v, str))
        print("\x1f".join([scope, name, transport, str(oprun), effbin, url, envspec]))

emit("user", data.get("mcpServers"))
for proj, pcfg in (data.get("projects") or {}).items():
    emit("project", pcfg.get("mcpServers"))
PY
)"

[[ -n "$RECORDS" ]] || { printf 'No MCP servers found in %s\n' "$CLAUDE_JSON" >&2; exit 1; }

# ── helpers ────────────────────────────────────────────────────────────────────
# perl alarm = portable `timeout` (absent on macOS). alarm() survives exec(),
# so the timer kills the exec'd MCP process; SIGALRM-kill yields exit 142.
run_bounded() {  # run_bounded SECS CMD [ARGS...]   (stdin/stdout passed through)
  perl -e 'alarm shift; exec @ARGV or exit 127' "$@"
}

# Build an MCP initialize + initialized payload for the handshake.
init_payload() {
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"verify-mcp","version":"0.1"}}}'
  printf '%s\n' '{"jsonrpc":"2.0","method":"notifications/initialized","params":{}}'
}

# ── per-server evaluation ───────────────────────────────────────────────────────
NOW="$(date +%Y-%m-%dT%H:%M:%S%z)"
DATE="$(date +%Y-%m-%d)"
OVERALL_EXIT=0
RESULTS=""   # name|transport|binary|secret|net|handshake|status   (one per line)

note_worse() {  # bump OVERALL_EXIT toward the worst seen
  local code="$1"
  if [[ "$code" -gt "$OVERALL_EXIT" ]]; then OVERALL_EXIT="$code"; fi
}

while IFS=$'\x1f' read -r scope name transport oprun effbin url envspec; do
  [[ -z "${name:-}" ]] && continue
  if [[ -n "$ONLY_SERVER" && "$name" != "$ONLY_SERVER" ]]; then continue; fi

  binary_res="n/a"; secret_res="n/a"; net_res="n/a"; hs_res="skipped"
  worst=0   # 0 ok, 1 warn, 2 broken for this server

  # 1. binary present (stdio only)
  if [[ "$transport" == "stdio" ]]; then
    missing=""
    command -v "$effbin" >/dev/null 2>&1 || missing="$effbin"
    if [[ "$oprun" == "1" ]] && ! command -v op >/dev/null 2>&1; then
      missing="${missing:+$missing,}op"
    fi
    if [[ -z "$missing" ]]; then binary_res="present"; else binary_res="MISSING:$missing"; worst=2; fi
  fi

  # 2. op:// secret resolution
  if [[ -n "$envspec" ]]; then
    refs=()
    # envspec joins pairs with ';;'; split on ';' and collect the op:// refs.
    while IFS= read -r pair; do
      [[ "$pair" == *"=op://"* ]] && refs+=("${pair#*=}")
    done < <(printf '%s\n' "$envspec" | tr ';' '\n')
    if [[ ${#refs[@]} -gt 0 ]]; then
      if [[ "$OP_AVAILABLE" == "0" ]]; then
        secret_res="op-cli-missing"; [[ $worst -lt 2 ]] && worst=2
      elif [[ "$OP_SIGNED_IN" == "0" ]]; then
        secret_res="op-not-signed-in(${#refs[@]} ref)"; [[ $worst -lt 1 ]] && worst=1
      else
        bad=0; ok=0
        for r in "${refs[@]}"; do
          if op read "$r" >/dev/null 2>&1; then ok=$((ok+1)); else bad=$((bad+1)); fi
        done
        if [[ $bad -eq 0 ]]; then secret_res="resolves($ok)"; else secret_res="UNRESOLVED($bad/$((ok+bad)))"; worst=2; fi
      fi
    fi
  fi

  # 3. http reachability
  if [[ "$transport" == "http" && -n "$url" ]]; then
    if command -v curl >/dev/null 2>&1; then
      code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 8 "$url" 2>/dev/null || echo 000)"
      # Any HTTP response proves DNS+TCP+TLS. MCP streamable-HTTP endpoints
      # reject a bare GET with 405/406/400 BY DESIGN — that's healthy, not a
      # warning. Only no-response (000) is broken; 5xx is a server-side warn.
      if [[ "$code" == "000" ]]; then
        net_res="unreachable"; worst=2
      elif [[ "$code" =~ ^5 ]]; then
        net_res="reachable($code,5xx)"; [[ $worst -lt 1 ]] && worst=1
      else
        net_res="reachable($code)"
      fi
    else
      net_res="curl-missing"; [[ $worst -lt 1 ]] && worst=1
    fi
  fi

  # optional handshake (stdio only)
  if [[ "$DO_HANDSHAKE" == "1" && "$transport" == "stdio" && "$binary_res" == "present" ]]; then
    if [[ "$secret_res" == UNRESOLVED* || "$secret_res" == op-cli-missing ]]; then
      hs_res="skipped(secret)"
    else
      # Reconstruct: env K=V ... <command from config>. Re-read command/args
      # from config for this server via python (keeps quoting correct).
      cmdline="$(python3 - "$CLAUDE_JSON" "$scope" "$name" <<'PY'
import json, sys, shlex
data = json.load(open(sys.argv[1])); scope, name = sys.argv[2], sys.argv[3]
servers = data.get("mcpServers") if scope == "user" else None
if scope == "project":
    for _p, pc in (data.get("projects") or {}).items():
        s = (pc.get("mcpServers") or {})
        if name in s: servers = s; break
cfg = (servers or {}).get(name, {})
parts = []
for k, v in (cfg.get("env") or {}).items():
    if isinstance(v, str): parts.append(f"{k}={v}")
parts.append(cfg.get("command", ""))
parts += [str(a) for a in (cfg.get("args") or [])]
print(" ".join(shlex.quote(p) for p in parts))
PY
)"
      set +e
      hs_out="$(init_payload | run_bounded "$HS_TIMEOUT" env $cmdline 2>/dev/null | head -c 4000)"
      rc=$?
      set -e
      if [[ $rc -eq 142 ]]; then
        hs_res="timeout(${HS_TIMEOUT}s)"; [[ $worst -lt 1 ]] && worst=1
      elif printf '%s' "$hs_out" | grep -q '"result"'; then
        hs_res="ok"
      else
        hs_res="no-reply"; [[ $worst -lt 1 ]] && worst=1
      fi
    fi
  fi

  case "$worst" in
    0) status="OK" ;;
    1) status="WARN" ;;
    2) status="BROKEN" ;;
  esac
  note_worse "$worst"
  RESULTS+="$name|$transport|$binary_res|$secret_res|$net_res|$hs_res|$status"$'\n'
done <<<"$RECORDS"

[[ -n "$RESULTS" ]] || { printf 'No matching server%s\n' "${ONLY_SERVER:+: $ONLY_SERVER}" >&2; exit 2; }

# ── output ──────────────────────────────────────────────────────────────────────
if [[ "$DO_JSON" == "1" ]]; then
  # NB: feed $RESULTS on stdin and pass the program via -c. `python3 - <<PY`
  # would take its program from the heredoc, leaving sys.stdin empty.
  printf '%s' "$RESULTS" | MCP_DATE="$DATE" MCP_OVERALL="$OVERALL_EXIT" python3 -c '
import json, os, sys
rows = []
for line in sys.stdin.read().splitlines():
    if not line.strip(): continue
    n, t, b, s, net, hs, st = line.split("|")
    rows.append({"server": n, "transport": t, "binary": b, "secret": s,
                 "endpoint": net, "handshake": hs, "status": st})
print(json.dumps({"date": os.environ["MCP_DATE"],
                  "overall_exit": int(os.environ["MCP_OVERALL"]),
                  "servers": rows}, indent=2))
'
  exit "$OVERALL_EXIT"
fi

printf '# MCP Verification\n\n## Date\n%s\n\n' "$DATE"
if [[ "$OP_AVAILABLE" == "1" && "$OP_SIGNED_IN" == "0" ]]; then
  printf '> ⚠️ 1Password CLI present but not signed in (`op vault list` failed) — secret checks are advisory.\n\n'
fi
printf '| Server | Transport | Binary | Secret | Endpoint | Handshake | Status |\n'
printf '|---|---|---|---|---|---|---|\n'
printf '%s' "$RESULTS" | while IFS='|' read -r n t b s net hs st; do
  [[ -z "$n" ]] && continue
  printf '| %s | %s | %s | %s | %s | %s | **%s** |\n' "$n" "$t" "$b" "$s" "$net" "$hs" "$st"
done

printf '\n## Summary\n'
case "$OVERALL_EXIT" in
  0) printf 'Overall: **all checked servers OK**.\n' ;;
  1) printf 'Overall: **warnings present** — review the table (often `op` not signed in, or http non-2xx).\n' ;;
  2) printf 'Overall: **broken server(s)** — missing binary or unresolved `op://` secret (the usual `-32000` cause).\n' ;;
esac
[[ "$DO_HANDSHAKE" == "0" ]] && printf '\n_Static checks only. Re-run with `--handshake` for a live stdio `initialize` test._\n'
printf '\n---\n_Generated by `verify-mcp.sh` at %s. A connect requires a session restart after fixes._\n' "$NOW"

exit "$OVERALL_EXIT"
