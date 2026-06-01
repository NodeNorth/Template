# project-memory scaffold

This directory contains eight template files that form the persistent memory layer for
a Claude Code workspace project. Copy the whole directory into your project and
instantiate each file by replacing `<project-slug>` and the other bracketed placeholders.

## Files

| File | Purpose |
|---|---|
| `PROJECT_MEMORY.md` | Narrative context loaded at session start |
| `RUNBOOK.md` | Operational start/stop/backup/restore/troubleshoot procedures |
| `DECISIONS.md` | Append-only log of architectural and operational decisions |
| `LESSONS_LEARNED.md` | Append-only lessons from sessions, incidents, and reviews |
| `IMPROVEMENTS.md` | Append-only improvement backlog promoted to issues when ready |
| `OPEN_POINTS.md` | Status table of unresolved questions and pending work items |
| `TOOL_REGISTRY.md` | Inventory of every tool/service the project depends on |
| `CHANGELOG.md` | Keep-a-Changelog versioned release history |

## Session closeout discipline

At the end of every working session, append any new rows to:

- `DECISIONS.md` — if an architectural or operational choice was made
- `LESSONS_LEARNED.md` — if something is worth remembering for the next session
- `IMPROVEMENTS.md` — if a backlog item was identified
- `OPEN_POINTS.md` — if a question was opened or resolved

This closeout-mirroring practice keeps the scaffold current without a separate review
step. Do not batch updates across multiple sessions — write while the context is fresh.
