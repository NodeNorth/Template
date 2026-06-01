# ~/.claude/scripts/

User-level reusable scripts the orchestrator may invoke during delegation, scaffolding, or verification.

| Script | Purpose | Usage |
|---|---|---|
| `codex-delegate.sh` | Run a brief through Codex CLI non-interactively, capture transcript | `codex-delegate.sh --brief PATH [--cwd DIR] [--dry-run] [--model M]` |
| `gemini-delegate.sh` | Run a brief through Gemini CLI; auto-fills `GOOGLE_CLOUD_PROJECT` from `gcloud` | `gemini-delegate.sh --brief PATH [--cwd DIR] [--dry-run] [--model M]` |
| `bootstrap-workspace.sh` | Scaffold the `~/.claude/templates/workspace-baseline/` tree into a target project | `bootstrap-workspace.sh TARGET_DIR [--force]` |
| `workspace-check.sh` | Daily/weekly/monthly periodic workspace check (discovery, not test runs) | `workspace-check.sh [--scope daily\|weekly\|monthly] [--cwd DIR]` |
| `health-report.sh` | Scheduled, read-only health snapshot — runs `doctor.sh` + `workspace-check.sh` and writes a timestamped Markdown report to `logs/health/` (daily; weekly review on Mondays). Built to run unattended under launchd (template `launchd/is.your-org.health-report.plist`; gated installer `_working/tasks/install-health-report.sh`). Non-interactive, offline-safe. | `health-report.sh [--scope daily\|weekly\|auto] [--quiet]` |
| `op-check.sh` | Verify `op` CLI installed and signed in | `op-check.sh [--quiet]` |
| `op-create.sh` | Convention-enforcing 1Password item creation for autonomous "on-the-go" provisioning (password/login/ssh/api). Generates the value via `op` (never argv/stdout/disk); reads provider tokens from STDIN; enforces vault/naming/tags; refuses `--env prod` without `--approved`; prints only the `op://` ref. | `op-create.sh --type T --env E --system S --purpose P [--vault V] [--username U] [--url] [--token-stdin] [--tags] [--approved] [--dry-run]` |
| `op-run-deploy.sh` | Inject 1Password secrets via `op run --env-file` and exec a command | `op-run-deploy.sh [ENV_FILE] [-- CMD [ARGS]]` |
| `token-check.sh` | Token / cost supply check — wraps `ccusage` (via npx); reads local JSONL transcripts (Claude / Codex / Gemini); read-only | `token-check.sh [--scope active\|today\|week\|month] [--brief] [--json]` |
| `ssh-hosts-check.sh` | Drift detector for `ssh-operator` — compares `~/.ssh/config` against `~/.claude/metadata/ssh-approved-hosts.md` (alias + IP). Flags UNTRACKED / STALE / IP-MISMATCH. Read-only, no SSH. | `ssh-hosts-check.sh [--quiet]` |
| `agent-registry-check.sh` | Agent-system drift detector — checks every `~/.claude/agents/*.md` ↔ `registry.yaml` ↔ `agent_scorecards.md` stay in sync. Flags UNREGISTERED / MISSING-PROFILE / MISSING-SCORECARD / MISSING-ANCHOR. Read-only. | `agent-registry-check.sh [--quiet]` |
| `session-review.sh` | Session efficiency reviewer — parses Claude Code JSONL transcripts to report token totals, per-model output breakdown, opus share %, delegation routing, and deterministic routing flags (Efficient / Review / Inefficient verdict). Read-only except optional `--log`. | `session-review.sh [--session UUID\|PATH] [--date YYYY-MM-DD] [--json] [--log]` |
| `vault-health.sh` | Read-only health check for the your-org Obsidian vault — qmd index freshness (stat mtime/size, WARN if >36 h), vault git state (clean/dirty + last commit), secret-name scan (filenames only, never contents). No model downloads triggered. | `vault-health.sh [-h]` · env: `VAULT_DIR`, `INDEX_PATH` |
| `verify-mcp.sh` | Read-only MCP smoke-test — parses `~/.claude.json` (user + project scopes) and checks each server: binary on PATH, `op://` secret resolves (status only, never prints values; gates on `op vault list`), http reachability, and an optional `--handshake` (perl-alarm-bounded `initialize`). Catches the `-32000` unresolved-secret class. | `verify-mcp.sh [--server NAME] [--handshake] [--timeout S] [--json] [-h]` |
| `tool-map-check.sh` | Drift detector for the cross-artifact tool index — checks `commands/*.md`, `scripts/*.sh`, and configured MCP servers against `docs/tool-and-skill-map.md`. Flags UNDOCUMENTED / MISSING. Read-only. | `tool-map-check.sh [--quiet]` |
| `queue.sh` | Task queue manager backed by `~/.claude/queue/queue.yaml`. Integrates with queue-gate.sh to honour token constraints. `ready` returns the whole next dispatchable **wave** (gate-capped Green ≤5/Yellow ≤3/Red =1, `--paths`-deconflicted) for parallel fan-out; `next` returns one WP. Requires PyYAML. | `queue.sh add\|list\|next\|ready\|update\|done [args]` |
| `queue-gate.sh` | Read-only token-gate: reports current spend/burn across Claude, Codex, and Gemini; derives admissible model-tier set. Outputs human-readable summary or JSON. | `queue-gate.sh [--json] [-h]` |
| `recipe-runner.sh` | Autonomous recipe runner for vetted recipes from `~/.claude/queue/recipes.yaml` (engine=script/codex/gemini, budgets, intervals). Dry-run default; requires kill-switch + env var for live mode. Opt-in hash-pin integrity enforcement (WP-012): `--relock` regenerates `queue/recipes.lock`; `RECIPE_INTEGRITY=1` enables per-recipe sha256 verification (mismatched/missing recipes are skipped, others continue; no effect on the default launchd path). | `bash recipe-runner.sh` · `bash recipe-runner.sh --relock` · `RECIPE_INTEGRITY=1 bash recipe-runner.sh` |
| `session-lock.sh` | Cross-session file and system locks — atomic mkdir-based, TTL + dead-holder reclaim (prevents stale locks from blocking other sessions). | `session-lock.sh acquire\|release\|status LOCK_NAME [--ttl S]` |
| `session-claim.sh` | Claim a queue work-package for one live session; enforces exclusive access. | `session-claim.sh WORK_PACKAGE_ID [--abandon]` |
| `session-heartbeat.sh` | Write and show session liveness and activity heartbeats (tracks which sessions are alive). | `session-heartbeat.sh write\|show [--session UUID] [--idle SECONDS]` |
| `session-status.sh` | Read-only multi-session monitor; shows active sessions, tasks, and optional orphan reaper. | `session-status.sh [--json] [--reap]` |
| `session-preflight.sh` | Pre-edit conflict check — verifies no other session is editing a file or the git index is not locked. | `session-preflight.sh FILE|DIR [--session UUID]` |
| `worktree-task.sh` | One task = one git worktree under `_agent-worktrees/`; seeds task files (WIP branch, isolated filesystem). | `worktree-task.sh create\|delete TASK_ID [--branch BRANCH]` |
| `block-dangerous-bash.sh` | PreToolUse destructive-command guard (prevents `rm -rf /`, `mkfs`, raw `dd`, fork bombs). **Wired** as the PreToolUse `Bash` hook in `settings.json` (ADR-0014); fixtures 37/37 pass. | `block-dangerous-bash.sh [--dry-run]` (invoked automatically by the PreToolUse hook) |
| `block-dangerous-bash.fixtures.sh` | Fixture and self-test suite for the destructive-command guard. | `bash block-dangerous-bash.fixtures.sh` |
| `taint-gate.sh` | PreToolUse injection review-gate (WP-009/010, ADR-0023). Sets a session-scoped taint marker when untrusted-content tools fire (`WebFetch`, `WebSearch`, `mcp__github__`, `mcp__context7__`, `mcp__qmd-your-org__`, `mcp__fetch`, `mcp__computer-use__screenshot`); emits `ask` when a tainted session then attempts an autonomous/external-write Bash action (`ssh`, `git push`, `op-create.sh`, `gh pr create/merge`, `codex-delegate.sh`, etc.). Fail-open; session-scoped marker in `queue/coord/<session_id>.tainted`. **NOT WIRED — pending code-reviewer review + user approval to add to `settings.json`.** | `taint-gate.sh [--self-test]` |
| `taint-gate.fixtures.sh` | Self-test harness for `taint-gate.sh`. Uses an isolated `TAINT_COORD_DIR` (no real markers created); 23 assertions covering all three behaviors + fail-open. **NOT WIRED.** | `bash taint-gate.fixtures.sh` |
| `doctor.sh` | Unified health-check wrapper — runs the drift/health check scripts (agent-registry, tool-map, adr-numbers, ssh-hosts, workspace, memory-size) in one pass and prints a PASS/WARN/FAIL summary. | `doctor.sh` |
| `adr-check.sh` | ADR number collision/gap guard for `docs/decisions/` — flags duplicate or skipped numbers and prints the next free ADR. | `adr-check.sh` |
| `model-indicator.sh` | Status-line renderer (model badge + project folder + context % + 5h rate-limit %) from stdin JSON; wired via `settings.json` `statusLine`. | `model-indicator.sh` (invoked by statusLine) |
| `_add-statusline.py` | Key-scoped `settings.json` updater (Python) — writes only the `statusLine` block and preserves all other keys. | `_add-statusline.py` |
| `agent-usage.sh` | Per-agent invocation telemetry — scans all session subagent transcripts, tallies invocations + output tokens + last-used date per agentType, cross-references `registry.yaml`, flags registered agents with 0 invocations as ARCHIVE-CANDIDATE. Read-only. WP-007. | `agent-usage.sh [--json]` |
| `task-verdict.sh` | Low-friction per-task verdict logger — `log` appends an (E)fficient/(I)nefficient/(F)ailure verdict + optional cost to `~/.claude/metadata/task-verdicts.jsonl` (mode 600); `report` summarizes counts, cost, and last 10 entries. Replaces high-friction scorecards. WP-003. | `task-verdict.sh log --task LABEL --verdict E\|I\|F [--cost N] [--note TEXT]` / `task-verdict.sh report [--since YYYY-MM-DD]` |

