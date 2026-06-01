# SCRIPTS

Reference for every script in `claude/scripts/`. Source: `claude/scripts/README.md` and script headers.

Cross-references: [WORKFLOWS.md](WORKFLOWS.md) | [AGENTS.md](AGENTS.md) | GETTING-STARTED.md | CUSTOMIZE.md

---

## Conventions

- Scripts use `set -euo pipefail`. All support `-h` / `--help`.
- **Read-only** scripts never mutate queue state, files, or remote systems. Marked below.
- `--dry-run` is supported where the script mutates state.
- No secrets or machine-specific paths embedded — use `$HOME`, arguments, or env vars.
- Codex/Gemini transcripts land in `<cwd>/_working/<codex-runs|gemini-runs>/<timestamp>-<slug>.log` (mode 600).

---

## Health and Drift Detection

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `doctor.sh` | Unified health-check wrapper — runs all drift/health subscripts in one pass, prints PASS/WARN/FAIL summary | No | `bash doctor.sh` |
| `health-report.sh` | Scheduled read-only health snapshot; runs `doctor.sh` + `workspace-check.sh`, writes timestamped Markdown to `logs/health/`; designed for unattended launchd execution | No | `bash health-report.sh [--scope daily\|weekly\|auto] [--quiet]` |
| `workspace-check.sh` | Daily/weekly/monthly periodic workspace check (discovery, not test runs) | No | `bash workspace-check.sh [--scope daily\|weekly\|monthly] [--cwd DIR]` |
| `agent-registry-check.sh` | Drift detector — checks every `agents/*.md` against `registry.yaml` and `agent_scorecards.md`; flags UNREGISTERED / MISSING-PROFILE / MISSING-SCORECARD / MISSING-ANCHOR | No | `bash agent-registry-check.sh [--quiet]` |
| `adr-check.sh` | ADR number collision/gap guard for `docs/decisions/`; flags duplicate or skipped numbers; prints next free ADR number | No | `bash adr-check.sh` |
| `tool-map-check.sh` | Drift detector for the cross-artifact tool index; checks `commands/*.md`, `scripts/*.sh`, and configured MCP servers against `docs/tool-and-skill-map.md`; flags UNDOCUMENTED / MISSING | No | `bash tool-map-check.sh [--quiet]` |
| `ssh-hosts-check.sh` | Drift detector for `ssh-operator` — compares `~/.ssh/config` against `metadata/ssh-approved-hosts.md`; flags UNTRACKED / STALE / IP-MISMATCH; no SSH connection made | No | `bash ssh-hosts-check.sh [--quiet]` |
| `verify-mcp.sh` | MCP smoke-test — checks each configured server: binary on PATH, `op://` secret resolves (never prints values), http reachability, optional `--handshake` | No | `bash verify-mcp.sh [--server NAME] [--handshake] [--timeout S] [--json]` |
| `vault-health.sh` | Read-only health check for an Obsidian vault — qmd index freshness, vault git state, secret-name scan (filenames only, never contents) | No | `VAULT_DIR=... bash vault-health.sh` |

---

## Token and Cost

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `token-check.sh` | Token/cost supply check — wraps `ccusage` (via npx); reads local JSONL transcripts for Claude/Codex/Gemini; burn-rate projections | No | `bash token-check.sh [--scope active\|today\|week\|month] [--brief] [--json]` |
| `session-review.sh` | Session efficiency reviewer — parses Claude Code JSONL transcripts; reports token totals, per-model breakdown, opus share %, delegation routing, and an Efficient/Review/Inefficient verdict; optional `--log` writes to metadata | No (unless `--log`) | `bash session-review.sh [--session UUID] [--date YYYY-MM-DD] [--json] [--log]` |
| `agent-usage.sh` | Per-agent invocation telemetry — scans subagent transcripts; tallies invocations, output tokens, and last-used date per agent; cross-references `registry.yaml`; flags 0-invocation agents as ARCHIVE-CANDIDATE | No | `bash agent-usage.sh [--json]` |
| `task-verdict.sh` | Per-task verdict logger — `log` appends an E(fficient)/I(nefficient)/F(ailure) verdict to `metadata/task-verdicts.jsonl` (mode 600); `report` summarizes counts, cost, and last 10 entries | `log` mutates | `bash task-verdict.sh log --task LABEL --verdict E [--cost N] [--note TEXT]` / `bash task-verdict.sh report` |

---

## Task Queue

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `queue.sh` | Work-package manager backed by `queue/queue.yaml`; `add/update/done` mutate; `ready` returns the full next dispatchable wave (gate-capped, path-deconflicted) for parallel fan-out; `next` returns one WP; requires PyYAML | `add/update/done` | `bash queue.sh add --title "..." --tier sonnet --paths src/x.py` / `bash queue.sh ready` / `bash queue.sh done WP-20260525-001` |
| `queue-gate.sh` | Read-only token gate — queries spend across Claude/Codex/Gemini; derives Green/Yellow/Red state and the currently admissible model-tier set | No | `bash queue-gate.sh` / `bash queue-gate.sh --json` |
| `recipe-runner.sh` | Autonomous recipe runner for vetted recipes from `queue/recipes.yaml`; dry-run default; requires kill-switch file + `RECIPE_RUNNER_LIVE=1` env var for live mode; `--relock` regenerates the integrity lock | Live mode mutates | `bash recipe-runner.sh` / `RECIPE_INTEGRITY=1 bash recipe-runner.sh` / `bash recipe-runner.sh --relock` |

---

