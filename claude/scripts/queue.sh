#!/usr/bin/env bash
# queue.sh — Task queue manager backed by ~/.claude/queue/queue.yaml.
#
# Integrates with queue-gate.sh to honour current token constraints.
# Uses python3 + PyYAML for all YAML reads/writes.
#
# Queue item schema:
#   id             WP-YYYYMMDD-NNN  (auto-generated)
#   title          short human label
#   description    optional free text
#   owner_agent    agent responsible (orchestrator, toolsmith, codex, …)
#   model_tier     haiku | sonnet | opus | codex-gpt-5.5 | script
#   engine         claude | codex | gemini | script
#   fallback_tier   optional — tier to run on if model_tier's engine is out of tokens
#   fallback_engine optional — engine that fallback_tier runs on (cross-engine failover)
#   est_tokens     low | med | high
#   priority       P1 | P2 | P3
#   risk           low | med | high | critical
#   depends_on     list of WP ids  (empty = none)
#   parallel_group string | null
#   paths          list of files the WP will touch (wave conflict guard; empty = none)
#   goal_loop      bool
#   status         pending | ready | active | blocked | waiting-tokens |
#                  waiting-user | done | failed | deferred
#   created_at     ISO8601
#   updated_at     ISO8601
#   notes          optional free text
#
# Subcommands:
#   add     --title T [--owner A] [--tier T] [--engine E] [--priority P]
#           [--risk R] [--depends id1,id2] [--group G] [--goal-loop] [--desc D]
#           [--fallback-tier T] [--fallback-engine E] [--paths p1,p2]
#           Appends a new WP with status=pending. Prints the generated id.
#           Declaring a fallback lets `next` re-route the WP to another engine
#           when the primary tier is not admissible (cross-engine failover).
#           --paths lists files the WP will touch so `ready` can keep two
#           same-file WPs out of the same parallel wave.
#
#   list    [--status S]
#           Prints a table of work packages. Filter by status if given.
#
#   next    Returns the single highest-priority ready WP whose model_tier is in
#           the current admissible set from queue-gate.sh. If no primary tier is
#           admissible, returns the highest-priority WP whose fallback_tier IS
#           admissible as "NEXT (failover)". Prints "waiting-tokens" only when
#           neither primary nor fallback is admissible. Prints "none" when
#           nothing is ready.
#
#   ready   [--json]
#           Returns the whole NEXT WAVE — every ready, tier-admissible WP that
#           can be dispatched concurrently right now — instead of a single WP.
#           Honours the token gate cap (Green ≤5, Yellow ≤3, Red =1 + light
#           tiers only) and drops same-file (`paths`) collisions to a later
#           wave. The orchestrator launches the printed wave in ONE message
#           (multiple tool calls), each subagent model-pinned to its tier.
#
#   update  <id> <status>
#           Sets status + updated_at on a WP.
#
#   done    <id>
#           Shortcut: sets status=done + updated_at.
#
#   stats   Counts by status + current gate state.
#
# Usage:
#   queue.sh add --title "My task" [--tier sonnet] [--engine claude] ...
#   queue.sh list [--status pending]
#   queue.sh next
#   queue.sh ready [--json]
#   queue.sh update WP-20260525-001 active
#   queue.sh done   WP-20260525-001
#   queue.sh stats
#   queue.sh -h | --help
#
# Exit codes:
#   0  success
#   1  runtime error (bad id, parse failure, etc.)
#   2  bad usage
#
# Mutates queue.yaml only (add / update / done). Never deletes items.
# Owner: user. Registered in ~/.claude/scripts/README.md.

set -euo pipefail

# Pin the workspace venv (PyYAML) first on PATH so YAML subcommands resolve
# regardless of the caller's shell/PATH. Mirrors recipe-runner.sh. Falls
# through to Homebrew/system if the venv is absent (guarded below).
export PATH="$HOME/.claude/.venv/bin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# Fail-closed if PyYAML is unavailable, instead of leaking a Python traceback.
if ! python3 -c 'import yaml' >/dev/null 2>&1; then
  echo "queue.sh: PyYAML not available (need ~/.claude/.venv with PyYAML, or 'pip install pyyaml')." >&2
  exit 3
fi

QUEUE_FILE="${QUEUE_FILE:-$HOME/.claude/queue/queue.yaml}"
GATE_SCRIPT="${GATE_SCRIPT:-$HOME/.claude/scripts/queue-gate.sh}"

