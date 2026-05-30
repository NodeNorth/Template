#!/usr/bin/env bash
# session-review.sh — Token usage + delegation routing reviewer for Claude Code sessions.
#
# Parses session JSONL transcripts in ~/.claude/projects/ and reports:
#   - Total input/output/cache tokens per session
#   - Per-model output token breakdown with percentages (opus/sonnet/haiku/other)
#   - Opus output share % (key efficiency metric)
#   - Delegation count: Task/Agent tool_use events (which subagents) + Codex delegations
#   - Assistant turn count and rough tokens-per-turn
#   - Routing flags based on deterministic heuristics (thresholds documented below)
#   - One-line verdict: Efficient / Review / Inefficient
#
# Routing flag thresholds (tune here):
#   OPUS_SHARE_HIGH    = 60%    — opus output > this % of total output tokens
#   OUTPUT_TOKENS_HIGH = 50000  — minimum output tokens for opus-share flag to fire
#   LONG_SESSION_TURNS = 15     — assistant turns that makes no-delegation noteworthy
#   COST_TOKEN_HIGH    = 100000 — total output tokens above which Codex suggestion fires
#     (zero flags = Efficient; one flag = Review; two or more = Inefficient)
#
# Pure read-only, EXCEPT optional --log append to ~/.claude/metadata/session-reviews.md.
# No network hard-dependency. Uses python3 stdlib only.
#
# Usage:
#   session-review.sh                          # analyze most-recent session
#   session-review.sh --session <uuid|path>    # specific session by UUID or full path
#   session-review.sh --date YYYY-MM-DD        # all sessions from that date
#   session-review.sh --json                   # machine-readable JSON to stdout
#   session-review.sh --log                    # also append one-line summary to session-reviews.md
#   session-review.sh -h | --help
#
# Exit codes:
#   0  ok — verdict Efficient or Review
#   1  verdict: Inefficient
#   2  bad usage / no sessions found
#
# Owner: user. Registered in ~/.claude/scripts/README.md.

set -euo pipefail

# Pin the workspace venv (PyYAML) first on PATH so the Queue Throughput section
# can read queue.yaml. Mirrors recipe-runner.sh / queue.sh. The yaml import is
# optional here (guarded in-script), so no hard fail if the venv is absent.
export PATH="$HOME/.claude/.venv/bin:/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
LOG_FILE="${SESSION_REVIEW_LOG:-$HOME/.claude/metadata/session-reviews.md}"

SESSION_ARG=""
DATE_ARG=""
JSON_MODE=0
LOG_MODE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --session) SESSION_ARG="${2:-}"; shift 2 ;;
    --date)    DATE_ARG="${2:-}"; shift 2 ;;
    --json)    JSON_MODE=1; shift ;;
    --log)     LOG_MODE=1; shift ;;
    -h|--help) sed -n '2,36p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "session-review.sh: unknown arg: $1" >&2; exit 2 ;;
  esac
done

[ -d "$PROJECTS_DIR" ] || { echo "session-review.sh: cannot read $PROJECTS_DIR" >&2; exit 2; }

# ── Find target JSONL file(s) ──────────────────────────────────────────────────

find_all_sessions() {
  # Top-level session JSONLs only; skip subagent sub-dirs
  find "$PROJECTS_DIR" -maxdepth 2 -name "*.jsonl" -type f \
    | grep -v '/subagents/' \
    | sort
}

resolve_targets() {
  if [[ -n "$SESSION_ARG" ]]; then
    if [[ -f "$SESSION_ARG" ]]; then
      echo "$SESSION_ARG"
    else
      local found
      found=$(find_all_sessions | grep -F "$SESSION_ARG" || true)
      [[ -n "$found" ]] || { echo "session-review.sh: session not found: $SESSION_ARG" >&2; exit 2; }
      echo "$found"
    fi
  elif [[ -n "$DATE_ARG" ]]; then
    local matched=0
    while IFS= read -r f; do
      local fdate
      fdate=$(python3 - "$f" 2>/dev/null <<'PYEOF' || true
import os, sys, datetime
t = os.path.getmtime(sys.argv[1])
print(datetime.datetime.fromtimestamp(t).strftime('%Y-%m-%d'))
PYEOF
)
      if [[ "$fdate" == "$DATE_ARG" ]]; then
        echo "$f"
        matched=1
      fi
    done < <(find_all_sessions)
    [[ $matched -eq 1 ]] || { echo "session-review.sh: no sessions found for date $DATE_ARG" >&2; exit 2; }
  else
    # Most recently modified top-level JSONL
    local latest
    latest=$(find_all_sessions | xargs -r ls -t 2>/dev/null | head -1 || true)
    [[ -n "$latest" ]] || { echo "session-review.sh: no session files found in $PROJECTS_DIR" >&2; exit 2; }
    echo "$latest"
  fi
}

