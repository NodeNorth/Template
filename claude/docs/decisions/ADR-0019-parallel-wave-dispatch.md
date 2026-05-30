# ADR-0019 — Parallel Wave Dispatch: `queue.sh ready` + wave-plan doctrine

- **Status:** Accepted (2026-05-26)
- **Deciders:** User (owner) + orchestrator
- **Relates to:** ADR-0004 (token-gated queue + cross-engine failover — the layer this builds on), ADR-0014 (multi-session coordination — the collision-safety primitives a wave relies on), the orchestrator "Parallel Dispatch Rule" and "Work-Package Decomposition Standard".

## Context

The request was to make the orchestrator **break tasks into smaller pieces and run more agents in parallel to finish faster**. A 3-agent read-only survey of the existing system found that the parallelism *capability* already exists end-to-end — `queue.yaml`/`queue.sh` carry `parallel_group` + `depends_on` per WP, `queue-gate.sh` reports the admissible-tier set, the ADR-0014 coordination layer prevents write collisions, and the doctrine already says "launch independent subagents in a single message." What was missing was the **operational glue** that makes fan-out the routine default rather than a manual, easy-to-forget step. Four concrete gaps:

1. **`queue.sh next` returns exactly one WP** and never reads the stored `parallel_group` field — no batch/wave query. Fanning out N WPs meant calling `next` serially or hand-computing the independent set.
2. The **Required Output Format had no "Wave Plan"** — plans defaulted to a sequential Task Ledger.
3. **`run_in_background` was mentioned once with no guidance** — no concurrency caps, no "which WP shapes background vs block."
4. **Decomposition wasn't aggressive toward parallelism** — no critical-path / file-boundary splitting rule.

## Decision

Add the missing glue; build no new autonomy. Five additive, reversible changes:

| Change | What | Rationale |
|---|---|---|
| **`queue.sh ready` [--json]** | New subcommand returning the whole next dispatchable **wave** — every dep-satisfied, tier-admissible, non-conflicting WP — reusing the existing `is_ready`/`tier_admissible`/`gate_overall` logic. | Closes gap 1 with no schema change. The tool now does the ready-set + grouping the orchestrator previously had to compute by hand. |
| **Gate caps in the tool** | `ready` caps the wave by gate state: **Green ≤5 / Yellow ≤3 / Red =1 + light tiers only**. | Encodes "Red = no heavy parallel fan-out" deterministically so the throttle can't be forgotten. |
| **`--paths` field + conflict guard** | `queue.sh add --paths a,b`; `ready` drops a WP whose `paths` overlap a higher-priority WP already in the wave (to a later wave). Additive, backward-compatible (defaults empty). | Makes "never fan out two WPs that edit the same file" a deterministic check, not guesswork. Complements `session-preflight.sh`. |
| **Wave Plan + caps + decompose-for-parallelism in `orchestrator.md`** | New "Wave Plan" output section; concrete concurrency caps matching the tool; `run_in_background` guidance (long WPs → background); a decompose-for-parallelism principle (wide-shallow graph, split on file boundaries, minimize deps, find the critical path). | Changes the orchestrator's *default behaviour* from serial ledger to parallel waves. |
| **`/fan-out` command + runbook wave-drain** | Thin command (decompose → enqueue → `ready` → preflight → dispatch wave in one message → reconcile → repeat). Runbook updated from serial `next` to wave-drain. | Operationalizes the loop without reimplementing the orchestrator, queue, or coordination scripts. |

## Declined / Out of scope

- **Unattended/autonomous wave draining** (the gated Phase-3 `queue-runner.sh`). This remains interactive-only — a human is present each wave. No change to the autonomy posture.
- **No new agent.** No `registry.yaml` / scorecard change. Existing agents (`executor`, `code-editor`, Codex, etc.) are the wave workers.
- **No `settings.json` change** (orchestrator self-edit is classifier-blocked; nothing here requires it).

## Consequences

- **Positive:** multi-step L2–L4 tasks finish in fewer wall-clock rounds; the safe path (gate cap + conflict guard) is now the *easy* path; tool and doctrine caps agree, so the throttle is consistent.
- **Cost:** slightly higher peak token burn during a wave — bounded by the gate caps (Red serializes). Parallel agents lose the orchestrator's running context, which the self-contained WP decomposition standard already assumes.
- **Reversible:** all changes are additive; `queue.sh next` and the serial drain still work unchanged.

## Verification

`bash -n` + shellcheck clean (one pre-existing `SC2034` left untouched). Functional test on a throwaway queue confirmed: Green wave caps at 5 with path-conflict + dependency deferral; `--json` parses; Red wave serializes to 1 light-tier WP; completing a WP unlocks its dependents and frees its path for the next wave.

## Note

ADR number: **0017 and 0018 were both already taken by concurrent sessions** between planning and writing this record — reconfirming the standing lesson that ADR numbers are contended; `ls docs/decisions/` immediately before numbering.