VALID_TIERS="haiku sonnet opus codex-gpt-5.5 script"
VALID_ENGINES="claude codex gemini script"
VALID_PRIORITIES="P1 P2 P3"
VALID_RISKS="low med high critical"
VALID_STATUSES="pending ready active blocked waiting-tokens waiting-user done failed deferred"

usage() {
  # Print the leading comment block (line 2 to the first non-comment line),
  # dropping that trailing code line. Robust to header growth.
  sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

die()  { echo "queue.sh: $*" >&2; exit 1; }
die2() { echo "queue.sh: $*" >&2; exit 2; }

contains() {
  local needle="$1"; shift
  for v in "$@"; do [[ "$v" == "$needle" ]] && return 0; done
  return 1
}

ensure_queue_file() {
  if [[ ! -f "$QUEUE_FILE" ]]; then
    mkdir -p "$(dirname "$QUEUE_FILE")"
    printf '# queue.yaml\nqueue: []\n' > "$QUEUE_FILE"
  fi
}

# ---------------------------------------------------------------------------
# Gate: get admissible tiers (JSON array) from queue-gate.sh; degrade on fail
# ---------------------------------------------------------------------------
_run_gate_json() {
  # Run queue-gate.sh --json; tolerate exit 1 (Red state) and capture stdout.
  # We use a temp file to decouple exit-code from set -e.
  local tmp; tmp="$(mktemp)"
  "$GATE_SCRIPT" --json >"$tmp" 2>/dev/null; local rc=$?
  cat "$tmp"; rm -f "$tmp"
  # rc 0=green/yellow, 1=red — both produce valid JSON on stdout; return 0 always
  return 0
}

admissible_tiers() {
  if [[ ! -x "$GATE_SCRIPT" ]]; then
    echo '["haiku","sonnet","script","codex","gemini"]'
    return
  fi
  local gout
  gout="$(_run_gate_json 2>/dev/null)" || gout=""
  if [[ -z "$gout" ]]; then
    # Degrade: assume Yellow (conservative)
    echo '["haiku","sonnet","script","codex","gemini"]'
    return
  fi
  echo "$gout" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(json.dumps(d.get("admissible_tiers",[])))' 2>/dev/null \
    || echo '["haiku","sonnet","script","codex","gemini"]'
}

gate_overall() {
  if [[ ! -x "$GATE_SCRIPT" ]]; then echo "unknown"; return; fi
  local gout
  gout="$(_run_gate_json 2>/dev/null)" || gout=""
  if [[ -z "$gout" ]]; then echo "unknown"; return; fi
  echo "$gout" | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("overall","unknown"))' 2>/dev/null \
    || echo "unknown"
}

# ---------------------------------------------------------------------------
# NEXT id generator — WP-YYYYMMDD-NNN
# ---------------------------------------------------------------------------
next_id() {
  local today; today="$(date +%Y%m%d)"
  local prefix="WP-${today}-"
  # Count existing ids with today's prefix to find next sequence number
  local count
  count="$(python3 - "$QUEUE_FILE" "$prefix" <<'PYEOF'
import sys, yaml, re
qfile, prefix = sys.argv[1], sys.argv[2]
with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []
nums = []
for it in items:
    iid = str(it.get("id",""))
    if iid.startswith(prefix):
        try: nums.append(int(iid[len(prefix):]))
        except ValueError: pass
print(max(nums) + 1 if nums else 1)
PYEOF
)"
  printf "%s%03d" "$prefix" "$count"
}

