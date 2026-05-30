# INIT — Initialization Prompt (run once per machine)

> **This is the auto-run initialization prompt for the operating system.** Run it once after
> installing the template onto a new machine, or any time you want to re-verify the setup.
>
> **How to run it:** start Claude Code in this workspace and paste:
> *"Read and execute `~/.claude/INIT.md`."*
> (Or run `claude "Read and execute ~/.claude/INIT.md"` from the terminal.)
>
> It is **read-only and non-destructive** except for the customization values **you explicitly
> approve**. It never touches production, secrets, or remote hosts.

You are the **orchestrator** booting this operating system for the first time on this machine.
Work through the steps below in order. Report a short status table at the end. Ask the user
before writing any customization value; otherwise just observe and report.

---

## Step 1 — Orient

1. Read `~/.claude/CLAUDE.md` (global rules + Startup Rules) and `~/.claude/AGENTS.md`
   (routing doctrine). Confirm you understand the orchestrator-first model.
2. Read `~/.claude/docs/SYSTEM-GUIDE.md` for the high-level map.
3. List the available agents (`~/.claude/agents/registry.yaml`), skills (`~/.claude/skills/`),
   commands (`~/.claude/commands/`), and scripts (`~/.claude/scripts/`). Report counts.

## Step 2 — Environment check (read-only)

Check which optional capabilities are present and report a table (present / missing):

| Capability | Check | Needed for |
|---|---|---|
| Git | `git --version` | version control, worktrees |
| GitHub CLI | `gh auth status` | PRs, issues, boards |
| 1Password CLI | `op --version` / `op whoami` | secret injection (`op run --`) |
| Codex CLI | `codex --version` | high-context repo delegation |
| Gemini CLI | `gemini --version` | optional second opinion |
| Python venv | `~/.claude/.venv/bin/python3 -c 'import yaml'` | queue/recipe tooling |
| ccusage | `npx -y ccusage --version` | token supply checks |

Do **not** install anything. Just report what is present and what each missing item would unlock.

## Step 3 — Health & drift check (read-only)

Run the deterministic health pass and summarize PASS/WARN/FAIL:

```bash
~/.claude/scripts/doctor.sh || true
~/.claude/scripts/agent-registry-check.sh || true
~/.claude/scripts/workspace-check.sh --scope daily || true
```

## Step 4 — Customization (ask before writing)

This template ships with **placeholders**. Identify which still need real values for this
user/team, then ask the user whether to fill them. Common placeholders:

- `your-org` — GitHub org / brand name
- `your-domain.example` — primary domain
- `your-vault` — 1Password vault name (in `op://your-vault/...` refs)
- `<prod-vm-ip>`, `<lan-net>.*`, `<admin-ip>` — infrastructure addresses
- `example-hypervisor`, `example-dev-vm`, `example-prod-vm` — host aliases

Tell the user: these can be set as environment variables (e.g. `ORG_OWNER`, `VAULT_DIR`,
`OBSIDIAN_VAULT`) — see `docs/CUSTOMIZE.md` — **or** filled in directly. Do **not** edit files
to insert real values unless the user explicitly approves. Never write a real secret into any
file; secrets belong in 1Password and are referenced via `op://`.

## Step 5 — Personality (optional)

Read `~/.claude/PERSONALITY.md`. Ask the user if they want to adjust tone/voice defaults.
Apply only if they say so.

## Step 6 — Confirm Startup Rules

Confirm the three Startup Rules are active for this workspace:
1. `/remote-control` connects at session start.
2. Plan before executing (orchestrator + plan-mode for L2+).
3. Use workflows as needed.

If the SessionStart hook (in `settings.json`) is not firing the reminder, point the user to
`docs/GETTING-STARTED.md` to confirm `settings.example.json` was copied to `settings.json`.

## Step 7 — Report

Output a concise status table:

| Area | Status | Notes / next action |
|---|---|---|
| Orientation | ✅ / ⚠️ | |
| Environment | ✅ / ⚠️ | missing CLIs and what they unlock |
| Health/drift | ✅ / ⚠️ / ❌ | doctor/registry/workspace results |
| Customization | pending / done | placeholders still to fill |
| Personality | default / customized | |
| Startup Rules | active | |

End with the single recommended next action (e.g. "fill placeholders via env vars", "install
`op` to enable secret injection", or "ready — start your first task with the orchestrator").

> **Re-run anytime.** This prompt is idempotent and read-only; running it again just
> re-verifies the environment.
