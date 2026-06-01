# Task Queue & Token-Gated Admission — Operator Runbook

## Purpose

The task queue enables **deterministic, token-aware work-package (WP) decomposition and scheduling**. Instead of forcing expensive work (opus, Codex) through constrained token windows, WPs wait in queue with their required model tier until the gate permits admission. This makes multi-step coordination predictable and preserves tokens for tasks that truly need them.

The queue is consumed by the orchestrator at session start (interactive drain) and throughout task execution. Unattended, autonomous draining (Phase 3 `queue-runner.sh`) is planned but not yet enabled.

---

## The Three Tools

| Tool | Role | Example |
|---|---|---|
| **`queue-gate.sh`** | Read-only token gate. Queries Claude + Codex + Gemini spend via `ccusage`, derives overall state (Green/Yellow/Red), and outputs the currently admissible model tier set. | `queue-gate.sh` or `queue-gate.sh --json` |
| **`queue.sh`** | Work-package manager. Adds, lists, filters, advances, and completes WPs in `~/.claude/queue/queue.yaml`. Queries the gate for admission logic. `next` = one WP; **`ready` = the whole next dispatchable wave** (gate-capped, `paths`-deconflicted) for parallel fan-out. | `queue.sh ready` / `queue.sh add --title "Write docs" --tier sonnet --paths docs/x.md` |
| **`token-check.sh`** | (Supplied by orchestrator) Broader token status across all engines, scopes, and burn-rate projections. Used by the gate and reported in session summaries. | `token-check.sh` or `token-check.sh --scope today` |

All three are **read-only on the queue store itself** (only `queue.sh add/update/done` mutate it). All degrade gracefully on network failure or missing data.

---

## Daily Use: Interactive Drain (session start)

After running `workspace-check.sh --scope daily`, drain the queue with the user present:

```bash
# 1. Check the current token state and admissible tiers
queue-gate.sh

# 2. Survey the backlog
queue.sh stats

# 3. List work waiting for tokens or user approval
queue.sh list --status waiting-tokens
queue.sh list --status waiting-user

# 4. Get the whole next WAVE — every WP that can run concurrently right now
queue.sh ready
# Output:
#   WAVE (3 WPs, gate=GREEN, cap=5) — dispatch together in ONE message:
#     -> WP-20260525-001  [P1]  code-editor@sonnet  engine=claude  group=g1  title='Edit module A'
#     -> WP-20260525-002  [P1]  documentation-writer@haiku  engine=claude  title='Draft README'
#     -> WP-20260525-003  [P2]  toolsmith@sonnet  engine=claude  title='Add validator script'
#   Deferred to a later wave (1):
#     hold: WP-20260525-004 [P2] reason=path-conflict
# OR: "waiting — N ready WP(s), none dispatchable under gate=RED"
# OR: "none — no work package is currently ready"

# 5. Wave-drain: launch the whole wave in ONE message (multiple tool calls), each
#    subagent model-pinned to its tier; run_in_background long WPs (Codex/builds).
#    Before editing, session-preflight.sh the wave's paths. Verify each result,
#    then `queue.sh done <id>` — completing a wave unlocks the next. Re-run
#    `queue.sh ready` for the next wave and repeat until it returns "none".
```

`ready` returns every WP that is dep-satisfied (`depends_on` all `done`), tier-admissible under the current gate, within the gate cap (Green ≤5 / Yellow ≤3 / Red =1 + light tiers), and free of `paths` collisions with the rest of the wave. Same-file or over-cap WPs are listed as **deferred** with a reason and surface in the next wave. Use single-WP `queue.sh next` only when you deliberately want one at a time.

---

## Adding Work: queue.sh add

Decompose L2+ tasks into WPs before queueing. Use this format:

```bash
queue.sh add \
  --title "Task title" \
  --owner orchestrator \
  --tier sonnet \
  --engine claude \
  --priority P1 \
  --risk med \
  --depends WP-20260525-001,WP-20260525-002 \
  --group parallel_batch_1 \
  --paths src/module_a.py,tests/test_a.py \
  --goal-loop \
  --desc "Optional longer description"
```

