# Changelog

All notable changes to this template are documented here. Format loosely follows
[Keep a Changelog](https://keepachangelog.com/). Dates are ISO (YYYY-MM-DD).

## [0.1.0] — 2026-05-29

Initial public release: a sanitized, brand-agnostic Claude Code **operating-system** template.

### Added
- **Operating-system payload** (`claude/`) installable to `~/.claude`: global rules
  (`CLAUDE.md`), routing doctrine (`AGENTS.md`), `GEMINI.md`.
- **15 specialist agents** + registry (orchestrator, executor, code-editor, code-reviewer,
  security-reviewer, secrets-manager, documentation-writer, qa-test-runner, data-reviewer,
  toolsmith, cloud-architect, website-designer, project-manager, localization-copy,
  ssh-operator).
- **5 skills**, **28 slash commands**, **35+ scripts** (queue, token-gating, multi-session
  coordination, delegation, health/drift checks, safety hooks).
- **Initialization prompt** (`INIT.md`) — one-time, read-only boot/onboarding sequence.
- **Startup Rules** (remote-control, plan-first, workflows-as-needed) wired via a SessionStart
  hook in `settings.example.json`.
- **Personality** file (`PERSONALITY.md`) — customizable voice/tone.
- **Per-project workspace scaffold** (`claude/templates/workspace-baseline/`) +
  `bootstrap-workspace.sh`.
- **Human documentation** (`docs/`): ARCHITECTURE, GETTING-STARTED, CUSTOMIZE, WORKFLOWS,
  SCRIPTS, AGENTS, WORKSPACE-STRUCTURE.
- **Installer** (`install.sh`) with backup + dry-run, and example config files.
- Generic ADR template + reusable pattern ADRs.

### Security
- Fully sanitized: no secrets, credentials, personal identifiers, brand names, or real
  infrastructure. All credential references use 1Password `op://` placeholders. Real machine
  config and live state are gitignored.
