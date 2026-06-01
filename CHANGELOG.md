# Changelog

All notable changes to this template are documented here. Format loosely follows
[Keep a Changelog](https://keepachangelog.com/). Dates are ISO (YYYY-MM-DD).

## [Unreleased]

## [0.2.0] — 2026-06-01

Safe-defaults, publication-safety & generalized-system-update release. Hardens the
template for broad reuse and syncs the latest agent-system content.

### Added
- **Sanitization tooling**: `claude/scripts/sanitize-workspace.py` (two-pass redactor —
  drops secret files, redacts common tokens/keys/IPs incl. GitHub/GitLab/AWS/Google/
  OpenAI/Stripe/Slack/JWT and IPv4/IPv6, with a `--strict` re-scan) and
  `claude/scripts/verify-public.sh` (pre-publish verifier: FAIL on real token/key bodies +
  a gitignored `.sanitize-denylist.txt`, WARN on private IPs).
- **CI** (`.github/workflows/template-ci.yml`): shell + Python syntax, safety-hook fixtures,
  **gitleaks** (authoritative scanner) and `verify-public.sh` as hard secret gates.
- **`SECURITY.md`** — no-secrets policy, safe-vs-forbidden content, tooling, vuln reporting.
- **Red-team review template** (`claude/templates/redteam-review-template.md`).
- **Project-memory scaffold** (`claude/templates/workspace-baseline/project-memory/`):
  CHANGELOG/DECISIONS/IMPROVEMENTS/LESSONS_LEARNED/OPEN_POINTS/PROJECT_MEMORY/RUNBOOK/
  TOOL_REGISTRY living-dossier set.
- **Power-user settings profile** (`claude/settings.local.poweruser.example.json`).
- **Collaboration artifact templates** (`claude/templates/collab/`):
  `handoff.md`, `review.md`, `verification.md`, `task.md` — durable, committable
  session-to-session handoff / independent-review / verification-evidence / task-spec
  artifacts. They reference the existing coordination scripts (`session-preflight.sh`,
  `worktree-task.sh`, `queue.sh`) rather than introducing a parallel locking/taskboard
  mechanism — the runtime coordination layer (locks/claims/queue) remains authoritative.
- **`code-commenter` agent** + canonical commenting / Clean Code standard at
  `claude/docs/reference/code-commenting-and-clean-code-standards.md`.
- **Doctrine rules in `claude/CLAUDE.md`**: a **Planning** rule (plan before executing any
  major task/change; evaluate which tools/agents/scripts to use — custom + built-in — how and
  when), a **Testing & Verification** rule (design tests up front, run them before declaring
  done, test often, record bugs/anomalies in the project lessons log), and an **Evaluation,
  Performance & Logging** rule (review each tool/agent/skill's performance + value per use, log
  to scorecards / session-review / task-verdict, run skill-evaluation tests when appropriate).

### Changed
- **Safe-by-default settings**: `settings.local.example.json` now auto-approves only
  read-only/diagnostic commands. Git writes and 1Password reads moved to the opt-in
  power-user profile.
- **Safer installer**: `install.sh` defaults to add-missing-only (conflicts are listed,
  never overwritten); adds `--overwrite` (with timestamped backup) and `--restore`; fixes a
  bug where it exited non-zero on a successful run; honest wording.
- `CONTRIBUTING.md` now uses `verify-public.sh` + a gitignored denylist instead of a
  hardcoded brand grep.
- **Infisical** is the recommended default secrets backend for new projects/setups;
  **1Password** remains fully supported.
- **Gemini** is repositioned as an optional / opt-in second-opinion and extra
  large-context engine; Codex remains the primary high-context worker.

### Security
- Sanitizer/verifier are explicitly framed as **best-effort** (pair with gitleaks); gitleaks
  is the authoritative scanner and a hard CI gate. Reviewed by `security-reviewer`
  (APPROVE-WITH-CONDITIONS — all conditions addressed). Verified gitleaks-clean.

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