# ── Python analysis (writes report + optional JSON; exits with Inefficient code) ──

run_python() {
  local mode="$1"; shift   # "human" | "json"
  # Pass the log file path so Python can write it directly when --log is active
  local do_log="$1"; shift # "1" or "0"
  local log_path="$1"; shift
  local queue_file="${QUEUE_FILE:-$HOME/.claude/queue/queue.yaml}"

  python3 - "$mode" "$do_log" "$log_path" "$queue_file" "$@" <<'PYEOF'
import sys, json, os, datetime
from collections import defaultdict

OPUS_SHARE_HIGH    = 60
OUTPUT_TOKENS_HIGH = 50000
LONG_SESSION_TURNS = 15
COST_TOKEN_HIGH    = 100000

def classify_model(model_str):
    if not model_str:
        return "unknown"
    m = model_str.lower()
    if "opus"   in m: return "opus"
    if "sonnet" in m: return "sonnet"
    if "haiku"  in m: return "haiku"
    return "other"

def parse_jsonl_tokens(path):
    """Parse a JSONL transcript and return (totals_dict, model_output_dict).
    totals_dict keys: input, output, cache_read, cache_create.
    model_output_dict keys: opus, sonnet, haiku, other, unknown -> output token counts."""
    totals = defaultdict(int)
    model_out = defaultdict(int)
    try:
        with open(path, 'r', errors='replace') as fh:
            for raw in fh:
                raw = raw.strip()
                if not raw:
                    continue
                try:
                    obj = json.loads(raw)
                except json.JSONDecodeError:
                    continue
                if obj.get('type') != 'assistant':
                    continue
                msg   = obj.get('message', {}) or {}
                usage = msg.get('usage', {}) or {}
                model = msg.get('model', '') or ''
                out_tok = int(usage.get('output_tokens', 0) or 0)
                totals['input']        += int(usage.get('input_tokens', 0) or 0)
                totals['output']       += out_tok
                totals['cache_read']   += int(usage.get('cache_read_input_tokens', 0) or 0)
                totals['cache_create'] += int(usage.get('cache_creation_input_tokens', 0) or 0)
                if model:
                    model_out[classify_model(model)] += out_tok
    except OSError:
        pass
    return dict(totals), dict(model_out)

def load_subagent_data(session_jsonl_path):
    """Scan <uuid>/subagents/ alongside the main JSONL and aggregate token usage.

    Returns a list of dicts, one per subagent file found:
        {agent_id, agent_type, description, tool_use_id, totals, model_output}

    Returns [] if no subagents directory exists (session has no subagents).
    """
    session_dir = session_jsonl_path.replace('.jsonl', '')
    subagents_dir = os.path.join(session_dir, 'subagents')
    if not os.path.isdir(subagents_dir):
        return []

    results = []
    try:
        entries = sorted(os.listdir(subagents_dir))
    except OSError:
        return []

    for fname in entries:
        if not fname.endswith('.jsonl'):
            continue
        agent_id = fname[:-6]  # strip .jsonl
        jsonl_path = os.path.join(subagents_dir, fname)
        meta_path  = os.path.join(subagents_dir, agent_id + '.meta.json')

        meta = {}
        if os.path.exists(meta_path):
            try:
                with open(meta_path) as mf:
                    meta = json.load(mf)
            except (OSError, json.JSONDecodeError):
                pass

        sub_totals, sub_model_out = parse_jsonl_tokens(jsonl_path)
        results.append({
            'agent_id':    agent_id,
            'agent_type':  meta.get('agentType', 'unknown'),
            'description': (meta.get('description', '') or '')[:80],
            'tool_use_id': meta.get('toolUseId', ''),
            'totals':      sub_totals,
            'model_output': sub_model_out,
        })
    return results

mode       = sys.argv[1]
do_log     = sys.argv[2] == "1"
log_path   = sys.argv[3]
queue_file = sys.argv[4]
files      = sys.argv[5:]

# ── Queue throughput summary (read-only; never raises) ─────────────────────
def queue_summary(qfile):
    """Return (total, counts_dict, session_done) from queue.yaml.
    counts_dict maps status -> int for all known statuses.
    Returns (0, {}, 0) on any error or missing file."""
    STATUS_ORDER = [
        "pending", "ready", "active", "blocked",
        "waiting-tokens", "waiting-user", "done", "failed", "deferred",
    ]
    try:
        import yaml  # PyYAML — already required by queue.sh
        if not os.path.exists(qfile):
            return 0, {}, 0
        with open(qfile, 'r') as fh:
            data = yaml.safe_load(fh) or {}
        items = data.get("queue", []) or []
        if not items:
            return 0, {}, 0
        from collections import Counter
        counts = Counter(str(it.get("status", "unknown")) for it in items)
        # "done this session" hint: items whose updated_at is today (UTC)
        today = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")
        session_done = sum(
            1 for it in items
            if it.get("status") == "done"
            and str(it.get("updated_at", "")).startswith(today)
        )
        ordered = {s: counts.get(s, 0) for s in STATUS_ORDER}
        # include any unexpected statuses
        for s, c in counts.items():
            if s not in ordered:
                ordered[s] = c
        return len(items), ordered, session_done
    except Exception:
        return 0, {}, 0

q_total, q_counts, q_session_done = queue_summary(queue_file)
all_reports = []

for path in files:
    uuid  = os.path.basename(path).replace('.jsonl', '')
    mtime = datetime.datetime.fromtimestamp(os.path.getmtime(path)).strftime('%Y-%m-%d %H:%M')

    # ── Orchestrator transcript ────────────────────────────────────────────────
    totals = {"input": 0, "output": 0, "cache_read": 0, "cache_create": 0}
    model_output      = defaultdict(int)
    assistant_turns   = 0
    delegations       = []
    codex_delegations = 0
    parse_errors      = 0

    with open(path, 'r', errors='replace') as fh:
        for raw in fh:
            raw = raw.strip()
            if not raw:
                continue
            try:
                obj = json.loads(raw)
            except json.JSONDecodeError:
                parse_errors += 1
                continue

            if obj.get('type') != 'assistant':
                continue

            msg   = obj.get('message', {}) or {}
            usage = msg.get('usage', {}) or {}
            model = msg.get('model', '') or ''

            out_tok = int(usage.get('output_tokens', 0) or 0)
            totals['input']        += int(usage.get('input_tokens', 0) or 0)
            totals['output']       += out_tok
            totals['cache_read']   += int(usage.get('cache_read_input_tokens', 0) or 0)
            totals['cache_create'] += int(usage.get('cache_creation_input_tokens', 0) or 0)

            if out_tok > 0 or model:
                assistant_turns += 1
                if model:
                    model_output[classify_model(model)] += out_tok

            content = msg.get('content', [])
            if not isinstance(content, list):
                content = []
            for item in content:
                if not isinstance(item, dict):
                    continue
                if item.get('type') != 'tool_use':
                    continue
                name = item.get('name', '')
                inp  = item.get('input', {}) or {}
                if name in ('Task', 'Agent'):
                    delegations.append({
                        'tool': name,
                        'subagent_type': inp.get('subagent_type', '') or '',
                        'description': (inp.get('description', '') or '')[:80],
                    })
                elif name == 'Bash':
                    cmd = inp.get('command', '') or ''
                    if 'codex-delegate.sh' in cmd:
                        codex_delegations += 1
                        delegations.append({
                            'tool': 'Codex',
                            'subagent_type': 'codex',
                            'description': cmd[:80],
                        })

    # ── Subagent transcripts (side-channel JSONL files) ────────────────────────
    # Claude Code writes each Task/Agent subagent into <uuid>/subagents/agent-*.jsonl
    # alongside an agent-*.meta.json with agentType, description, toolUseId.
    # We aggregate all subagent token usage here and compute a combined opus share.
    # If no subagents dir exists the list is empty and combined == orchestrator only.
    subagent_records = load_subagent_data(path)

    subagents_totals     = defaultdict(int)
    subagents_model_out  = defaultdict(int)
    for sa in subagent_records:
        for k, v in sa['totals'].items():
            subagents_totals[k] += v
        for k, v in sa['model_output'].items():
            subagents_model_out[k] += v

    # Combined = orchestrator + subagents
    combined_output = totals['output'] + subagents_totals.get('output', 0)
    combined_model_out = defaultdict(int, model_output)
    for k, v in subagents_model_out.items():
        combined_model_out[k] += v

    # ── Metrics ────────────────────────────────────────────────────────────────
    total_out  = totals['output']
    opus_out   = model_output.get('opus', 0)
    # opus_share: orchestrator-only (kept for backward compat / log rows)
    opus_share = round(100 * opus_out / total_out, 1) if total_out > 0 else 0.0
    # opus_share_combined: the true routing efficiency signal
    combined_opus_out = combined_model_out.get('opus', 0)
    opus_share_combined = (
        round(100 * combined_opus_out / combined_output, 1)
        if combined_output > 0 else 0.0
    )

    deleg_count = len(delegations)
    tpt = round(total_out / assistant_turns) if assistant_turns > 0 else 0

    # ── Routing flags — use combined opus share so subagent delegation counts ──
    flags = []
    if opus_share_combined > OPUS_SHARE_HIGH and combined_output > OUTPUT_TOKENS_HIGH:
        flags.append(
            f"HIGH opus inline ({opus_share_combined}% combined output, "
            f"{combined_output:,} tokens) — offload bulk work to executor/sonnet"
        )
    if assistant_turns > LONG_SESSION_TURNS and deleg_count == 0:
        flags.append(
            f"No delegation on a long session ({assistant_turns} turns) — "
            "consider Task/Agent routing for parallelisable work"
        )
    if combined_output > COST_TOKEN_HIGH and codex_delegations == 0:
        flags.append(
            f"Large session ({combined_output:,} combined output tokens) with 0 Codex runs — "
            "consider Codex for repo-shaped work"
        )

    nflags  = len(flags)
    verdict = "Efficient" if nflags == 0 else ("Review" if nflags == 1 else "Inefficient")

    sub_counts = defaultdict(int)
    for d in delegations:
        sub_counts[d['subagent_type'] or d['tool']] += 1

    all_reports.append({
        'uuid': uuid, 'mtime': mtime, 'path': path,
        # orchestrator-only numbers (backward compat)
        'totals': totals,
        'model_output': dict(model_output),
        'assistant_turns': assistant_turns,
        'tokens_per_turn': int(tpt),
        'opus_share': opus_share,
        # subagent aggregates
        'subagents': subagent_records,
        'subagents_totals': dict(subagents_totals),
        'subagents_model_output': dict(subagents_model_out),
        # combined metrics (the real routing signal)
        'combined_output': combined_output,
        'combined_model_output': dict(combined_model_out),
        'opus_share_combined': opus_share_combined,
        # delegation metadata
        'delegation_count': deleg_count,
        'codex_delegations': codex_delegations,
        'subagent_counts': dict(sub_counts),
        'delegations': delegations,
        'flags': flags,
        'verdict': verdict,
        'parse_errors': parse_errors,
    })

if mode == 'json':
    print(json.dumps(all_reports, indent=2))
else:
    for r in all_reports:
        t   = r['totals']
        mo  = r['model_output']
        tot = t['output']
        # pct relative to orchestrator-only output for the orchestrator block
        pct_orch = lambda v: (f"{round(100*v/tot,1)}%" if tot > 0 else "n/a")
        # pct relative to combined output for the combined block
        ctot = r['combined_output']
        pct_comb = lambda v: (f"{round(100*v/ctot,1)}%" if ctot > 0 else "n/a")

        print(f"## Session Review — {r['verdict']}")
        print(f"  UUID   : {r['uuid']}")
        print(f"  Date   : {r['mtime']}")
        print()
        print("### Token Totals")
        print(f"  Input        : {t['input']:>10,}  (orchestrator)")
        print(f"  Output       : {tot:>10,}  (orchestrator)")
        sa_t = r['subagents_totals']
        if sa_t:
            print(f"  Output (subs): {sa_t.get('output',0):>10,}  ({len(r['subagents'])} subagent(s))")
            print(f"  Output (total): {ctot:>9,}  (orchestrator + subagents)")
        print(f"  Cache read   : {t['cache_read']:>10,}")
        print(f"  Cache create : {t['cache_create']:>10,}")
        print(f"  Cost         : see `token-check.sh --scope today`")
        print()
        print("### Per-Model Output Breakdown")
        print("  -- Orchestrator --")
        for m in ['opus', 'sonnet', 'haiku', 'other', 'unknown']:
            v = mo.get(m, 0)
            if v > 0:
                print(f"  {m:<10}: {v:>9,} tokens  ({pct_orch(v)})")
        print(f"  Opus share (orchestrator): {r['opus_share']}%")
        if r['subagents']:
            sa_mo = r['subagents_model_output']
            c_mo  = r['combined_model_output']
            print("  -- Subagents --")
            for m in ['opus', 'sonnet', 'haiku', 'other', 'unknown']:
                v = sa_mo.get(m, 0)
                if v > 0:
                    sa_total_out = sa_t.get('output', 0)
                    pct_sa = f"{round(100*v/sa_total_out,1)}%" if sa_total_out > 0 else "n/a"
                    print(f"  {m:<10}: {v:>9,} tokens  ({pct_sa} of subagent output)")
            print("  -- Combined (orchestrator + subagents) --")
            for m in ['opus', 'sonnet', 'haiku', 'other', 'unknown']:
                v = c_mo.get(m, 0)
                if v > 0:
                    print(f"  {m:<10}: {v:>9,} tokens  ({pct_comb(v)})")
            print(f"  Opus share (combined):     {r['opus_share_combined']}%"
                  f"  [threshold: >{OPUS_SHARE_HIGH}% AND >{OUTPUT_TOKENS_HIGH:,} total]")
        else:
            print(f"  Opus share:              {r['opus_share']}%"
                  f"  [threshold: >{OPUS_SHARE_HIGH}% AND >{OUTPUT_TOKENS_HIGH:,} total]")
            print(f"  (No subagent transcripts found alongside this session.)")
        print()
        print("### Session Dynamics")
        print(f"  Assistant turns   : {r['assistant_turns']}")
        print(f"  Tokens / turn     : {r['tokens_per_turn']:,} (orchestrator output)")
        print(f"  Delegation events : {r['delegation_count']}  (Task/Agent + Codex)")
        print(f"  Codex delegations : {r['codex_delegations']}")
        if r['subagent_counts']:
            print("  Subagents called  :")
            for k, v in sorted(r['subagent_counts'].items(), key=lambda x: -x[1]):
                print(f"    {k}: {v}")
        if r['delegations']:
            print("  Delegation log    :")
            shown = r['delegations'][:10]
            for d in shown:
                tag = d.get('subagent_type') or d['tool']
                print(f"    [{d['tool']}] {tag} — {d['description']}")
            extra = len(r['delegations']) - 10
            if extra > 0:
                print(f"    ... and {extra} more")
        print()
        print("### Routing Flags")
        if r['flags']:
            for fl in r['flags']:
                print(f"  !! {fl}")
        else:
            print("  None.")
        if r['parse_errors']:
            print(f"\n  Note: {r['parse_errors']} malformed JSONL line(s) skipped.")
        print()
        print("### Queue Throughput")
        if q_total == 0:
            print("  No queue / 0 WPs (queue.yaml absent or empty)")
        else:
            print(f"  Total WPs : {q_total}")
            for s, c in q_counts.items():
                if c > 0:
                    print(f"  {s:<18}: {c}")
            if q_session_done > 0:
                print(f"  Done today (UTC)   : {q_session_done}")
        print()
        print(f"### Verdict: {r['verdict']}")
        print()

# Optional log append (done inside Python to avoid bash null-byte issues)
if do_log:
    header_needed = not os.path.exists(log_path)
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    with open(log_path, 'a') as lf:
        if header_needed:
            lf.write('# Session Reviews Log\n\n| Date | UUID | Summary |\n|---|---|---|\n')
        for r in all_reports:
            queue_cell = (
                f"queue={q_total}WPs"
                + (f" done_today={q_session_done}" if q_session_done > 0 else "")
                if q_total > 0 else "queue=0WPs"
            )
            opus_cell = (
                f"opus={r['opus_share']}%(orch) opus_combined={r['opus_share_combined']}%"
                if r['subagents'] else
                f"opus={r['opus_share']}%"
            )
            row = (
                f"| {r['mtime']} | {r['uuid'][:8]}... "
                f"| turns={r['assistant_turns']} out={r['totals']['output']:,} "
                f"{opus_cell} deleg={r['delegation_count']} "
                f"codex={r['codex_delegations']} flags={len(r['flags'])} "
                f"{queue_cell} "
                f"| {r['verdict']} |\n"
            )
            lf.write(row)
    print(f"session-review.sh: log appended to {log_path}")

if any(r['verdict'] == 'Inefficient' for r in all_reports):
    sys.exit(1)
PYEOF
}

# ── Main ───────────────────────────────────────────────────────────────────────

mapfile -t TARGETS < <(resolve_targets)
[[ ${#TARGETS[@]} -gt 0 ]] || { echo "session-review.sh: no targets resolved" >&2; exit 2; }

if [[ $JSON_MODE -eq 1 ]]; then
  run_python "json" "0" "$LOG_FILE" "${TARGETS[@]}"
  exit $?
fi

run_python "human" "$LOG_MODE" "$LOG_FILE" "${TARGETS[@]}"
