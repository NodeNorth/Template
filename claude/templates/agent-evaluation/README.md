# Agent Evaluation Templates

Reusable templates for evaluating agent **outputs** and reviewing agent **purpose/scope**.

These exist as a **process + templates**, not a dedicated evaluation agent. Per the
[agent-system-evolution doctrine](../../docs/agent-system-evolution.md), the evaluation
work is owned by existing agents:

| Step | Owner |
|---|---|
| Score an output / run the rubric | `orchestrator` (verification gate) |
| Skeptical "is this needed?" challenge for new/changed agents | `code-reviewer` (Proposal Review mode) |
| Record results in the scorecards | `documentation-writer` (Librarian Duties) |
| Registry/scorecard drift check | `scripts/agent-registry-check.sh` (deterministic) |

> **Why no standalone agent?** A 2026-05-25 review scored an "Agent Evaluation & Improvement
> Agent" at 3/10 on the 4-of-10 gate — it failed role-distinctness (heavy overlap with
> orchestrator + code-reviewer + documentation-writer) and would have created a second
> authority over agent governance. The *framework* was adopted; the agent was not.

## Templates

| File | Use when |
|---|---|
| `evaluation-report.md` | Scoring a specific agent output against its task |
| `scorecard.md` | The weighted 10-category 1–5 rubric (standalone) |
| `test-case.md` | Defining a repeatable test for an agent |
| `purpose-review.md` | Periodic review of whether an agent should keep/narrow/merge/split/retire |
| `structure-decision.md` | Deciding and recording a merge/split/retire/rewrite action |

## When to evaluate

- After meaningful specialist work (setup guides, infra automation, code gen, security-sensitive
  tasks, client-facing deliverables).
- On the 30-day scorecard review cadence (sooner if an agent has been called 3+ times).
- Before promoting a `proposed` agent to `active`.

## Minimum acceptance (for technical / client-facing work)

- Final score ≥ **4.0 / 5.0**
- Accuracy ≥ **4.0**, Security & Safety ≥ **4.0**
- Output states assumptions + limitations, includes verification steps, is reusable.
