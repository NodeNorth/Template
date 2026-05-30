---
description: Dispatch a focused code review of a diff, file set, branch, or PR via the code-reviewer agent.
---

Run a code review on: **$ARGUMENTS** (a diff, file set, branch, or PR — default to the current `git diff` if none given).

1. Scope it: if no target is given, use `git status` + `git diff` for uncommitted changes; otherwise the named files/branch/PR.
2. Dispatch the **`code-reviewer`** agent with the scoped diff and relevant context — checking correctness, maintainability, security basics, and project-rule alignment.
3. Relay findings ordered: critical issues first, then improvements, then nits.
4. For deeper security concerns, escalate to the `security-reviewer` agent (or `/security-review`).

Review only — make no changes. (The superpowers `requesting-code-review` skill is also available for the full review workflow.)
