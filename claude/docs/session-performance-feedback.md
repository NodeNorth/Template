# Session Performance Feedback Loop

**Runbook:** Deterministic session review + routing improvement cycle.

---

## Purpose

Measure whether work actually went to the cheapest capable tier. The session-review script parses session transcripts and reports per-model token share, **opus output share** (the key efficiency metric), delegation count, Codex usage, and deterministic routing flags, with a verdict. This data feeds back into the orchestrator's routing decisions to improve efficiency over time.

---

## When to Run

- **At session end** — run it manually, alongside the `/session-feedback` reminder. (The Stop hook reminds you about `/session-feedback`; it does **not** run this script — auto-wiring is a pending, optional enhancement.)
- **On the daily workspace check** — run it alongside `workspace-check.sh`. (They are separate scripts; `workspace-check.sh` does **not** invoke this one.)
- **Sooner** — if a session felt opus-heavy, felt unstructured, or had uncertain delegation choices.

---

## How to Run

```bash
# Default: analyze the most-recent session
~/.claude/scripts/session-review.sh

# Analyze a specific session by UUID or full path
~/.claude/scripts/session-review.sh --session <uuid|path>

# All sessions from a given date
~/.claude/scripts/session-review.sh --date YYYY-MM-DD

# Machine-readable JSON output
~/.claude/scripts/session-review.sh --json

# Same as default, but also append one-line summary to session-reviews.md
~/.claude/scripts/session-review.sh --log

# Full flag details
~/.claude/scripts/session-review.sh --help
```

For complete flag documentation, run `--help` — do **not** re-read the script source.

---

## How to Read the Report

The report displays:

| Field | What It Means | Target |
|---|---|---|
| **Opus Output Share %** | Percentage of output tokens on opus (vs. sonnet, haiku, Codex) | **Low** — bulk work should not be on opus |
| **Delegation Count** | Number of Task/Agent tool_use events + Codex delegations | **Increase** — long sessions with zero delegations are a red flag |
| **Routing Flags** | Heuristic warnings: high opus share, long sessions with no delegation, high total output tokens (Codex opportunity) | **Zero flags** = Efficient |
| **Verdict** | `Efficient` / `Review` / `Inefficient` | **Efficient** — zero flags; `Review` = one flag; `Inefficient` = 2+ flags |

Exit codes:

- **0** — Efficient or Review (actionable).
- **1** — Inefficient (needs immediate routing adjustment).
- **2** — Bad usage or no sessions found.

---

## The Feedback Loop

Repeat this cycle after each session or daily:

1. **Run** — `session-review.sh --log` (appends summary to session-reviews.md).
2. **Read the verdict and flags** — identify which metric triggered Review/Inefficient.
3. **If Review or Inefficient:**
   - Identify the routing lesson (e.g., "those bulk reads should have gone to executor@sonnet"; "that repo sweep should have been Codex").
   - Record the lesson in a note or in the session-reviews.md comment.
4. **Adjust next session's routing** — concrete examples:
   - Bulk file reads / summaries → delegate to `executor@sonnet` or `codex-delegate.sh` (not opus).
   - Repo-wide refactors or multi-file edits → `Codex` (gpt-5.5).
   - Classification / quick validation → `executor@haiku`.
   - Complex planning or security → stay on opus.
5. **Re-measure** — run the script again next session to confirm the adjustment improved the metric.

### Gotcha: Model Inheritance

Subagents inherit the parent session's model (opus) **unless explicitly pinned**. Always pin bulk work:

```bash
# Good: explicit sonnet for high-volume work
executor@sonnet "read 50 files and summarize..."

# Bad: no pin means opus (expensive)
executor "read 50 files and summarize..."
```

### Known limitation — orchestrator-transcript-only measurement

`session-review.sh` parses **only the orchestrator's own JSONL transcript**. Subagent (Task/Agent) output tokens live in separate transcripts and are **not counted**.

As a result, the **"opus output %"** metric can read ~100% even on sessions where bulk work was correctly delegated to sonnet or haiku subagents. The **"HIGH opus inline"** routing flag can therefore be a **false positive** on delegation-heavy sessions.

True per-task cost requires call-chain aggregation across the orchestrator transcript plus all subagent transcripts. This is a known gap, tracked as a queued work-package per **ADR-0023**.

---

## Ownership

| Task | Owner |
|---|---|
| Run the deterministic check | `session-review.sh` (script) |
| Interpret flags + adjust routing | `orchestrator` (agent) |
| Record results in session-reviews.md | `documentation-writer` (Librarian Duties) |
| Maintain session-reviews.md formatting | `documentation-writer` (Librarian Duties) |

The running log is stored at `~/.claude/metadata/session-reviews.md`.

---

## Integration Points

- **Orchestrator's "Delegation Tiers & Bulk-Work Offload" / "Session Performance Feedback Loop"** — reference this runbook; the review is **run manually** at session end (not auto-invoked).
- **Orchestrator's Stop hook** — reminds `/session-feedback` **only**. It does **not** run `session-review.sh` or check the verdict. Auto-running the review from the hook is a pending, optional enhancement (gated on a `settings.json` change).
- **workspace-check.sh** — a separate daily workspace check; it does **not** currently invoke `session-review.sh`. Run both at session/day start.
- **token-check.sh** — supplies cost context (Claude + Codex + Gemini supply/budget); used alongside session-review for cost trends.

See:

- `~/.claude/agents/orchestrator.md` — "Delegation Tiers & Bulk-Work Offload" and "Session Performance Feedback Loop" sections.
- `~/.claude/scripts/token-check.sh` — daily cost visibility.
