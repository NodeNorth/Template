# Verification Report: {TASK-ID}

> Evidence of completion. "Done" means evidence exists — no verification report, not done.
> Use existing checks; do NOT add a per-repo collision script — `session-preflight.sh` is the
> pre-edit conflict gate.

## Task

- Task / WP: {TASK-ID}
- Branch: {branch}
- Date: {YYYY-MM-DD}

## Acceptance criteria

- [ ] AC1
- [ ] AC2
- [ ] AC3

## Commands run

```bash
git status
git diff --check
session-preflight.sh {repo} {files…}
# project checks, e.g.: pytest / npm test / ruff check . / markdownlint-cli2 / mkdocs build --strict
# secret scan before commit
```

## Results

| Check | Result | Notes |
|---|---|---|
| git status | pass / fail | |
| git diff --check | pass / fail | |
| session-preflight.sh | clear / conflict | exit 0 / exit 3 |
| tests | pass / fail / n/a | |
| lint / typecheck | pass / fail / n/a | |
| secret scan | clean / findings | |

## Files changed

-

## Risks remaining

-

## Reviewer required?

Yes / No — (Yes for medium/high risk; route to `code-reviewer` / `security-reviewer` / `/review`.)

## Done?

Yes / No
