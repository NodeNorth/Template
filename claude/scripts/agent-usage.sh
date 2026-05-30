#!/usr/bin/env bash
# agent-usage.sh — Per-agent invocation telemetry across all Claude Code sessions.
#
# Scans ~/.claude/projects/*/subagents/agent-*.meta.json to tally per-agentType:
#   - Invocation count
#   - Total output tokens (summed from the paired .jsonl)
#   - Last-used date (file mtime)
#
# Cross-references ~/.claude/agents/registry.yaml for registered specialist agents.
# Registered agents with 0 observed invocations are flagged ARCHIVE-CANDIDATE.
# Observed agentTypes that are NOT registered specialists are listed separately.
#
# Usage:
#   agent-usage.sh              # human table sorted by usage desc
#   agent-usage.sh --json       # machine-readable JSON to stdout
#   agent-usage.sh -h|--help
#
# Exit codes:
#   0  ok
#   2  bad usage / missing inputs
#
# Read-only. No network. No secrets.
#
# Owner: user. Registered in ~/.claude/scripts/README.md. WP-007.

set -euo pipefail

CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
REGISTRY="${CLAUDE_DIR}/agents/registry.yaml"
JSON_MODE=0

# ── arg parsing ───────────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --json)    JSON_MODE=1; shift ;;
    *) printf 'agent-usage.sh: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

# ── read registered agent names from registry.yaml (grep/awk, no PyYAML) ─────
# Extract lines like:   - name: orchestrator
if [[ ! -f "$REGISTRY" ]]; then
  printf 'ERROR: registry not found: %s\n' "$REGISTRY" >&2
  exit 2
fi
mapfile -t REGISTERED_AGENTS < <(grep -E '^\s+-\s+name:' "$REGISTRY" | awk '{print $NF}')

# ── collect telemetry via Python (stdlib only, no PyYAML) ─────────────────────
TELEMETRY_JSON="$(python3 - "$PROJECTS_DIR" <<'PYEOF'
import json, os, sys, glob, datetime

projects_dir = sys.argv[1]
# agentType -> {count, output_tokens, last_mtime}
stats = {}

meta_pattern = os.path.join(projects_dir, "*/*/subagents/agent-*.meta.json")
for meta_path in glob.glob(meta_pattern):
    try:
        with open(meta_path) as f:
            meta = json.load(f)
    except (json.JSONDecodeError, OSError):
        continue

    agent_type = meta.get("agentType", "unknown")
    mtime = os.path.getmtime(meta_path)

    # paired JSONL: same directory, same stem, .jsonl extension
    jsonl_path = meta_path.replace(".meta.json", ".jsonl")
    output_tokens = 0
    if os.path.exists(jsonl_path):
        try:
            with open(jsonl_path) as f:
                for line in f:
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        obj = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    usage = None
                    if isinstance(obj.get("message"), dict):
                        usage = obj["message"].get("usage")
                    if usage and isinstance(usage, dict):
                        output_tokens += usage.get("output_tokens", 0)
        except OSError:
            pass

    if agent_type not in stats:
        stats[agent_type] = {"count": 0, "output_tokens": 0, "last_mtime": 0}
    stats[agent_type]["count"] += 1
    stats[agent_type]["output_tokens"] += output_tokens
    if mtime > stats[agent_type]["last_mtime"]:
        stats[agent_type]["last_mtime"] = mtime

# convert mtime to ISO date string
result = {}
for at, s in stats.items():
    dt = datetime.datetime.fromtimestamp(s["last_mtime"], tz=datetime.timezone.utc) if s["last_mtime"] else None
    result[at] = {
        "count": s["count"],
        "output_tokens": s["output_tokens"],
        "last_used": dt.strftime("%Y-%m-%d") if dt else "unknown"
    }
print(json.dumps(result))
PYEOF
)"

if [[ -z "$TELEMETRY_JSON" ]]; then
  printf 'ERROR: no telemetry data collected\n' >&2
  exit 2
fi

