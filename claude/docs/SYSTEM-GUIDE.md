# Claude Orchestration System — Executive Summary & Quick Reference

> your-org · Workspace `~/.claude` · Plan: Claude Max 20x · 2026-05-25
> Styled PDF: [`your-org-Claude-System-Guide.pdf`](your-org-Claude-System-Guide.pdf) ·
> Source: [`system-guide.html`](system-guide.html) (regenerate the PDF with Chrome headless `--print-to-pdf`, see bottom).

---

## Executive Summary

A multi-engine AI operations workspace in which **Claude is the central orchestrator and decision-maker**, **Codex** is the high-context code/repo worker, **Gemini** is an optional second opinion, and **deterministic scripts** are the validation layer. Work is decomposed, routed to the cheapest *capable* engine, verified, and recorded.

**At a glance:** 15 specialist agents · 3 engines + scripts · 26 validation scripts · 14 decision records.

| Capability | How it works | Business value |
|---|---|---|
| **Smart routing** | Tasks classified (complexity L1–L4, risk) → cheapest capable tier: scripts for checks, haiku/sonnet for volume, opus for judgment, Codex for repo work. | Quality where it matters; cost discipline on a fixed subscription. |
| **Specialist agents** | 15 role-scoped sub-agents invoked on demand. | Expert handling per domain; parallel throughput. |
| **Token-gated queue** | Work waits for an affordable token window; cross-engine failover when an engine is exhausted. | No stalled or blown-budget runs; resilient delivery. |
| **Governance** | Registry + scorecards; new agents pass a 4-of-10 gate; decisions logged as ADRs; a drift-checker enforces consistency. | Auditable, controlled growth — no sprawl. |
| **Safety rails** | Secrets use runtime injection; destructive/production actions need explicit approval; verification before "done". | Protects production, credentials, client data. |
| **Memory** | Three tiers: operational config (`~/.claude`), native session memory, Obsidian knowledge vault with local search. | Continuity across sessions; one source of truth per fact. |

**Operating principle:** *Reasoning is for judgment. Tools are for evidence. Scripts are for repeatable checks. Subagents are for specialist work. The orchestrator is for coordination.* On Max 20x, default to **opus + max thinking for judgment**; push bulk/mechanical volume to sonnet/Codex/scripts because they are the right tool, not merely the cheap one.

**Current posture (2026-05-25):** git-tracked (remote `your-org/claude-workspace`); vault is a separate local repo. All engines live — Codex `gpt-5.5` v0.132, optional Gemini v0.43, configured secrets-backend CLI, local qmd search. Health checks passing.

---

## Quick Reference

### Engines — when to use which
| Engine | Use for |
|---|---|
| **Claude** (opus) | Planning, architecture, security, ambiguity, synthesis, final verification gate. |
| **Claude** (sonnet/haiku) | Implementation, bulk reads, classification, docs, validation. |
| **Codex** (gpt-5.5) | >5 files, repo-wide refactor, local build/test, large-context reads. |
| **Gemini** | Second opinions, Google ecosystem, extra large-context reads. |
| **Scripts** | Deterministic checks — lint, tests, secret scans, validation. |

### Model tiers
`haiku` → classification/metadata/summaries · `sonnet` → coding/docs/bulk (`executor`) · `opus` → judgment (architecture, security, planning, high risk) · `codex` → high-context repo execution.

### Token states
| State | Routing |
|---|---|
| **Green** | Normal — opus for judgment, actively prefer Codex for repo work; keep Gemini opt-in. |
| **Yellow** | Keep opus for judgment; push volume to sonnet/Codex/scripts. |
| **Red** | Opus only at decision points; defer heavy work; notify user. |

### The 15 agents
| Agent | Model | Use for |
|---|---|---|
| orchestrator | opus | Task control, routing, verification, stewardship |
| executor | sonnet | Bulk reads, summarization, mechanical edits (keeps volume off opus) |
| code-editor | sonnet | Scoped code changes, refactors, config |
| code-reviewer | sonnet | Correctness/security review; agent-proposal review |
| security-reviewer | opus | Secrets, auth, infra, data-exposure review |
| secrets-manager | opus | Infisical-default secrets management; 1Password supported |
| documentation-writer | haiku | Docs, registry/scorecard upkeep, stale-doc pruning |
| qa-test-runner | haiku | Tests, lint, build checks, validation |
| data-reviewer | haiku | CSV/JSON/schema/metadata quality |
| toolsmith | sonnet | Reusable scripts, tools, automation (Python) |
| cloud-architect | opus | Cloud/VPS/DNS/Caddy/Docker architecture |
| website-designer | sonnet | UX, hierarchy, branding, conversion |
| project-manager | sonnet | Scope, milestones, risks, acceptance criteria |
| localization-copy | sonnet | Multilingual / localization copy, translation, terminology consistency |
| ssh-operator | opus | Live remote host ops — diagnostics, controlled maintenance |

### Key scripts (`~/.claude/scripts/`)
`workspace-check.sh` (daily git/structure) · `token-check.sh` (supply across engines) · `agent-registry-check.sh` (drift) · `queue.sh`/`queue-gate.sh` (token-gated queue) · `codex-delegate.sh` & `gemini-delegate.sh` (delegation, brief on stdin) · `session-review.sh` (routing efficiency) · `vault-health.sh` (vault/qmd) · `op-check.sh`/`op-run-deploy.sh` (1Password) · `recipe-runner.sh`, `bootstrap-workspace.sh`, `ssh-hosts-check.sh` · `session-lock.sh`, `session-claim.sh`, `session-heartbeat.sh`, `session-status.sh`, `session-preflight.sh`, `worktree-task.sh` (multi-session coordination) · `block-dangerous-bash.sh` (PreToolUse guard, gated).

### Commands & skills
`/session-feedback` (save learnings) · `/save-to-vault` (capture session) · `/goal` (goal-function loop). Skills: `goal-loop`, `orchestrator`, `session-feedback`.

### Entry points
`README.md` (index) · `CLAUDE.md` (global instructions) · `agents/registry.yaml` (roster) · `docs/agent-system-evolution.md` (how to add agents) · `metadata/agent_scorecards.md`.

### Approval-required actions (never auto-run)
Deleting files · overwriting folders · production deploys · DNS changes · auth changes · DB migrations · credential changes · payments · external messages · trades. → Produce plan + risk + rollback + verification, then request approval. Use your secrets manager's runtime injection — **Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password `op run -- <cmd>`** — never hardcode or commit secret values.

---

### Regenerate the PDF
```bash
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  --headless=new --disable-gpu --no-sandbox --no-pdf-header-footer \
  --user-data-dir="$(mktemp -d)" \
  --print-to-pdf="$HOME/.claude/docs/your-org-Claude-System-Guide.pdf" \
  "file://$HOME/.claude/docs/system-guide.html"
```
