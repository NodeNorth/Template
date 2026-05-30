#!/usr/bin/env bash
# queue-gate.sh — Token-aware gate: reports current spend/burn across Claude, Codex, and Gemini
# and derives the set of admissible model tiers the task queue may dispatch right now.
#
# Data sources (all via `npx -y ccusage@latest`; network / parse failures degrade gracefully):
#   Claude  : ccusage blocks --active --json  → .blocks[0].costUSD, .burnRate.tokensPerMinute,
#             .projection.totalCost
#   Codex   : ccusage codex daily --json      → .daily[-1].costUSD   (today's spend)
#   Gemini  : ccusage gemini daily --json     → .daily[-1].totalCost  (best-effort; rarely populated)
#
# State thresholds (Max 20x calibration — from ~/.claude/agents/orchestrator.md).
# The Claude $ figures gauge a Max 20x subscription window (large headroom). Codex/Gemini
# are SEPARATE API spend (not covered by the Claude plan) with generous ceilings — used
# liberally per user direction; their ceilings flag only a runaway day, not normal use.
#   Claude  Green   costUSD < $40    AND  burn < 400 000 tok/min
#           Yellow  costUSD $40–90   OR   burn 400 000–800 000 tok/min
#           Red     costUSD > $90    OR   projection > $250   OR  burn > 800 000 tok/min
#   Codex   constrained if today's costUSD > $150
#   Gemini  constrained if today's costUSD > $80  (best-effort; rarely populated)
#
# Admissible model tiers:
#   Green   → opus, sonnet, haiku, script, codex (unless constrained), gemini
#   Yellow  → opus, sonnet, haiku, script, codex (unless constrained), gemini  [advisory: watch burn]
#   Red     → sonnet, haiku, script, codex (unless constrained), gemini  [opus deferred]
#   Unknown → treated as Yellow (conservative)
#
# --json also emits an advisory `fallback_mapping` (cross-engine failover defaults): which
# tier/engine to fall back to when a primary is unavailable. Advisory only — queue.sh applies
# the actual failover using each WP's own fallback_tier/fallback_engine.
#
# Usage:
#   queue-gate.sh          # human-readable summary
#   queue-gate.sh --json   # machine-readable JSON (consumed by queue.sh next / stats)
#   queue-gate.sh -h | --help
#
# Exit codes:
#   0  Green or Yellow (queue may proceed)
#   1  Red (queue should restrict; callers may branch on this)
#   2  Bad usage
#
# Pure read-only. No secrets. No writes. Network failure degrades gracefully.
# Owner: user. Registered in ~/.claude/scripts/README.md.

set -euo pipefail

JSON=0

usage() {
  sed -n '2,38p' "$0" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json) JSON=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "queue-gate.sh: unknown arg: $1" >&2; usage >&2; exit 2 ;;
  esac
done

CCUSAGE="npx -y ccusage@latest"

# ---------------------------------------------------------------------------
# Fetch helpers — each returns JSON on stdout or empty string on failure
# ---------------------------------------------------------------------------
fetch_claude() {
  $CCUSAGE blocks --active --json 2>/dev/null || true
}

fetch_codex() {
  $CCUSAGE codex daily --json 2>/dev/null || true
}