# ── classify and render ───────────────────────────────────────────────────────
python3 - "$TELEMETRY_JSON" "$JSON_MODE" "${REGISTERED_AGENTS[@]+"${REGISTERED_AGENTS[@]}"}" <<'PYEOF'
import json, sys

telemetry  = json.loads(sys.argv[1])
json_mode  = sys.argv[2] == "1"
registered = set(sys.argv[3:]) if len(sys.argv) > 3 else set()

# Non-specialist agentTypes (these show in "Unregistered" table, not archive list)
NON_SPECIALIST = {"Explore", "general-purpose", "Plan", "claude-code-guide"}

specialist_rows = []
for at in registered:
    t = telemetry.get(at, {"count": 0, "output_tokens": 0, "last_used": "never"})
    specialist_rows.append({
        "agent":         at,
        "invocations":   t["count"],
        "output_tokens": t["output_tokens"],
        "last_used":     t["last_used"] if t["count"] > 0 else "never",
        "status":        "ARCHIVE-CANDIDATE" if t["count"] == 0 else "active",
    })
specialist_rows.sort(key=lambda r: (-r["invocations"], r["agent"]))

# Observed types not in registered and not already a known non-specialist
unregistered_rows = []
for at, t in telemetry.items():
    if at not in registered and at not in NON_SPECIALIST:
        unregistered_rows.append({
            "agent":         at,
            "invocations":   t["count"],
            "output_tokens": t["output_tokens"],
            "last_used":     t["last_used"],
        })
unregistered_rows.sort(key=lambda r: -r["invocations"])

# Non-specialist built-ins (Explore, general-purpose, Plan, …)
builtin_rows = []
for at in NON_SPECIALIST:
    if at in telemetry:
        t = telemetry[at]
        builtin_rows.append({
            "agent":         at,
            "invocations":   t["count"],
            "output_tokens": t["output_tokens"],
            "last_used":     t["last_used"],
        })
builtin_rows.sort(key=lambda r: -r["invocations"])

archive_candidates = [r["agent"] for r in specialist_rows if r["status"] == "ARCHIVE-CANDIDATE"]

if json_mode:
    print(json.dumps({
        "specialists":         specialist_rows,
        "unregistered":        unregistered_rows,
        "builtins":            builtin_rows,
        "archive_candidates":  archive_candidates,
    }, indent=2))
    sys.exit(0)

# ── human table ───────────────────────────────────────────────────────────────
W = 22  # agent column width

def hdr(title):
    print(f"\n{'─'*60}")
    print(title)
    print(f"{'─'*60}")
    print(f"{'Agent':<{W}} {'Invocations':>12} {'Output Tok':>12} {'Last Used':>12}  Status")
    print(f"{'-'*W}  {'-'*11}  {'-'*11}  {'-'*10}  ------")

def row(r, extra=""):
    status = r.get("status", "")
    mark   = "  ** ARCHIVE-CANDIDATE **" if status == "ARCHIVE-CANDIDATE" else ""
    print(f"{r['agent']:<{W}} {r['invocations']:>12} {r['output_tokens']:>12,} {r['last_used']:>12}{mark}")

print("# Agent Usage Telemetry")
print("# Source: ~/.claude/projects/*/subagents/agent-*.meta.json")

hdr("## Registered Specialists")
for r in specialist_rows:
    row(r)

if unregistered_rows:
    hdr("## Observed but NOT Registered (custom/one-off)")
    for r in unregistered_rows:
        row(r)

if builtin_rows:
    hdr("## Claude Built-ins (Explore / general-purpose / Plan)")
    for r in builtin_rows:
        row(r)

print(f"\n{'─'*60}")
print(f"Archive candidates ({len(archive_candidates)}): {', '.join(archive_candidates) if archive_candidates else 'none'}")
print(f"Total meta files scanned: {sum(t['count'] for t in {**{r['agent']:{'count':r['invocations']} for r in specialist_rows}, **{r['agent']:{'count':r['invocations']} for r in unregistered_rows}, **{r['agent']:{'count':r['invocations']} for r in builtin_rows}}.values())}")
PYEOF