## Multi-Session Coordination

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `session-lock.sh` | Cross-session file and system locks — atomic mkdir-based; TTL + dead-holder reclaim | `acquire/release` | `bash session-lock.sh acquire system git-index:my-repo` / `bash session-lock.sh release system git-index:my-repo` |
| `session-claim.sh` | Claim a queue work-package for exclusive access by one live session | `claim/release` | `bash session-claim.sh claim WP-20260525-001 --note "repo short-name"` |
| `session-heartbeat.sh` | Write and show session liveness and activity heartbeats | `write` | `bash session-heartbeat.sh beat --phase implementing --cmd "editing X"` / `bash session-heartbeat.sh show` |
| `session-status.sh` | Read-only multi-session monitor; shows active sessions, locks, claims; optional orphan reaper | `--reap` only | `bash session-status.sh` / `bash session-status.sh --json` / `bash session-status.sh --reap` |
| `session-preflight.sh` | Pre-edit conflict check — verifies no other session is actively editing a path or holds the git index lock; exit 3 = conflict | No | `bash session-preflight.sh ~/Projects/your-org/my-repo path/to/file` |
| `worktree-task.sh` | One task = one git worktree under `_agent-worktrees/`; seeds task files and WIP branch | `start/clean` | `bash worktree-task.sh start ~/Projects/your-org/my-repo TASK-001 short-name` |
| `memory-health-segment.sh` | Reports MEMORY.md size vs. the load cap; warns when the index is approaching the limit | No | `bash memory-health-segment.sh` |

**Shared library:** `scripts/lib/coord-common.sh` — lock primitives, heartbeat helpers, conflict detection. Sourced by the `session-*.sh` scripts; not executed directly.

---

## Delegation (Codex and Gemini)

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `codex-delegate.sh` | Runs a brief through Codex CLI non-interactively; captures transcript; secret guard (exit 4) + exhaustion detection (exit 5); defaults to `workspace-write` sandbox and `high` reasoning | Writes transcript | `bash codex-delegate.sh --brief ~/briefs/task.md --cwd ~/Projects/... [--reasoning high] [--sandbox workspace-write] [--dry-run]` |
| `gemini-delegate.sh` | Runs a brief through Gemini CLI; auto-fills `GOOGLE_CLOUD_PROJECT` from `gcloud`; same secret guard and exit-5 exhaustion detection as codex wrapper | Writes transcript | `bash gemini-delegate.sh --brief ~/briefs/task.md --cwd ~/Projects/... [--dry-run]` |
| `bootstrap-workspace.sh` | Scaffolds `templates/workspace-baseline/` into a target project; idempotent (existing files kept); refuses `/`, `/home`, `/Users`, `$HOME`; requires `--force` for dirs with >50 existing files | Yes | `bash bootstrap-workspace.sh ~/Projects/your-org/my-project [--force]` |

---

## Secrets and 1Password helper scripts

Infisical is the recommended default secrets backend for new projects/setups. The scripts below
remain available for projects using the fully supported 1Password alternative.

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `op-check.sh` | Verify `op` CLI is installed and the session is signed in | No | `bash op-check.sh [--quiet]` |
| `op-create.sh` | Convention-enforcing 1Password item creation for autonomous non-prod credential provisioning; generates values via `op` (never argv/stdout/disk); prints only the `op://` reference; refuses `--env prod` without `--approved` | Yes (creates vault items) | `bash op-create.sh --type password --env dev --system my-app --purpose api-access` |
| `op-run-deploy.sh` | Injects 1Password secrets via `op run --env-file` then execs a command | Depends on wrapped command | `bash op-run-deploy.sh .env.op.example -- ./deploy.sh` |

---

## Safety Hooks and Utilities

| Script | Purpose | Mutates? | Example |
|--------|---------|----------|---------|
| `block-dangerous-bash.sh` | PreToolUse destructive-command guard — blocks `rm -rf /`, `mkfs`, raw `dd`, fork bombs, and other dangerous patterns; 37/37 fixtures pass | No | Invoked automatically by the PreToolUse hook (not called directly) |
| `block-dangerous-bash.fixtures.sh` | Fixture and self-test suite for the destructive-command guard | No | `bash block-dangerous-bash.fixtures.sh` |
| `taint-gate.sh` | PreToolUse injection review-gate — sets a session-scoped taint marker when untrusted-content tools fire; emits `ask` when a tainted session then attempts an autonomous/external-write Bash action; fail-open | No | `bash taint-gate.sh [--self-test]` — **not wired by default, pending review + approval** |
| `taint-gate.fixtures.sh` | Self-test harness for `taint-gate.sh`; 23 assertions; uses isolated coord dir | No | `bash taint-gate.fixtures.sh` |
| `model-indicator.sh` | Status-line renderer — reads stdin JSON and outputs a model badge, project folder, context %, and 5-hour rate-limit % | No | Invoked by the `statusLine` hook in `settings.json` |
| `_add-statusline.py` | Key-scoped `settings.json` updater — writes only the `statusLine` block, preserves all other keys | Yes (`settings.json`) | `python3 _add-statusline.py` |

---

## Hook Wiring

Two scripts are wired as hooks in `settings.json`:

- **`block-dangerous-bash.sh`** — wired as the `PreToolUse` `Bash` hook. Fires automatically before every Bash tool call and blocks known destructive patterns.
- **`model-indicator.sh`** — wired as the `statusLine` hook. Renders the model tier, project, and token context in the Claude Code status bar on every interaction.

`taint-gate.sh` ships with the payload but is **not wired** by default. Enable it by adding it to `settings.json` after reviewing the fixtures and getting approval.

---

## Adding a New Script

1. Use `set -euo pipefail` (bash) or equivalent (Python).
2. Provide `-h` / `--help` output.
3. Make it idempotent.
4. Do not embed secrets or machine-specific paths — use `$HOME`, arguments, or env vars.
5. Update `scripts/README.md` and this reference table.
