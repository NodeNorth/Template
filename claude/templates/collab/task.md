# Task: {TASK-ID}

> Task definition / work package. For multi-step work this maps to a `queue.yaml` WP
> (`queue.sh add …`) — this file is the human-readable spec, the queue is the source of truth.

## Objective

{What should be achieved? One sentence.}

## Scope

### In scope

-

### Out of scope

-

## Owner

- Agent / session: {owner}
- Model tier: script / haiku / sonnet / opus / codex
- Engine: claude / codex / gemini / script
- Branch / worktree: {agent/TASK-ID-short} (via `worktree-task.sh start`)

## Allowed files

-

## Restricted files (require explicit approval)

- `.env*`, `secrets/*`, `infra/*`, `production/*`, `customer/*`, `.github/workflows/*`

## Acceptance criteria

- [ ]
- [ ]

## Risks

- Complexity: L1 / L2 / L3 / L4
- Risk: Low / Medium / High / Critical

## Required verification

- [ ] `session-preflight.sh {repo} {files…}` (exit 0)
- [ ] `git status` / `git diff --check`
- [ ] relevant tests / lint / build
- [ ] secret scan
- [ ] handoff created (`templates/collab/handoff.md`)
- [ ] review completed if medium/high risk (`templates/collab/review.md`)
- [ ] verification report (`templates/collab/verification.md`)
