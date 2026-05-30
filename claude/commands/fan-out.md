---
description: Decompose a task into small work-packages and run them as parallel waves to finish faster. Thin wrapper over the orchestrator (decomposition + risk), queue.sh ready (wave query + gate cap), and the ADR-0014 coordination scripts (preflight/locks). Reimplements none of them.
---

Break down and parallelize this task: **$ARGUMENTS**

Maximize *wall-clock speed* by splitting the work into independent work-packages (WPs) and dispatching each wave of mutually-independent WPs **in a single message**. You orchestrate; you do not loosen any gate. **Reuse, never reinvent:** decomposition + L1–L4/risk classification → the `orchestrator` agent; wave selection + token cap → `queue.sh ready`; collision safety → `session-preflight.sh` / `session-lock.sh`.

## Steps

**1. Decompose for parallelism.** Apply the orchestrator **Work-Package Decomposition Standard**. Aim for a *wide, shallow* dependency graph: split along independent file/dir boundaries, find the **critical path** (longest `depends_on` chain — it sets the wave count), keep `depends_on` minimal, and declare `--paths` on every editing WP. Prefer many small verifiable WPs over one large one.

**2. Enqueue.** Add each WP with its owner, tier, engine, deps, group, and paths:
```bash
~/.claude/scripts/queue.sh add --title "…" --owner code-editor --tier sonnet \
  --engine claude --priority P1 --depends WP-… --group g1 --paths src/x.py
```
Tiny tasks (≤2 WPs, no deps) may stay inline in a Task Ledger instead of the queue.

**3. Gate + get the wave.** Never force work through a constrained window:
```bash
~/.claude/scripts/queue-gate.sh          # supply: Green / Yellow / Red
~/.claude/scripts/queue.sh ready         # the whole next dispatchable wave (gate-capped, paths-deconflicted)
```
`ready` already enforces the cap (Green ≤5 / Yellow ≤3 / Red =1 + light tiers) and drops same-`paths` collisions to a later wave.

**4. Preflight + dispatch the wave in ONE message.** Before editing, check for cross-session conflicts on the wave's paths:
```bash
~/.claude/scripts/session-preflight.sh <repo> <files…>   # exit 3 = conflict → resolve first
```
Then launch the whole wave concurrently — multiple tool calls in one message, each subagent **model-pinned** to its `model_tier` (pin `general-purpose`/`Explore` to `sonnet` explicitly; bulk → `executor@sonnet`; repo-shaped >5 files → Codex). Use **`run_in_background: true`** for long-running WPs (Codex/Gemini runs, builds, multi-minute agents); foreground for quick reads. Lock shared files/systems (`session-lock.sh`) where needed.

**5. Reconcile + advance.** Collect each result, verify it, then `queue.sh done <id>` (or `failed`). Completing a wave unlocks the next — return to step 3 and dispatch the next wave. Resolve any conflict before advancing dependents.

**6. Stop.** When `queue.sh ready` returns `none`, merge the wave outputs into one coherent result and report.

## Output

```markdown
## Fan-out — <one-line restatement>
**Complexity:** L1–L4 · **Risk:** Low/Med/High/Critical · **Gate:** Green/Yellow/Red · **Critical-path length:** N waves

**Wave plan**
| Wave | WP ids (one message) | Owner@Tier / Engine | run_in_background? | Unlocks |
|---:|---|---|---|---|
| 1 | … | … | … | Wave 2 |

**Dispatched:** <wave just launched>  ·  **Deferred:** <WPs + reason: dep / path-conflict / cap / tokens>
**Next action:** <next wave, or "merge + report">
```

## Rules
- Thin dispatcher: reuse the orchestrator, `queue.sh`, and the coordination scripts — reimplement no decomposition/gate/lock logic.
- **Gate is law.** Red = serialize (1, light tiers); never force an opus WP through Red. Defer to `waiting-tokens`.
- **No two WPs in one wave touch the same file** (`--paths` guard + `session-preflight.sh`). The orchestrator owns `orchestrator.md`; delegate only non-overlapping paths.
- **Model-pin every WP.** Don't let `general-purpose`/`Explore` silently inherit opus.
- Interactive only — this is *not* the gated unattended `queue-runner.sh` (Phase 3). A human is present each wave.
- High/critical-risk WPs (deploy, secrets, prod, DNS, financial) → `waiting-user` until approved; never auto-dispatch them in a wave.
- Don't over-split: fan out only as wide as the work genuinely divides. One clean WP beats three contrived ones.
