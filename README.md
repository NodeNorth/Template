# Claude Operating System — Workspace Template

A complete, sanitized, brand-agnostic **operating system for Claude Code**: agents, skills,
slash commands, scripts, workflows, rules, documentation, and a standard workspace structure —
plus a **one-time initialization prompt** that boots the system on a new machine.

Clone it, install it into `~/.claude`, customize a handful of placeholders, run the init
prompt once, and you have a coordinated multi-agent workspace with safety gates, token-aware
model routing, multi-session coordination, and a per-project scaffold.

> This is a **template**. It ships with placeholders (`your-org`, `your-domain.example`,
> `your-vault`) and **no secrets, no personal data, and no real infrastructure**. Make it
> yours via `docs/CUSTOMIZE.md`.

---

## What this is

It is not a single prompt or a config file — it is a **system** built around one idea:

> **Claude is the orchestrator.** A central coordinator classifies each task, routes it to the
> cheapest *capable* model or specialist agent, runs the right workflow, verifies the result,
> and keeps the workspace organized — instead of one model improvising everything.

| Layer | What it gives you |
|---|---|
| **Orchestrator** | Task control: classify complexity/risk, plan, route, track, verify, close. |
| **16 specialist agents** | Code, review, code comments, security, secrets, docs, QA, data, tooling, cloud, web, PM, localization, remote ops, bulk execution. |
| **5 skills + 28 commands** | Reusable workflows (goal-loop, axiomatic design, MCP building) and slash commands (`/review`, `/council`, `/fan-out`, `/intake`, `/redteam`, …). |
| **35+ scripts** | Deterministic glue: task queue, token gating, multi-session locks, Codex/Gemini delegation, health/drift checks, a dangerous-command safety hook. |
| **Startup Rules + INIT** | A boot sequence: connect remote control, plan before executing, use the right workflow — and a one-time initialization prompt. |
| **Workspace scaffold** | A standard per-project structure (`_inbox/`, `_working/`, `data/`, `docs/`, `metadata/`) via `bootstrap-workspace.sh`. |
| **Personality** | A customizable voice/tone file. |

---

## Quickstart

```bash
# 1. Clone
git clone https://github.com/NodeNorth/Template.git claude-os
cd claude-os

# 2. (Optional) dry-run the installer to see what it would do
./install.sh --dry-run

# 3. Install into ~/.claude (backs up any existing install)
./install.sh

# 4. Customize placeholders — see docs/CUSTOMIZE.md
#    (your-org, your-domain.example, your-vault, host aliases, IPs)

# 5. Boot it: open Claude Code in your workspace and run the init prompt once
#    "Read and execute ~/.claude/INIT.md"
```

Then read **`docs/GETTING-STARTED.md`**.

### Try it without touching your real `~/.claude`

```bash
CLAUDE_HOME="$PWD/_test-home" ./install.sh   # installs into a throwaway dir
```

---

## The boot sequence

Every session starts with three **Startup Rules** (injected automatically by a SessionStart
hook, defined in `claude/CLAUDE.md`):

1. **Connect remote control** — `/remote-control` (control the session from the Claude Code
   web/mobile client; no effect on safety gates).
2. **Plan before executing** — call the orchestrator; use plan-mode for non-trivial work.
3. **Use workflows as needed** — task queue, goal-loop, multi-session coordination, delegation,
   verification gates.

On a new machine you run **`INIT.md`** once — a read-only prompt that orients the orchestrator,
checks your environment (Git, `gh`, Infisical, `op`, Codex, Gemini), runs health checks, and confirms
customization.

---

## Repository layout

```
.
├── README.md              ← you are here
├── LICENSE                ← MIT
├── CONTRIBUTING.md        ← keep it sanitized
├── CHANGELOG.md
├── install.sh             ← copy claude/ → ~/.claude (backup + dry-run)
├── docs/                  ← human-facing guide (not installed)
│   ├── ARCHITECTURE.md
│   ├── GETTING-STARTED.md
│   ├── CUSTOMIZE.md
│   ├── WORKFLOWS.md
│   ├── SCRIPTS.md
│   ├── AGENTS.md
│   └── WORKSPACE-STRUCTURE.md
└── claude/                ← THE PAYLOAD → installs to ~/.claude
    ├── CLAUDE.md          ← global rules + Startup Rules
    ├── AGENTS.md          ← routing doctrine
    ├── GEMINI.md
    ├── INIT.md            ← one-time initialization prompt
    ├── PERSONALITY.md     ← customizable voice/tone
    ├── settings.example.json
    ├── settings.local.example.json
    ├── agents/            ← 16 specialist agents + registry
    ├── skills/            ← reusable workflows
    ├── commands/          ← 28 slash commands
    ├── scripts/           ← deterministic tooling + safety hooks
    ├── docs/              ← doctrine, runbooks, ADRs (template)
    ├── metadata/          ← scorecard/governance skeletons
    ├── queue/             ← empty work-package queue + recipes example
    ├── recipes/           ← delegation brief library
    └── templates/         ← per-project workspace scaffold, collab artifacts + more
```

---

## Design principles

- **Cheapest capable route.** Deterministic checks → scripts; bulk mechanical work → a
  sonnet-pinned executor; repo-wide work → Codex; judgment → the strongest model. Don't pay for
  reasoning where a script will do.
- **Safety is gated, not assumed.** A PreToolUse hook blocks dangerous shell commands. Use your
  secrets manager's runtime injection — **Infisical `infisical run --env=<env> -- <cmd>`
  (recommended default)** or **1Password `op run -- <cmd>`** — never hardcode or commit secret
  values. Production / remote / destructive actions require explicit approval.
- **Everything is verifiable.** No task is "done" until a check passes or the failure is
  reported. Reusable scripts beat re-reasoning.
- **The system improves itself.** Documented doctrine for adding agents, tools, and processes —
  with a gate so complexity is justified.

---

## Requirements

- [Claude Code](https://claude.com/claude-code) (the CLI).
- Optional but recommended: `git`, [`gh`](https://cli.github.com/), the
  Infisical CLI (recommended default secrets backend),
  [1Password CLI](https://developer.1password.com/docs/cli/) (`op`, supported alternative), the
  Codex CLI, the Gemini CLI, and Python 3 with `pyyaml` (for the queue tooling). The init prompt
  reports what's present and what each missing piece unlocks.

## License

MIT — see [LICENSE](LICENSE). Contributions welcome; read [CONTRIBUTING.md](CONTRIBUTING.md)
first (the #1 rule: **keep it sanitized**).