fetch_gemini() {
  $CCUSAGE gemini daily --json 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Parse with python3 (stdlib only; PyYAML not needed here)
# ---------------------------------------------------------------------------
parse_claude() {
  local raw="$1"
  python3 - "$raw" <<'PYEOF'
import sys, json

raw = sys.argv[1]
NULL = "null"
try:
    data = json.loads(raw)
    b = data.get("blocks", [None])[0]
    if not b:
        raise ValueError("no block")
    cost   = b.get("costUSD", None)
    burn   = b.get("burnRate", {}).get("tokensPerMinute", None)
    proj   = b.get("projection", {}).get("totalCost", None)

    # Classify (Max 20x calibration)
    if cost is None or burn is None:
        state = "unknown"
    elif cost > 90 or (proj is not None and proj > 250) or burn > 800000:
        state = "red"
    elif cost >= 40 or burn >= 400000:
        state = "yellow"
    else:
        state = "green"

    print(json.dumps({
        "state": state,
        "costUSD": round(cost, 4) if cost is not None else None,
        "burn": int(burn) if burn is not None else None,
        "projection": round(proj, 4) if proj is not None else None,
    }))
except Exception:
    print(json.dumps({"state": "unknown", "costUSD": None, "burn": None, "projection": None}))
PYEOF
}

parse_codex() {
  local raw="$1"
  python3 - "$raw" <<'PYEOF'
import sys, json
raw = sys.argv[1]
try:
    data = json.loads(raw)
    daily = data.get("daily", [])
    if not daily:
        raise ValueError("no daily data")
    cost = daily[-1].get("costUSD", None)
    # Codex = separate API spend (not covered by the Claude Max 20x plan). Generous
    # ceiling per user direction ("use to the max"); flags only a runaway day.
    state = "constrained" if (cost is not None and cost > 150) else "ok"
    print(json.dumps({"state": state, "costUSD": round(cost, 4) if cost is not None else None}))
except Exception:
    print(json.dumps({"state": "unknown", "costUSD": None}))
PYEOF
}

parse_gemini() {
  local raw="$1"
  python3 - "$raw" <<'PYEOF'
import sys, json
raw = sys.argv[1]
try:
    data = json.loads(raw)
    daily = data.get("daily", [])
    if not daily:
        raise ValueError("no daily data")
    cost = daily[-1].get("totalCost", None)
    # Gemini = separate API spend; generous ceiling (used liberally). Rarely populated.
    state = "constrained" if (cost is not None and cost > 80) else "ok"
    print(json.dumps({"state": state, "costUSD": round(cost, 4) if cost is not None else None}))
except Exception:
    print(json.dumps({"state": "unknown", "costUSD": None}))
PYEOF
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
raw_claude="$(fetch_claude)"
raw_codex="$(fetch_codex)"
raw_gemini="$(fetch_gemini)"

claude_json="$(parse_claude "$raw_claude")"
codex_json="$(parse_codex   "$raw_codex")"
gemini_json="$(parse_gemini "$raw_gemini")"

# Derive overall state and admissible tiers
admissible="$(python3 - "$claude_json" "$codex_json" "$gemini_json" <<'PYEOF'
import sys, json

claude  = json.loads(sys.argv[1])
codex   = json.loads(sys.argv[2])
gemini  = json.loads(sys.argv[3])

cs = claude["state"]   # green / yellow / red / unknown
xs = codex["state"]    # ok / constrained / unknown
gs = gemini["state"]   # ok / constrained / unknown

# Unknown → conservative Yellow
if cs == "unknown":
    cs = "yellow"

# Overall: Red wins, then Yellow, then Green
overall = cs  # claude drives overall gate

tiers = ["script"]  # always admissible

if cs == "green":
    tiers += ["haiku", "sonnet", "opus"]
elif cs == "yellow":
    tiers += ["haiku", "sonnet", "opus"]   # Max 20x: Yellow is advisory; opus still allowed
else:  # red
    tiers += ["haiku", "sonnet"]           # rare/heavy session: defer opus, keep sonnet

if xs not in ("constrained",):
    tiers.append("codex")

if gs not in ("constrained",):
    tiers.append("gemini")

print(json.dumps({"overall": overall, "admissible": tiers}))
PYEOF
)"

overall="$(echo "$admissible" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["overall"])')"
tiers_list="$(echo "$admissible" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(", ".join(d["admissible"]))')"

if [[ $JSON -eq 1 ]]; then
  python3 - "$overall" "$admissible" "$claude_json" "$codex_json" "$gemini_json" <<'PYEOF'
import sys, json

overall  = sys.argv[1]
adm      = json.loads(sys.argv[2])
claude   = json.loads(sys.argv[3])
codex    = json.loads(sys.argv[4])
gemini   = json.loads(sys.argv[5])

out = {
    "overall": overall,
    "claude": claude,
    "codex":  codex,
    "gemini": gemini,
    "admissible_tiers": adm["admissible"],
    # Advisory cross-engine failover defaults (orchestrator.md doctrine).
    # queue.sh applies failover per each WP's own fallback_tier/fallback_engine.
    "fallback_mapping": {
        "opus":   ["codex", "sonnet"],
        "codex":  ["opus", "sonnet"],
        "gemini": ["codex", "opus"],
        "sonnet": ["codex"],
    },
}
print(json.dumps(out, indent=2))
PYEOF
else
  claude_cost="$(echo "$claude_json" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["costUSD"] if d["costUSD"] is not None else "n/a")')"
  claude_burn="$(echo "$claude_json" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["burn"] if d["burn"] is not None else "n/a")')"
  claude_proj="$(echo "$claude_json" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["projection"] if d["projection"] is not None else "n/a")')"
  codex_cost="$(echo  "$codex_json"  | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["costUSD"] if d["costUSD"] is not None else "n/a")')"
  gemini_cost="$(echo "$gemini_json" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["costUSD"] if d["costUSD"] is not None else "n/a")')"
  codex_state="$(echo "$codex_json"  | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["state"])')"
  gemini_state="$(echo "$gemini_json"| python3 -c 'import sys,json; d=json.load(sys.stdin); print(d["state"])')"

  echo "queue-gate: overall=${overall^^}"
  echo ""
  echo "  Claude  : state=${overall}  cost=\$${claude_cost}  burn=${claude_burn} tok/min  proj=\$${claude_proj}"
  echo "  Codex   : state=${codex_state}  cost=\$${codex_cost} today"
  echo "  Gemini  : state=${gemini_state}  cost=\$${gemini_cost} today (best-effort)"
  echo ""
  echo "  Admissible tiers: ${tiers_list}"
fi

# Exit 1 if Red
if [[ "$overall" == "red" ]]; then
  exit 1
fi
exit 0