# ---------------------------------------------------------------------------
# Subcommand: add
# ---------------------------------------------------------------------------
cmd_add() {
  local title="" owner="orchestrator" tier="script" engine="script"
  local priority="P2" risk="low" depends="" group="" goal_loop="false" desc=""
  local fallback_tier="" fallback_engine="" paths=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --title)           title="${2:-}"; shift 2 ;;
      --owner)           owner="${2:-}"; shift 2 ;;
      --tier)            tier="${2:-}"; shift 2 ;;
      --engine)          engine="${2:-}"; shift 2 ;;
      --priority)        priority="${2:-}"; shift 2 ;;
      --risk)            risk="${2:-}"; shift 2 ;;
      --depends)         depends="${2:-}"; shift 2 ;;
      --group)           group="${2:-}"; shift 2 ;;
      --goal-loop)       goal_loop="true"; shift ;;
      --desc)            desc="${2:-}"; shift 2 ;;
      --fallback-tier)   fallback_tier="${2:-}"; shift 2 ;;
      --fallback-engine) fallback_engine="${2:-}"; shift 2 ;;
      --paths)           paths="${2:-}"; shift 2 ;;
      *) die2 "add: unknown arg: $1" ;;
    esac
  done

  [[ -n "$title" ]] || die2 "add: --title is required"
  contains "$tier"     $VALID_TIERS     || die2 "add: --tier must be one of: $VALID_TIERS"
  contains "$engine"   $VALID_ENGINES   || die2 "add: --engine must be one of: $VALID_ENGINES"
  contains "$priority" $VALID_PRIORITIES || die2 "add: --priority must be one of: $VALID_PRIORITIES"
  contains "$risk"     $VALID_RISKS     || die2 "add: --risk must be one of: $VALID_RISKS"
  [[ -z "$fallback_tier" ]]   || contains "$fallback_tier"   $VALID_TIERS   || die2 "add: --fallback-tier must be one of: $VALID_TIERS"
  [[ -z "$fallback_engine" ]] || contains "$fallback_engine" $VALID_ENGINES || die2 "add: --fallback-engine must be one of: $VALID_ENGINES"

  ensure_queue_file
  local id; id="$(next_id)"
  local now; now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

  python3 - "$QUEUE_FILE" "$id" "$title" "$desc" "$owner" "$tier" "$engine" \
            "$priority" "$risk" "$depends" "$group" "$goal_loop" "$now" \
            "$fallback_tier" "$fallback_engine" "$paths" <<'PYEOF'
import sys, yaml, re
from datetime import datetime

qfile, id_, title, desc, owner, tier, engine, priority, risk, \
    depends_raw, group, goal_loop_str, now, fallback_tier, fallback_engine, \
    paths_raw = sys.argv[1:]

depends = [d.strip() for d in depends_raw.split(",") if d.strip()] if depends_raw else []
paths = [p.strip() for p in paths_raw.split(",") if p.strip()] if paths_raw else []
group_val = group if group else None
goal_loop = goal_loop_str == "true"
fb_tier = fallback_tier if fallback_tier else None
fb_engine = fallback_engine if fallback_engine else None

with open(qfile) as f:
    data = yaml.safe_load(f) or {}

if "queue" not in data or data["queue"] is None:
    data["queue"] = []

item = {
    "id":             id_,
    "title":          title,
    "description":    desc,
    "owner_agent":    owner,
    "model_tier":     tier,
    "engine":         engine,
    "fallback_tier":   fb_tier,
    "fallback_engine": fb_engine,
    "est_tokens":     "med",
    "priority":       priority,
    "risk":           risk,
    "depends_on":     depends,
    "parallel_group": group_val,
    "paths":          paths,
    "goal_loop":      goal_loop,
    "status":         "pending",
    "created_at":     now,
    "updated_at":     now,
    "notes":          "",
}
data["queue"].append(item)

with open(qfile, "w") as f:
    yaml.dump(data, f, allow_unicode=True, sort_keys=False)

print(id_)
PYEOF
}

# ---------------------------------------------------------------------------
# Subcommand: list
# ---------------------------------------------------------------------------
cmd_list() {
  local filter_status=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --status) filter_status="${2:-}"; shift 2 ;;
      *) die2 "list: unknown arg: $1" ;;
    esac
  done

  ensure_queue_file

  python3 - "$QUEUE_FILE" "$filter_status" <<'PYEOF'
import sys, yaml

qfile, fstatus = sys.argv[1], sys.argv[2]
with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []

if fstatus:
    items = [i for i in items if i.get("status","") == fstatus]

if not items:
    print("(no items)")
    sys.exit(0)

fmt = "{:<20} {:<3} {:<16} {:<14} {:<10} {:<18}"
print(fmt.format("ID", "Pri", "Status", "Tier", "Risk", "Title"))
print("-" * 85)
for it in items:
    print(fmt.format(
        str(it.get("id",""))[:20],
        str(it.get("priority",""))[:3],
        str(it.get("status",""))[:16],
        str(it.get("model_tier",""))[:14],
        str(it.get("risk",""))[:10],
        str(it.get("title",""))[:18],
    ))
PYEOF
}

