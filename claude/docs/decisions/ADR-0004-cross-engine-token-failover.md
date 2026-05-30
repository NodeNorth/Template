# ADR-0004: Cross-Engine Token Failover

## Status

**Accepted** — 2026-05-25. Implemented in the same session (scripts + orchestrator doctrine + runbook).

## Context

The workspace runs three execution engines — **Claude** (orchestrator + judgment, Max 20x subscription), **Codex** (high-context repo work, separate API spend), and **Gemini** (optional support, separate API spend). It already had strong *cost awareness* (`token-check.sh`), *ceiling detection* (`queue-gate.sh`: Codex > $150/day, Gemini > $80/day, Claude Green/Yellow/Red), and *token-gated admission* (`queue.sh` parks work as `waiting-tokens`).

What it lacked was **failover**: when an engine ran out of tokens the queue simply *waited*, and the delegate wrappers (`codex-delegate.sh`, `gemini-delegate.sh`) propagated the CLI exit code blindly — so the orchestrator could not distinguish "out of tokens" from a genuine task failure and had no rule to finish the work on another engine.

User request: *"if one service is out of tokens, finish the task with another — e.g. Codex out → use Claude, and vice versa."*

## Decision

Add a **cross-engine failover layer** across four parts:

1. **Detection (hard signal).** `codex-delegate.sh` and `gemini-delegate.sh` scan the run transcript on non-zero exit for rate-limit / quota / `429` / `RESOURCE_EXHAUSTED` signatures and return **exit code 5 = "engine exhausted"** — distinct from a real task failure (which keeps the CLI's own exit code). Signature regex is a clearly-marked, easily-editable heuristic (CLI-version dependent).

2. **Policy (orchestrator.md).** New "Cross-Engine Token Failover" section: the two trigger signals (soft ceiling + hard exit 5), a **failover mapping** (Codex→Claude/Gemini, Gemini→Codex/Claude, Claude Red→sonnet+Codex), and **hybrid-by-risk mode** — auto-switch + notify for low/medium risk, ask-first for high/critical (because failover shifts cost onto a separate-API-spend engine).

3. **Queue support.** `queue.sh add` accepts optional `--fallback-tier` / `--fallback-engine`; `queue.sh next` returns `NEXT (failover): … primary=X unavailable → run on tier=Y` when the primary tier is inadmissible but the fallback is, and only emits `waiting-tokens` when neither is admissible. `queue-gate.sh --json` emits an advisory `fallback_mapping`.

4. **Claude asymmetry.** Because the orchestrator *is* Claude, full Claude exhaustion cannot fail over reactively. Handled as two states: **Claude Red** (degraded but alive — opus deferred, sonnet/haiku carry on) vs. **Claude hard-exhausted** (all tiers down → a **pre-exhaustion handoff**: enqueue remaining work as `engine=codex` WPs, write a Codex handoff brief, dispatch via `codex-delegate.sh`, notify, stop). Detection is proactive (gate Red + `token-check.sh` projection), since Claude cannot self-emit exit 5.

Decision defaults chosen with the user: Trigger = **Both** (soft + hard), Mode = **Hybrid by risk**, Depth = **Policy + automation**.

## Consequences

- **Work no longer stalls** when one engine is exhausted — it finishes on the best available alternative.
- **Cost moves between engines.** Failover can shift spend onto Codex/Gemini (separate API spend, not the Claude plan); the ask-first gate on high/critical-risk work bounds this.
- **Heuristic detection.** Exit-5 signature matching is best-effort and CLI-version-dependent; it can miss a novel error string or (rarely) over-match. It only fires on non-zero exit, keeping false positives low, and the regex is one edit away from tuning.
- **Quality may change on failover.** Codex→Claude swaps lose Codex's working-tree/local-exec; Claude→Codex swaps lose opus judgment. The mapping documents the tradeoff per task shape.
- **The Claude handoff is the weakest link** — it depends on catching Red *before* the wall. If missed, the orchestrator dies mid-task; the persisted queue still preserves the WP backlog for the next window.

## Alternatives Considered

- **Soft ceilings only** (no exit-5 detection) — rejected: would miss the real mid-task "out of tokens" moment, which is exactly the user's case.
- **Always auto-switch** — rejected: silently shifting cost onto separate-API-spend engines on a critical task is unsafe; hybrid-by-risk keeps control where it matters.
- **Policy/docs only** (no script changes) — rejected: without exit 5 and queue fallback fields the failover would be non-deterministic and unverifiable.

## Verification (performed 2026-05-25)

- `bash -n` clean on all four scripts; shellcheck clean except a pre-existing SC2034 untouched by this change.
- Queue failover: with a fake gate, `next` returned `NEXT` (Codex admissible), `NEXT (failover)` → opus (Codex out, opus admissible), and `waiting-tokens` (neither) — all as designed; `fallback_tier`/`fallback_engine` persisted in `queue.yaml`.
- Regex: 13/13 cases — exhaustion strings matched, normal failures and `4290` did not.
- `--help` shows exit-5 docs for both delegates; `--dry-run` happy path intact.
- `queue-gate.sh --json` emits valid JSON including `fallback_mapping`.

## Review Date

2026-08-25, or sooner if a delegate's exhaustion wording changes (re-tune `EXHAUSTION_RE`).

## Provenance

Orchestrator, 2026-05-25. Implements user request for cross-engine token failover. Related: `~/.claude/agents/orchestrator.md` (Cross-Engine Token Failover), `~/.claude/docs/task-queue-workflow.md`, scripts `codex-delegate.sh` / `gemini-delegate.sh` / `queue.sh` / `queue-gate.sh`.
