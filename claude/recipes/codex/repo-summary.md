# Codex Task Brief — Read-Only Repository Summary

## Goal
Produce a concise, accurate, structured summary of the repository rooted at the current
working directory. Read and report only — make NO changes to any file.

## Workspace Scope
- The repository at the current working directory (passed via `--cwd`).
- You may read any tracked file, directory, README, config, and the git history.
- Do NOT read or echo the contents of secret files: `.env`, `*.key`, `*.pem`,
  `**/secrets/**`, `auth.json`, or anything that looks like a credential.

## Context
This is a reusable recipe used to onboard a human or another agent to an unfamiliar
repository quickly. The reader wants a faithful map of what the repo is, how it is
organized, and its current working state — not opinions or refactors.

## Files Likely Relevant
- `README*`, `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `CHANGELOG*`
- `package.json` / `pyproject.toml` / `requirements*.txt` / `go.mod` / `Cargo.toml` /
  `docker-compose*.yml` / `Dockerfile*` (whichever exist)
- top-level directory layout and any `docs/` tree

## Required Work
1. Identify the repo's purpose and primary technologies/stack (languages, frameworks,
   key tools), citing the files you inferred each from.
2. Map the top-level directory structure (2 levels deep) with a one-line purpose per
   significant directory.
3. List the main entry points, build/run/test commands, and configuration files.
4. Summarize dependencies at a high level (package managers, notable libraries). Do NOT
   attempt to install anything or run package managers.
5. Report current git state: current branch, ahead/behind, count of modified/untracked
   files, and the last 5 commit subjects. Do not commit or change anything.
6. Note anything that looks incomplete, inconsistent, or risky (e.g. large uncommitted
   changes, TODO/FIXME density, missing README) — observations only, no fixes.

## Model / Reasoning / Sandbox Recommendation
- Model: gpt-5.5 (Codex config default)
- Reasoning effort: low (this is inspection/reporting, not hard reasoning)
- Sandbox: read-only

## Verification Commands
```bash
# Read-only context-gathering only. Run these to ground your report; do not modify state.
git rev-parse --abbrev-ref HEAD
git status --short
git log --oneline -5
ls -la
```

## Restrictions
- Do not modify, create, move, or delete any file.
- Do not run package managers, builds, migrations, or tests that write to disk.
- Do not modify production systems.
- Do not expose secrets — never print the contents of credential/secret files.
- Keep the report concise and skimmable.
- Report uncertainty clearly rather than guessing.

## Required Output
- **Purpose & stack** — what the repo is and its primary technologies.
- **Structure** — top-level layout with one-line purpose per directory.
- **Entry points & commands** — how to build/run/test, key config files.
- **Dependencies** — package managers and notable libraries (high level).
- **Git state** — branch, ahead/behind, modified/untracked counts, last 5 commits.
- **Observations** — anything incomplete/inconsistent/risky (no fixes).
- **Confirmation** — explicit statement that no files were changed (read-only run).
