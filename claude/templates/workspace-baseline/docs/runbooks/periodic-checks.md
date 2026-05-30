# Periodic Workspace Checks

The orchestrator owns the long-term health of this workspace. These checklists are run on a cadence and produce a Markdown report appended to `metadata/verification_log.md`.

The daily check has a deterministic helper: `~/.claude/scripts/workspace-check.sh --scope daily --cwd <this-project>`. Weekly and monthly checks are mostly judgment-based and run interactively with the orchestrator.

---

## Daily / Session-Start Check

Goal: catch loose ends from the last session before starting new work.

- [ ] `git status` — anything uncommitted?
- [ ] `git diff --stat` + `git diff` — review uncommitted changes
- [ ] `git log --oneline -5` — what shipped recently?
- [ ] Stale branches not merged into default branch
- [ ] Untracked files that should be ignored or committed
- [ ] Open items in `metadata/review_queue.yaml`
- [ ] Pending docs from yesterday's work
- [ ] Build / test / lint status (discovery only — actual runs delegated to `qa-test-runner`)

---

## Weekly Workspace Review

Goal: keep the workspace honest and aligned.

- [ ] Workspace structure still matches the intended layout (no orphan directories, no misplaced files)
- [ ] Documentation freshness — `README.md`, `AGENTS.md`, `docs/` reflect actual state
- [ ] `CHANGELOG.md` completeness for the past week
- [ ] Open tasks and stale work (anything in `metadata/review_queue.yaml` > 7 days)
- [ ] Reusable tools created or needed (any repeating manual work?)
- [ ] Agent performance and gaps (was a subagent missing for a task?)
- [ ] Broken links or outdated references
- [ ] Test / build health (run via `qa-test-runner`)
- [ ] Security-sensitive files or accidental secrets (run `check_secrets.py` if exists)

---

## Monthly Architecture Review

Goal: prevent drift between intent and reality.

- [ ] Overall workspace architecture still makes sense
- [ ] Agent structure — any agents to add, remove, or merge?
- [ ] Tooling strategy — registry up to date?
- [ ] Documentation system — runbooks vs. decisions vs. references still well-separated?
- [ ] Git workflow — branch hygiene, commit message quality
- [ ] Automation opportunities — what's still manual that shouldn't be?
- [ ] Technical debt — list and prioritize
- [ ] Security posture — credential rotation, token scope review
- [ ] Reusable script library — promote prototypes to `reusable/`, retire dead code
- [ ] Project roadmap alignment

---

## Periodic Check Output Format

Every periodic check appends to `metadata/verification_log.md` using this format:

```markdown
# Workspace Periodic Check

## Date
YYYY-MM-DD

## Scope
Daily / Weekly / Monthly

## Summary
[Brief summary]

## Git Status
[Clean / Uncommitted changes / Issues found]

## Documentation Status
[Up to date / Needs update]

## Tests and Verification
[Passed / Failed / Not run]

## Open Issues
- [Issue]

## Recommended Actions

| Priority | Action | Owner | Deadline |
|---|---|---|---|
| High | [Action] | [Agent / person] | [Date] |

## New Tools or Agents Recommended
- [Recommendation]

## Architecture Notes
- [Observation]

## Next Check
[Date or trigger]
```
