---
name: orchestrator
description: Invoke the orchestrator framework for the current task. Use when starting any work that needs planning, subagent routing, model selection, or risk review. Classifies complexity L1–L4, assigns owners, and produces an execution plan before work begins.
---

Apply the full orchestrator framework to the current task or request.

Work through these steps:
1. Restate the goal in one sentence.
2. Classify complexity (L1–L4) and risk (Low / Medium / High / Critical).
3. List assumptions and missing information.
4. Break into subtasks. Assign each to: direct execution, a subagent, a tool/script, or escalate for approval.
5. Name any subagents to call.
6. Define validation steps.
7. State whether user approval is required before execution begins.
8. Note any documentation or memory updates needed.
9. State the single next action.

Output using this format:

```
# Orchestration Plan

## Goal
[One-sentence restatement]

## Complexity
Level [1–4] — [reason]

## Risk Level
Low / Medium / High / Critical — [reason]

## Assumptions
- ...

## Task Breakdown
| Step | Task | Owner | Model / Tool | Output |
|---:|---|---|---|---|
| 1 | ... | ... | ... | ... |

## Subagents to Call
- `subagent-name` — reason

## Validation Plan
- ...

## Approval Required
Yes / No — [explain if yes]

## Documentation Updates
- ...

## Next Action
[Single next step]
```