**Valid values:**
- `--tier`: `script` `haiku` `sonnet` `opus` `codex-gpt-5.5`
- `--engine`: `claude` `codex` `gemini` `script`
- `--priority`: `P1` (now) `P2` (soon) `P3` (later)
- `--risk`: `low` `med` `high` `critical`
- `--paths`: comma-separated files the WP will touch — lets `queue.sh ready` keep two same-file WPs out of one parallel wave. Declare it on every editing WP.
- `--goal-loop`: flag only; if present, this WP must complete iteratively with verification gates

**Statuses (automatic state machine):**
- `pending` → `ready` (when deps are done) → `active` (being worked) → `done` (verification passed)
- Also: `blocked`, `waiting-tokens`, `waiting-user`, `failed`, `deferred`

The queue assigns each WP a unique ID: `WP-YYYYMMDD-NNN` (e.g., `WP-20260525-001`).

---

## Goal Loop: When to Use

Set `--goal-loop` when a WP has a **clear optimization target** and benefits from iterative refinement:

- Output quality is uncertain (docs, architecture, design decisions).
- The first draft will need evaluation and refinement.
- Work involves verification gates (e.g., tests passing, security review, manual approval).
- Anything L2+ with a concrete stop condition.

**Procedure:**
1. Invoke the `goal-loop` skill at `~/.claude/skills/goal-loop.md` or the `/goal <target>` command.
2. Write the Goal Function first (primary objective, priorities, tradeoffs, stop condition) — **before doing any work**.
3. Run the loop: Define → Plan → Execute → Evaluate → Improve → Verify → Stop.
4. At each iteration, apply `verification-before-completion`: run the proving command fresh, read the output in full, confirm against the stop condition.
5. Mark the WP `done` only when verification evidence shows the stop condition is met.

Example workflow:

```markdown
## Goal Function

Primary objective: Ensure the runbook is accurate, concise, and complete.

Optimization priorities:
1. Correctness (all commands verified against the real scripts)
2. Clarity (concise, operator-friendly language)
3. Coverage (all required sections present)

Stop condition: All subcommands tested against the actual scripts, no invented flags, no discrepancies reported.
```

---

## Safety & Token-Gating Rules

1. **Never force an opus-tier WP through a Red window** — defer it to the next token window.
2. **Critical-risk WPs must wait for `waiting-user` approval** before advancing past `ready`.
3. **Never hand-edit the queue file** while `queue.sh` runs. Use the commands only.
4. **Never delete WP items** — status changes only. This preserves the audit trail.
5. **Unattended draining (Phase 3 `queue-runner.sh`) is not yet enabled** — all draining is interactive with the user present.

---

## Token Gate States

| State | Claude Spend | Burn Rate | Routing | Admissible Tiers |
|---|---|---|---|---|
| **Green** | < $40 | < 400K tok/min | Normal | script, haiku, sonnet, opus, codex, gemini |
| **Yellow** | $40–90 | 400K–800K tok/min | Advisory; watch burn | script, haiku, sonnet, opus, codex, gemini |
| **Red** | > $90 or projection > $250 | > 800K tok/min | Defer opus | script, haiku, sonnet, codex, gemini |

Codex and Gemini each have separate spend ceilings (runaway guards: > $150 Codex/day or > $80 Gemini/day). These are **separate API spend** (not covered by the Claude Max 20x subscription) — actively prefer Codex for repo work and keep Gemini opt-in.

---

## Cross-Engine Failover

When an engine is out of tokens, the queue can **fail the work over to another engine** instead of parking it forever. Two triggers:

- **Soft (preventive):** the gate flags an engine *constrained* — Claude **Red**, Codex daily > $150, Gemini daily > $80.
- **Hard (reactive):** a delegate wrapper returns **exit 5** — `codex-delegate.sh` / `gemini-delegate.sh` detected a rate-limit / quota / `RESOURCE_EXHAUSTED` signature. Exit 5 = "engine exhausted," distinct from a normal task failure.

**Declaring a fallback on a WP:**

```bash
queue.sh add --title "Refactor module" \
  --tier codex-gpt-5.5 --engine codex \
  --fallback-tier opus --fallback-engine claude \
  --priority P1 --risk med
```

When the primary `model_tier` is not admissible but `fallback_tier` is, `queue.sh next` returns:

```
NEXT (failover): WP-20260525-003  [P1]  primary=codex-gpt-5.5 unavailable → run on tier=opus engine=claude  ...
```

