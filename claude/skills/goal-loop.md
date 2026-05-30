---
name: goal-loop
description: Use when an L2+ task has a clear optimization target and benefits from iterative refinement — quality-sensitive work, multi-step outputs, architecture decisions, or any task where the first draft is unlikely to be the final answer.
---

# Goal Loop Skill

## When to Use

Invoke this skill when:

- the task is L2 or higher complexity,
- the output has a clear quality target (correctness, clarity, coverage, safety, etc.),
- the first pass will likely need one or more refinement cycles,
- the work involves architecture, agents, scripts, workflows, or documentation systems,
- a subagent or tool produces partial output that needs evaluation before acceptance.

Do not invoke for simple L1 tasks where one direct execution is sufficient.

## Prerequisite: Write the Stop Condition First

Before executing a single step, write down an explicit stop condition in this form:

```markdown
## Goal Function

Primary objective:
- [What this task optimises for]

Optimization priorities:
1. [Most important property]
2. [Second]
3. [Third]

Tradeoffs:
- [What you are willing to sacrifice]

Stop condition:
- [The concrete, testable state at which iteration ends]
```

This follows the Goal Function format defined in the orchestrator agent
(`~/.claude/agents/orchestrator.md` — section "# Iterative Work, Goal Function & Built-In Tool Use").
Do not begin iteration until the stop condition is written.

## The Loop

The orchestrator defines the full iteration loop. Run it exactly as specified there:

```
Define goal → Plan → Execute → Evaluate → Improve → Verify → Stop when good enough
```

Each cycle:

1. **Baseline** — produce the first working version; keep scope controlled.
2. **Evaluate** — compare output against the goal function; identify gaps, errors, risks.
3. **Improve** — fix highest-value issues first; re-run verification checks.
4. **Stop gate** — apply `verification-before-completion` before claiming any iteration is done.

The orchestrator's Evaluation Criteria table and Stop Conditions list govern when to exit the loop.
Reference them; do not restate them here.

## Stop Gate: verification-before-completion

Before declaring any iteration or the full task complete:

1. Identify the command or check that proves the claim.
2. Run it fresh, in full.
3. Read the complete output and confirm it against the goal function's stop condition.
4. Only then declare the iteration done.

This follows the `verification-before-completion` skill exactly. No exceptions.

## Loop Breaker (hard retry limit)

The loop is bounded. If the **same** verification/test/build check **fails 3 consecutive times**, **HALT** — do not start a 4th cycle on that step. Report the failing step, the three attempts, the observed error, and a recommended next action, then stop (use the "Stopping Before Full Completion" block below). Blind retrying past 3 is forbidden; if a failure may touch production, secrets, data loss, or hardware, escalate on the **first** failure instead of looping. See the orchestrator "## Loop Breaker / Retry Limit".

## Stopping Before Full Completion

If a blocker, missing input, or risk prevents safe continuation, output:

```markdown
## Stopping Reason
[Why]

## Remaining Work
- [Open item]

## Recommended Next Action
[Next step]
```

## Output Format Per Iteration

```markdown
### Iteration N — [Label]
**Changes made:** [what changed]
**Verification run:** [command + result]
**Goal function status:** [met / partial / not met]
**Decision:** [continue / stop — reason]
```