# ---------------------------------------------------------------------------
# Subcommand: next
# ---------------------------------------------------------------------------
cmd_next() {
  ensure_queue_file
  local tiers_json; tiers_json="$(admissible_tiers)"

  python3 - "$QUEUE_FILE" "$tiers_json" <<'PYEOF'
import sys, json, yaml

qfile = sys.argv[1]
admissible = json.loads(sys.argv[2])

with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []

done_ids = {it["id"] for it in items if it.get("status") == "done"}
pmap = {"P1": 1, "P2": 2, "P3": 3}

# A WP is ready if status in (pending, ready) and all depends_on are done
def is_ready(it):
    if it.get("status") not in ("pending", "ready"):
        return False
    return all(d in done_ids for d in (it.get("depends_on") or []))

ready = [it for it in items if is_ready(it)]
ready.sort(key=lambda x: pmap.get(x.get("priority","P3"), 9))

if not ready:
    print("none — no work package is currently ready")
    sys.exit(0)

# Tier name in queue may differ from admissible list entry (e.g. codex-gpt-5.5 vs codex)
def tier_admissible(tier):
    if tier in admissible:
        return True
    # codex-gpt-5.5 matches "codex" in admissible list
    if tier.startswith("codex") and "codex" in admissible:
        return True
    return False

# Pass 1 — primary tier admissible (no failover needed)
for wp in ready:
    t = wp.get("model_tier", "script")
    if tier_admissible(t):
        print(f"NEXT: {wp['id']}  [{wp['priority']}]  tier={t}  status={wp['status']}  title={wp['title']!r}")
        sys.exit(0)

# Pass 2 — failover: primary not admissible, but a declared fallback_tier is
for wp in ready:
    ft = wp.get("fallback_tier")
    if ft and tier_admissible(ft):
        pt = wp.get("model_tier", "script")
        fe = wp.get("fallback_engine") or "?"
        print(f"NEXT (failover): {wp['id']}  [{wp['priority']}]  primary={pt} unavailable → run on tier={ft} engine={fe}  status={wp['status']}  title={wp['title']!r}")
        sys.exit(0)

# Neither primary nor fallback admissible — report the top one as waiting-tokens
top = ready[0]
t = top.get("model_tier","script")
ft = top.get("fallback_tier")
extra = f" (fallback {ft} also unavailable)" if ft else " (no fallback declared)"
print(f"waiting-tokens: {top['id']}  [{top['priority']}]  tier={t}{extra}  not in admissible set {admissible}")
print("No ready WP has an admissible primary or fallback model tier given current token state.")
PYEOF
}

# ---------------------------------------------------------------------------
# Subcommand: ready — return the whole next dispatchable WAVE
# ---------------------------------------------------------------------------
cmd_ready() {
  local as_json="plain"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --json) as_json="json"; shift ;;
      *) die2 "ready: unknown arg: $1" ;;
    esac
  done
  ensure_queue_file
  local tiers_json; tiers_json="$(admissible_tiers)"
  local overall;    overall="$(gate_overall)"

  python3 - "$QUEUE_FILE" "$tiers_json" "$overall" "$as_json" <<'PYEOF'
import sys, json, yaml

qfile      = sys.argv[1]
admissible = json.loads(sys.argv[2])
overall    = sys.argv[3]
as_json    = sys.argv[4] == "json"

# Concurrency cap by gate state. Red = serialize (1) + light tiers only.
CAPS = {"green": 5, "yellow": 3, "red": 1, "unknown": 3}
cap  = CAPS.get(overall, 3)
LIGHT = {"script", "haiku"}

with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []
done_ids = {it["id"] for it in items if it.get("status") == "done"}
pmap = {"P1": 1, "P2": 2, "P3": 3}

def is_ready(it):
    if it.get("status") not in ("pending", "ready"):
        return False
    return all(d in done_ids for d in (it.get("depends_on") or []))

def tier_admissible(tier):
    if tier in admissible:
        return True
    if tier.startswith("codex") and "codex" in admissible:
        return True
    return False

def effective_tier(it):
    # (tier, is_failover) or (None, False) if neither primary nor fallback admissible
    t = it.get("model_tier", "script")
    if tier_admissible(t):
        return t, False
    ft = it.get("fallback_tier")
    if ft and tier_admissible(ft):
        return ft, True
    return None, False

ready = [it for it in items if is_ready(it)]
ready.sort(key=lambda x: pmap.get(x.get("priority", "P3"), 9))

wave, deferred = [], []
used_paths = set()
for it in ready:
    t, failover = effective_tier(it)
    if t is None:
        deferred.append((it, "tier"));        continue
    if overall == "red" and t not in LIGHT:
        deferred.append((it, "red-gate"));    continue
    paths = set(it.get("paths") or [])
    if paths & used_paths:
        deferred.append((it, "path-conflict")); continue
    if len(wave) >= cap:
        deferred.append((it, "cap"));         continue
    wave.append((it, t, failover))
    used_paths |= paths