Only if **neither** primary nor fallback is admissible does it return `waiting-tokens`. `queue-gate.sh --json` also emits an advisory `fallback_mapping`.

**Failover mode (hybrid by risk):** auto-switch + notify for low/medium-risk WPs; **ask first** for high/critical-risk WPs (failover shifts cost onto separate-API-spend engines).

**Default mapping:** Codex out → Claude (sonnet mechanical / opus judgment) or Gemini for huge reads · Gemini out → Codex or Claude (or drop the second opinion) · Claude Red → keep sonnet/haiku, push heavy work to Codex.

### Claude Exhaustion Handoff (runbook)

Claude is special: the orchestrator runs *on* Claude, so you cannot fail over reactively once it's exhausted. Two states:

- **Claude Red (degraded, alive):** opus deferred; sonnet/haiku still run. Keep light coordination on sonnet, push heavy work to Codex. Red ≠ out.
- **Claude hard-exhausted (all tiers down):** do a **pre-exhaustion handoff** *before* the wall — when the gate reports Red **and** `token-check.sh` projection shows the window about to close:
  1. Enqueue remaining work as WPs with `--engine codex` (or `gemini`) and an admissible tier (the queue persists across sessions — it *is* the continuation state).
  2. Write a Codex handoff brief (goal, scope, decisions so far, verification commands).
  3. Dispatch via `codex-delegate.sh`; route reasoning to Gemini where useful.
  4. Notify the user with the window-reset time, then **stop** — don't limp on a dying engine.

Codex/Gemini self-report exhaustion via exit 5; Claude's signal is gate Red + projection + observed rate-limiting, so its handoff is **proactive**.

---

## Dependency & Parallel Dispatch

The queue understands dependencies: if a WP lists `--depends WP-A,WP-B`, it will not become `ready` until both WP-A and WP-B are marked `done`. This ensures correct ordering without manual coordination.

**Parallel execution:** WPs with no dependencies on each other, or sharing a `--group`, may run concurrently once admitted. The orchestrator fans out independent work in a single dispatch, with each WP pinned to its declared `model_tier` (respecting the Model-Pin Rule: cheap tiers must be explicit so they don't silently inherit opus).

---

## Phase 3 — Autonomous Recipe Runner (INSTALLED — dry-run)

The autonomous layer is `scripts/recipe-runner.sh`: a **scheduled vetted-recipe runner, decoupled from `queue.yaml`** — it runs only allowlisted recipes from `queue/recipes.yaml`, never your interactive work packages. Installed as launchd agent `is.your-org.recipe-runner` (WatchPaths on `recipes.yaml` + hourly backstop, `RunAtLoad false`), currently in **DRY-RUN** (logs only, executes nothing).

- **Allowlist = security boundary.** Only `enabled: true` recipes in `recipes.yaml` may run; adding/enabling one is a security decision. v1 recipes: `qmd-reindex`, `workspace-drift`, `token-report` (script-only, zero-token).
- **Default DRY-RUN.** LIVE requires BOTH `export RECIPE_RUNNER_LIVE=1` *and* `touch ~/.claude/queue/.recipe-runner-enabled`. **Kill switch:** `rm ~/.claude/queue/.recipe-runner-enabled`.
- **Dependency:** the runner pins `~/.claude/.venv` (PyYAML) + Homebrew on `PATH`; if the venv is missing it fail-closes. The same venv backs `queue.sh`/`session-review.sh`.
- **Logs (redacted):** `~/.claude/logs/recipe-runner/` (per-run + `audit.log`).
- **Uninstall:** `launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/is.your-org.recipe-runner.plist`.

**Before enabling LIVE or adding v1.5 Codex recipes** — complete the pending hardening (pending security re-review): pass `recipes_json` via stdin rather than string-interpolation, and correct the codex `--sandbox workspace-write --cd <dir>` syntax. v1 script-only recipes carry no model-dispatch risk.

## Reference

- **Full decomposition standard & admission protocol:** `~/.claude/agents/orchestrator.md` — section "# Task Queue & Token-Gated Admission"
- **Goal-loop skill:** `~/.claude/skills/goal-loop.md`
- **Goal command:** `~/.claude/commands/goal.md`
- **Session performance feedback:** `~/.claude/docs/session-performance-feedback.md`
