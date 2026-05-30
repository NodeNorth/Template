#!/usr/bin/env bash
# task-verdict.sh — Low-friction per-task verdict logger.
#
# Captures Efficient / Inefficient / Failure verdicts + optional cost per task
# to build routing intuition over time (ADR-0023). Replaces high-friction scorecards.
#
# Subcommands:
#   log    --task LABEL --verdict E|I|F [--cost N] [--note TEXT]
#              Append one JSON line to ~/.claude/metadata/task-verdicts.jsonl
#   report [--since YYYY-MM-DD]
#              Summarize: counts by verdict, total/avg cost, last ~10 entries
#
# Usage:
#   task-verdict.sh log --task "council-review" --verdict E --cost 130 --note "system review"
#   task-verdict.sh report
#   task-verdict.sh report --since 2026-05-20
#   task-verdict.sh -h|--help
#
# Verdicts:
#   E  Efficient   — task completed well with good routing
#   I  Inefficient — task completed but routing/cost was suboptimal
#   F  Failure     — task failed or aborted
#
# Output file: ~/.claude/metadata/task-verdicts.jsonl  (mode 600, created if missing)
#
# Exit codes:
#   0  ok
#   1  validation error
#   2  bad usage
#
# Owner: user. Registered in ~/.claude/scripts/README.md. WP-003.

set -euo pipefail

VERDICTS_FILE="${TASK_VERDICTS_FILE:-$HOME/.claude/metadata/task-verdicts.jsonl}"

# ── usage helper ──────────────────────────────────────────────────────────────
usage() {
  sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

[[ $# -eq 0 ]] && usage 2

SUBCMD="$1"; shift

# ── shared: ensure output file exists with mode 600 ───────────────────────────
ensure_file() {
  local dir
  dir="$(dirname "$VERDICTS_FILE")"
  [[ -d "$dir" ]] || mkdir -p "$dir"
  if [[ ! -f "$VERDICTS_FILE" ]]; then
    touch "$VERDICTS_FILE"
    chmod 600 "$VERDICTS_FILE"
  fi
}

# ── subcommand: log ───────────────────────────────────────────────────────────
cmd_log() {
  local task="" verdict="" cost="" note=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --task)    task="${2:-}";    shift 2 ;;
      --verdict) verdict="${2:-}"; shift 2 ;;
      --cost)    cost="${2:-}";    shift 2 ;;
      --note)    note="${2:-}";    shift 2 ;;
      -h|--help) usage 0 ;;
      *) printf 'task-verdict.sh log: unknown argument: %s\n' "$1" >&2; exit 2 ;;
    esac
  done

  # ── validation ──────────────────────────────────────────────────────────────
  [[ -z "$task" ]]    && { printf 'ERROR: --task is required\n' >&2; exit 1; }
  [[ -z "$verdict" ]] && { printf 'ERROR: --verdict is required\n' >&2; exit 1; }

  case "$verdict" in
    E|I|F) ;;
    *) printf 'ERROR: --verdict must be E, I, or F (got: %s)\n' "$verdict" >&2; exit 1 ;;
  esac

  if [[ -n "$cost" ]] && ! [[ "$cost" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    printf 'ERROR: --cost must be a non-negative number (got: %s)\n' "$cost" >&2; exit 1
  fi

  ensure_file

  # ── build and append JSON line ───────────────────────────────────────────────
  python3 - "$task" "$verdict" "$cost" "$note" "$VERDICTS_FILE" <<'PYEOF'
import json, sys, datetime

task, verdict, cost, note, out_file = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]

verdict_labels = {"E": "Efficient", "I": "Inefficient", "F": "Failure"}
record = {
    "ts":      datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "task":    task,
    "verdict": verdict,
    "label":   verdict_labels[verdict],
}
if cost:
    record["cost"] = float(cost)
if note:
    record["note"] = note

with open(out_file, "a") as f:
    f.write(json.dumps(record) + "\n")

print(f"Logged: [{record['ts']}] {task} → {verdict} ({record['label']})" +
      (f" cost={cost}" if cost else "") +
      (f" note={note!r}" if note else ""))
PYEOF
}

# ── subcommand: report ────────────────────────────────────────────────────────
cmd_report() {
  local since=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --since) since="${2:-}"; shift 2 ;;
      -h|--help) usage 0 ;;
      *) printf 'task-verdict.sh report: unknown argument: %s\n' "$1" >&2; exit 2 ;;
    esac
  done

  ensure_file

  python3 - "$VERDICTS_FILE" "$since" <<'PYEOF'
import json, sys

out_file = sys.argv[1]
since    = sys.argv[2] if len(sys.argv) > 2 else ""

records = []
try:
    with open(out_file) as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                records.append(json.loads(line))
            except json.JSONDecodeError:
                pass
except FileNotFoundError:
    pass

# filter by date
if since:
    records = [r for r in records if r.get("ts", "") >= since]

if not records:
    print("No verdict records" + (f" since {since}" if since else "") + ".")
    sys.exit(0)

# counts
from collections import Counter
counts = Counter(r["verdict"] for r in records)
total  = len(records)

costs  = [r["cost"] for r in records if "cost" in r]
total_cost = sum(costs)
avg_cost   = total_cost / len(costs) if costs else 0

print("# Task Verdict Report")
if since:
    print(f"# Since: {since}")
print(f"# Total records: {total}")
print()
print("## Verdict counts")
for v, label in [("E","Efficient"), ("I","Inefficient"), ("F","Failure")]:
    pct = counts[v] / total * 100 if total else 0
    bar = "█" * int(pct / 5)
    print(f"  {v} ({label:<12}) {counts[v]:>4}  {pct:5.1f}%  {bar}")

print()
print("## Cost summary")
if costs:
    print(f"  Entries with cost: {len(costs)} / {total}")
    print(f"  Total cost: ${total_cost:,.0f}")
    print(f"  Avg cost:   ${avg_cost:,.0f}")
else:
    print("  No cost data recorded.")

print()
print("## Last 10 entries")
print(f"  {'Timestamp':<22} {'Verdict':<5} {'Cost':>6}  Task")
print(f"  {'-'*21}  {'-'*4}  {'-'*6}  ----")
for r in records[-10:]:
    cost_str = f"${r['cost']:,.0f}" if "cost" in r else "     —"
    note_str = f" ({r['note']})" if r.get("note") else ""
    print(f"  {r['ts']:<22} {r['verdict']:<5} {cost_str:>6}  {r['task']}{note_str}")
PYEOF
}

# ── dispatch ──────────────────────────────────────────────────────────────────
case "$SUBCMD" in
  log)    cmd_log    "$@" ;;
  report) cmd_report "$@" ;;
  -h|--help) usage 0 ;;
  *) printf 'task-verdict.sh: unknown subcommand: %s\n' "$SUBCMD" >&2; usage 2 ;;
esac