if as_json:
    out = {
        "gate": overall, "cap": cap,
        "wave": [{
            "id": it["id"], "tier": t, "failover": fo,
            "owner_agent": it.get("owner_agent"), "engine": it.get("engine"),
            "priority": it.get("priority"), "parallel_group": it.get("parallel_group"),
            "goal_loop": it.get("goal_loop", False),
            "paths": it.get("paths") or [], "title": it.get("title"),
        } for (it, t, fo) in wave],
        "deferred": [{"id": it["id"], "reason": r,
                      "priority": it.get("priority"),
                      "tier": it.get("model_tier")} for (it, r) in deferred],
    }
    print(json.dumps(out, indent=2))
    sys.exit(0)

if not wave:
    if not ready:
        print("none — no work package is currently ready")
    else:
        print(f"waiting — {len(ready)} ready WP(s), none dispatchable under gate={overall.upper()}")
        for it, r in deferred[:10]:
            print(f"  hold: {it['id']} [{it.get('priority')}] tier={it.get('model_tier')} reason={r}")
    sys.exit(0)

plural = "s" if len(wave) != 1 else ""
print(f"WAVE ({len(wave)} WP{plural}, gate={overall.upper()}, cap={cap}) — dispatch together in ONE message:")
for it, t, fo in wave:
    fo_s  = " (failover)" if fo else ""
    grp   = it.get("parallel_group")
    grp_s = f"  group={grp}" if grp else ""
    gl_s  = "  [goal-loop]" if it.get("goal_loop") else ""
    print(f"  -> {it['id']}  [{it.get('priority')}]  {it.get('owner_agent')}@{t}{fo_s}  engine={it.get('engine')}{grp_s}{gl_s}  title={it.get('title')!r}")
if deferred:
    print(f"\nDeferred to a later wave ({len(deferred)}):")
    for it, r in deferred[:10]:
        print(f"  hold: {it['id']} [{it.get('priority')}] reason={r}")
PYEOF
}

# ---------------------------------------------------------------------------
# Subcommand: update
# ---------------------------------------------------------------------------
cmd_update() {
  local id="${1:-}"; local new_status="${2:-}"
  [[ -n "$id" && -n "$new_status" ]] || die2 "update: requires <id> <status>"
  contains "$new_status" $VALID_STATUSES || die2 "update: status must be one of: $VALID_STATUSES"
  ensure_queue_file

  python3 - "$QUEUE_FILE" "$id" "$new_status" <<'PYEOF'
import sys, yaml
from datetime import datetime, timezone

qfile, id_, status = sys.argv[1:]
with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []
found = False
for it in items:
    if it.get("id") == id_:
        it["status"] = status
        it["updated_at"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        found = True
        break
if not found:
    print(f"queue.sh: id '{id_}' not found", file=sys.stderr)
    sys.exit(1)
with open(qfile, "w") as f:
    yaml.dump(data, f, allow_unicode=True, sort_keys=False)
print(f"updated: {id_} → {status}")
PYEOF
}

# ---------------------------------------------------------------------------
# Subcommand: done
# ---------------------------------------------------------------------------
cmd_done() {
  local id="${1:-}"
  [[ -n "$id" ]] || die2 "done: requires <id>"
  cmd_update "$id" "done"
}

# ---------------------------------------------------------------------------
# Subcommand: stats
# ---------------------------------------------------------------------------
cmd_stats() {
  ensure_queue_file
  local overall; overall="$(gate_overall)"

  python3 - "$QUEUE_FILE" "$overall" <<'PYEOF'
import sys, yaml
from collections import Counter

qfile, overall = sys.argv[1], sys.argv[2]
with open(qfile) as f:
    data = yaml.safe_load(f) or {}
items = data.get("queue", []) or []

counts = Counter(it.get("status","unknown") for it in items)
total = len(items)

print(f"queue stats — gate: {overall.upper()}  total WPs: {total}")
print("")
order = ["pending","ready","active","blocked","waiting-tokens","waiting-user","done","failed","deferred"]
for s in order:
    if counts.get(s,0):
        print(f"  {s:<18} {counts[s]}")
for s, c in counts.items():
    if s not in order:
        print(f"  {s:<18} {c}")
PYEOF
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
if [[ $# -eq 0 ]]; then
  usage; exit 2
fi

case "$1" in
  add)    shift; cmd_add    "$@" ;;
  list)   shift; cmd_list   "$@" ;;
  next)   shift; cmd_next   "$@" ;;
  ready)  shift; cmd_ready  "$@" ;;
  update) shift; cmd_update "$@" ;;
  done)   shift; cmd_done   "$@" ;;
  stats)  shift; cmd_stats  "$@" ;;
  -h|--help) usage; exit 0 ;;
  *) die2 "unknown subcommand: $1. Use -h for help." ;;
esac
