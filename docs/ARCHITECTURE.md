# Architecture

How the operating system is put together and why. For a hands-on start, see
[GETTING-STARTED.md](GETTING-STARTED.md); for the agent roster, [AGENTS.md](AGENTS.md).

## The core idea

One model improvising everything is expensive and error-prone. This system instead makes
**Claude the orchestrator**: a central coordinator that, for every non-trivial task,

1. **classifies** it — complexity (L1–L4) and risk (Low/Medium/High/Critical),
2. **plans** it — goal, steps, verification, and (for L2+) a work-package breakdown,
3. **routes** it — to the cheapest *capable* model or the right specialist agent,
4. **tracks** it — a task ledger / queue, with dependencies and status,
5. **verifies** it — a check must pass before anything is "done",
6. **closes** it — merges results, updates docs/registries, captures learnings.

Everything else in the repo exists to support that loop.

## Layers

```
        ┌─────────────────────────────────────────────────────────┐
        │  ORCHESTRATOR (opus)  — classify · plan · route · verify  │
        └───────────────┬─────────────────────────────┬───────────┘
                        │ delegates                    │ runs
        ┌───────────────▼───────────┐     ┌────────────▼───────────┐
        │  SPECIALIST AGENTS         │     │  DETERMINISTIC SCRIPTS  │
        │  (sonnet / opus per role)  │     │  queue · gating · locks │
        │  code · review · security  │     │  health · delegation    │
        │  secrets · docs · QA · …    │     │  safety hooks           │
        └───────────────┬───────────┘     └────────────┬───────────┘
                        │ high-context repo work        │ separate API spend
        ┌───────────────▼───────────┐     ┌────────────▼───────────┐
        │  CODEX (high context)      │     │  GEMINI (optional 2nd   │
        │  repo-wide · local exec    │     │  opinion · large reads) │
        └────────────────────────────┘     └─────────────────────────┘
```

### 1. Orchestrator
The brain. Defined by `claude/CLAUDE.md` (global rules + Startup Rules) and
`claude/agents/orchestrator.md` (the full doctrine: classification, routing tables, queue,
waves, verification, stewardship). Runs on the strongest reasoning model.

### 2. Specialist agents
15 focused agents (see [AGENTS.md](AGENTS.md)), each with a profile and a registry entry.
Most run on a balanced model (sonnet); security/architecture/secrets/remote-ops roles run on
the strong model. The orchestrator delegates scoped work to them and reviews the output.

### 3. Deterministic scripts
The non-AI backbone (see [SCRIPTS.md](SCRIPTS.md)): the task queue and token gate, multi-session
locks, health/drift checks, the Codex/Gemini delegation wrappers, and the safety hooks. Scripts
are preferred over a model wherever the work is deterministic — they're cheaper and reliable.

### 4. Codex & Gemini
Codex is the **high-context worker** for repo-wide / many-file / local-execution tasks. Gemini
is an **optional** second opinion and large-context reader. Both are separate API spend and
return their output to the orchestrator for review — they never close a task themselves.

## Model routing (cheapest capable route)

| Tier | Use for |
|---|---|
| `script` | Deterministic checks: lint, tests, scans, validation. |
| `haiku` | Classification, metadata, summaries, simple reviews. |
| `sonnet` | Normal coding, docs, reusable tooling, **bulk mechanical legwork** (the `executor`). |
| `codex` | Large repo context, repo-wide refactors, local build/test. |
| `opus` | Judgment: architecture, security, ambiguity, planning, synthesis. |

The rule is **cheapest *capable*** — downshift because a cheaper tier is the right tool, not to
cut corners on judgment. A **model-pin rule** keeps bulk work off the expensive tier:
sub-delegations must be pinned to their intended model (the `executor` is sonnet-pinned).

## Safety model

- **PreToolUse hook** (`scripts/block-dangerous-bash.sh`) blocks destructive shell patterns
  (`rm -rf /`, `mkfs`, `dd`, fork bombs) before they run.
- **Secrets** use your secrets manager's runtime injection — **Infisical
  `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password
  `op run -- <cmd>`** — never hardcode or commit secret values.
- **Gated actions** — production deploys, DNS, credential changes, deletions, remote host ops —
  require explicit approval, a rollback plan, and verification. Remote execution is funneled
  through the `ssh-operator` agent against an approved-hosts allowlist.
- **Trust model** — only reviewed, verified, committed content is trusted. Inbox/drafts/AI
  output are untrusted until classified (see [WORKSPACE-STRUCTURE.md](WORKSPACE-STRUCTURE.md)).

## Coordination

- **Task queue** (`queue.yaml` + `queue.sh`) persists work packages across sessions; the
  **token gate** (`queue-gate.sh`) admits work only when supply allows its model tier.
- **Waves** — dependency-free work packages fan out in parallel, capped by the gate state.
- **Multi-session coordination** — file/system locks, WP claims, heartbeats, and a pre-edit
  preflight let several live sessions share one workspace without colliding. One task = one
  git worktree.

## Self-evolution

The system has doctrine for improving itself (`claude/docs/agent-system-evolution.md`): a gate
that decides whether a need becomes a new agent, a script, a command, a process, or just a doc —
so complexity is only added when it earns its place. Decisions are recorded as ADRs
(`claude/docs/decisions/`, template at `ADR-TEMPLATE.md`).

## What gets installed vs. what doesn't

`install.sh` copies the `claude/` payload to `~/.claude`. Live runtime state (sessions, caches,
worktrees, the populated queue, real machine config, secrets) is **gitignored** and never part
of the template — see the repo `.gitignore` and [CUSTOMIZE.md](CUSTOMIZE.md).