## Shared libraries

- **`lib/coord-common.sh`** — Common utilities sourced by multi-session coordination scripts (lock primitives, heartbeat helpers, conflict detection). Not executed directly; sourced by `session-*.sh`.

## Conventions

- Scripts are idempotent and safe-by-default. `--dry-run` is supported where applicable.
- Transcripts from Codex / Gemini delegations land in `<cwd>/_working/<tool>-runs/<timestamp>-<slug>.log` so the orchestrator can review them, run verification commands, and decide accept / follow-up / escalate.
- Briefs must **not** contain secrets. The delegate wrappers refuse if the brief contains `PASSWORD=`, `API_KEY=`, or `BEGIN PRIVATE KEY`. Use your secrets manager's runtime injection — **Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password `op run -- <cmd>`** — never hardcode or commit secret values.
- `bootstrap-workspace.sh` refuses to run on `/`, `/home`, `/Users`, or `$HOME`. It refuses to scaffold into a directory with > 50 existing files unless `--force` is passed.

## Codex notes (current state on this machine)

- Binary: `/opt/homebrew/bin/codex` (`codex-cli 0.132.0`)
- Model default: `gpt-5.5`, reasoning `xhigh`, sandbox `danger-full-access` (per `~/.codex/config.toml`)
- Codex has its own `~/.codex/AGENTS.md` that complements `~/.claude/AGENTS.md`.

## Gemini notes (current state on this machine)

- Binary: `/opt/homebrew/bin/gemini` (v0.43.0, installed and live).
- OAuth-authenticated via `gcloud` (GOOGLE_CLOUD_PROJECT auto-filled from `gcloud config`; currently `your-org-service`).
- Invoked via `gemini-delegate.sh`; the orchestrator routes to Gemini when it adds clear value (Google ecosystem, second opinion, exploratory work).

## Adding new scripts

Per the orchestrator's reusable-tools rule, when a workflow becomes repetitive consider adding a new script here. Each should:

1. Use `set -euo pipefail` (or equivalent for Python).
2. Provide `-h` / `--help` output.
3. Be idempotent.
4. Not embed secrets or machine-specific paths (use `$HOME`, args, env vars).
5. Update this README's table.
