---
description: Start a goal-loop session on a target task — writes the goal function, runs iterative refinement, and gates completion through verification-before-completion.
---

Apply the `goal-loop` skill at `~/.claude/skills/goal-loop.md` to the following target:

**Target:** $ARGUMENTS

Work through these steps:

1. Restate the target in one sentence.
2. Write the Goal Function (primary objective, priorities, tradeoffs, stop condition) before doing any work.
3. Run the Define→Plan→Execute→Evaluate→Improve→Verify→Stop loop.
4. Apply `verification-before-completion` before declaring any iteration done.
5. Stop when the written stop condition is met and verification evidence confirms it.
6. Report the final iteration summary.
