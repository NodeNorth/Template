# Review: {TASK-ID}

> Independent review artifact. Reviewer should differ from builder for medium/high-risk work.
> For a full structured red-team pass use the `/review` command or `security-reviewer`; this file
> records the result.

## Reviewer

- Reviewer: {agent / session / tool}
- Branch reviewed: {branch} vs {base}
- Review type: correctness / security / tests / maintainability / scope / architecture

## Result

Pass / Pass with comments / Fail

## Findings

| Severity | Finding | File | Required action |
|---|---|---|---|
| High / Med / Low | | | |

## Verification run

```bash
session-preflight.sh {repo} {files…}   # exit 0 = clear, exit 3 = conflict
git status
git diff --check
# project checks, e.g.: pytest / npm test / markdownlint-cli2 / mkdocs build --strict
```

Results:

-

## Scope control

- Did the task stay within scope?
- Were unrelated or protected files touched? (`.env*`, `secrets/*`, `infra/*`, `production/*`)

## Merge recommendation

Merge / Revise / Reject

## Notes for integrator

-
