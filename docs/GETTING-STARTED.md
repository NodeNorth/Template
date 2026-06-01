# Getting Started

Install the operating system, customize it, and run your first task. See
[ARCHITECTURE.md](ARCHITECTURE.md) for how it all fits together.

## 1. Prerequisites

- **Required:** [Claude Code](https://claude.com/claude-code) and `git`.
- **Recommended:** [`gh`](https://cli.github.com/) (GitHub), the Infisical CLI (recommended
  default for secrets), [1Password CLI](https://developer.1password.com/docs/cli/) (`op`,
  supported alternative), the Codex CLI (high-context delegation), the Gemini CLI (optional
  second opinion), and Python 3 with `pyyaml` (queue tooling). The init prompt reports what's
  present and what each unlocks.

## 2. Install

```bash
git clone https://github.com/NodeNorth/Template.git claude-os
cd claude-os

# See what the installer would do (changes nothing)
./install.sh --dry-run

# Install into ~/.claude — backs up any existing install to ~/.claude.backup-<timestamp>
./install.sh
```

The installer copies the `claude/` payload into `~/.claude`, makes scripts executable, and
seeds `settings.json` / `settings.local.json` from the example files if they don't exist.

### Safe trial install

To try it without touching a real `~/.claude`:

```bash
CLAUDE_HOME="$PWD/_test-home" ./install.sh
```

Everything installs under `_test-home/` so you can inspect it, then delete it.

## 3. Configure Claude Code

Open `~/.claude/settings.json` (seeded from `settings.example.json`) and confirm:

- **`model`** — set to the strong-reasoning model you have access to.
- **Hooks** — `SessionStart` (injects the Startup Rules), `PreToolUse` (the dangerous-bash
  safety gate), `Stop` (session-feedback reminder).
- **`statusLine`** — the model/context indicator.

`settings.local.json` (seeded from `settings.local.example.json`) is your **per-machine
permission allowlist** — it pre-approves safe, common commands. It is gitignored. Add only what
you trust on this machine; keep destructive/remote/production commands OUT so they always prompt.

## 4. Customize placeholders

The template ships with placeholders. Set them once — see **[CUSTOMIZE.md](CUSTOMIZE.md)** for
the full table. The essentials:

| Placeholder | Replace with |
|---|---|
| `your-org` | your GitHub org / brand |
| `your-domain.example` | your domain |
| `your-vault` | your 1Password vault name, only if using the supported alternative |

You can use environment variables (e.g. `ORG_OWNER`, `VAULT_DIR`) or edit files directly.

## 5. Boot it (run the init prompt once)

Open Claude Code in your workspace and run the one-time initialization:

```
Read and execute ~/.claude/INIT.md
```

`INIT.md` is **read-only**. It orients the orchestrator, checks your environment, runs health
checks (`doctor.sh`, `agent-registry-check.sh`, `workspace-check.sh`), and confirms what still
needs customizing. Re-run it anytime to re-verify.

## 6. The boot sequence, every session

Three Startup Rules apply each session (the SessionStart hook reminds you):

1. **`/remote-control`** — connect remote control.
2. **Plan before executing** — the orchestrator + plan-mode for non-trivial work.
3. **Use the right workflow** — see [WORKFLOWS.md](WORKFLOWS.md).

## 7. Your first task

Just describe the task. The orchestrator classifies it, plans it, routes it, and verifies it.
For a non-trivial task it will produce a plan first. To set up a per-project workspace:

```bash
~/.claude/scripts/bootstrap-workspace.sh /path/to/your/project
```

See [WORKSPACE-STRUCTURE.md](WORKSPACE-STRUCTURE.md) for what that scaffolds.

## 8. Daily loop (optional but recommended)

```bash
~/.claude/scripts/token-check.sh --brief        # token supply
~/.claude/scripts/workspace-check.sh --scope daily   # git + hygiene
~/.claude/scripts/doctor.sh                      # health & drift
~/.claude/scripts/queue.sh stats                 # work backlog
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| Startup-rules reminder not showing | Confirm `settings.json` exists (copy from `settings.example.json`) and the `SessionStart` hook is intact. |
| "command not found" on a script | `chmod +x ~/.claude/scripts/*.sh` (the installer does this; re-run if needed). |
| Queue commands error on YAML | Install `pyyaml` (`pip install pyyaml`) or use the workspace's `.venv`. |
| Infisical injection fails | Run `infisical login`, confirm `.infisical.json`, and retry with the intended `--env=<env>`. |
| `op` / secret refs fail | For the supported alternative, install and sign in to the 1Password CLI; secrets are referenced via `op://`. |
| Want to undo the install | Restore from `~/.claude.backup-<timestamp>` created by the installer. |
