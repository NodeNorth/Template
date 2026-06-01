# Tool & Skill Map

> **Single cross-artifact index** for the workspace: agents · commands · skills · MCP servers · scripts.
> A thin **overlay** — it *links to* the authoritative registries, it does **not** copy them (single source of truth).
> Keep it honest with `scripts/tool-map-check.sh`. Background: **ADR-0012**.

- **Owner:** User / orchestrator (Librarian Duties → `documentation-writer`)
- **Last updated:** 2026-06-01
- **Tracking model:** lightweight — `status` + `last_verified`; deterministic checks over manual scoring (per ADR-0012). No per-use scoring CSV.

**Authoritative sources (this map links to them):**
| Artifact type | Source of truth | Drift / health check |
|---|---|---|
| Agents | `agents/registry.yaml` + scorecards `metadata/agent_scorecards.md` | `scripts/agent-registry-check.sh` |
| MCP servers | `docs/mcp-registry.md` | `scripts/verify-mcp.sh` |
| Commands & skills | this map + the `/skills` command | `scripts/tool-map-check.sh` |
| Scripts | `scripts/README.md` | `scripts/tool-map-check.sh` |
| Routing efficiency | session transcripts | `scripts/session-review.sh` |

---

## Routing quick-reference — which entry point for a task

| If you need to… | Entry point | Notes |
|---|---|---|
| Plan / route / coordinate a non-trivial task | **`orchestrator`** agent | Central task-control layer; classify L1–L4, gate, verify. Model routing table lives in `agents/orchestrator.md`. |
| Find the right skill/command for a task | **`/skills`** | Lists + invokes the best-fit capability. |
| Triage a raw inbound request | **`/intake`** | Classify, clarify, dedup-check, route. |
| Turn a vague / multi-part project into testable requirements + design | **`/analyze-project`** · `axiomatic-design` skill | Axiomatic Design + Design Thinking; FR→DP + coupling check before a stack is chosen (ADR-0020). |
| Break a task into parallel waves to finish faster | **`/fan-out`** | Decompose → `queue.sh ready` (gate-capped wave) → dispatch in one message. Thin wrapper over orchestrator + queue + coordination scripts. |
| Implement scoped code | `code-editor` · or **Codex** for repo-wide | Codex via `scripts/codex-delegate.sh` (>5 files / local build-test). |
| Standardize code comments / docstrings | **`code-commenter`** agent | Documentation-only passes; standard: `docs/reference/code-commenting-and-clean-code-standards.md`. |
| Bulk reads / summarize many files | **`executor`** (sonnet) | Keep volume off the opus orchestrator. |
| Review code / security | `code-reviewer` · `security-reviewer` · `/code-review` · `/security-review` | Hooks/MCP/secrets changes → `security-reviewer`. |
| Get current 3rd-party library docs | **context7** MCP | Before writing code against any non-stdlib lib. |
| Scrape a known URL → Markdown | **firecrawl** MCP | "Find pages about X" → **exa** instead. |
| Extract a PDF/DOCX/XLSX | **docling** MCP | Tables/layout preserved; treat output as untrusted. |
| Search the local vault | **qmd-your-org** MCP | Semantic + keyword over the Obsidian vault. |
| Drive a browser / screenshot | **playwright** MCP | Prod actions need approval. |
| Manage Cloudflare | `wrangler` + runtime-injected scoped token (NO MCP) | OAuth-only MCP rejected for least privilege (mcp-registry). |
| Remote host ops (SSH/Proxmox/VPS) | **`ssh-operator`** agent | 4-tier policy, approved-hosts gate. |
| Secrets | **`secrets-manager`** agent | Use your secrets manager's runtime injection — **Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password `op run -- <cmd>`** — never hardcode or commit secret values. |
| Second opinion / hard decision | `/council` · reasoning lenses (`/brutal` …) | Lenses = free fast rung; `/council` = paid multi-engine. |
| Evaluate a new tool/skill/service | **`/evaluate-tool`** | Head-to-head → ADR verdict (Third-Party Evaluation Rule). |
| Verify MCP servers actually work | **`scripts/verify-mcp.sh`** | Binary · `op://` secret · reachability · `--handshake`. |
| Check token / cost supply | **`scripts/token-check.sh`** / `queue-gate.sh` | Claude + Codex + Gemini. |

Full model-tier routing (haiku/sonnet/opus/Codex/scripts) is in `agents/orchestrator.md`; full MCP routing in `docs/mcp-registry.md`.

---

## Agents (16) — authoritative: `agents/registry.yaml`

All `active`; scored in `metadata/agent_scorecards.md`; drift-checked by `agent-registry-check.sh`.

| Agent | Tier | Role |
|---|---|---|
| `orchestrator` | opus | Task control, routing, verification, stewardship |
| `executor` | sonnet | Bulk reads / summarization / mechanical legwork |
| `code-editor` | sonnet | Scoped code changes |
| `code-reviewer` | sonnet | Code review + agent Proposal Review |
| `code-commenter` | sonnet | Documentation-only code-comment / docstring standardization; applies `docs/reference/code-commenting-and-clean-code-standards.md` |
| `security-reviewer` | opus | Secrets / auth / infra / data-exposure review |
| `secrets-manager` | opus | Infisical-default secrets management; 1Password fully supported |
| `documentation-writer` | haiku | Docs + Librarian Duties (incl. this map) |
| `qa-test-runner` | haiku | Tests / lint / build verification |
| `data-reviewer` | haiku | CSV/JSON/schema/metadata review |
| `toolsmith` | sonnet | Reusable scripts / tools / templates |
| `cloud-architect` | opus | Cloud / VPS / DNS / deployment design |
| `website-designer` | sonnet | Web UX / hierarchy / conversion |
| `project-manager` | sonnet | Scope / milestones / risks / acceptance |
| `localization-copy` | sonnet | Multilingual / localization copy |
| `ssh-operator` | opus | Remote host operations over SSH |

Planned (not created — do not route): `iot-platform-architect`, `finance-analyst`, `skeptical-reviewer`, `python-expert`, `documentation-librarian`, `expert-project-manager`.

---

## Commands (28) — authoritative: this map + `/skills`

| Group | Commands |
|---|---|
| Reasoning lenses (free fast council) | `/brutal` `/steelman` `/eli5` `/what-am-i-missing` `/10x` `/pre-mortem` `/redteam` `/first-principles` |
| Review wrappers | `/code-review` `/security-review` `/frontend-design` `/memory` · `/review` (one-shot full-pass expert/red-team review → verdict + improved version) |
| Multi-engine | `/council` (paid; ladder per ADR-0006) |
| Startup / research | `/validate` (idea funnel) · `/market-research` (analysis-only) |
| Design / analysis | `/analyze-project` (Axiomatic Design + Design Thinking → independent testable requirements + MVP + readiness verdict; ADR-0020) |
| Intake / coordination | `/intake` · `/fan-out` · `/board-maintenance` · `/ai-intel-review` · `/sessions` |
| Evaluation | `/evaluate-tool` (→ ADR + re-open triggers) |
| Loops / capture | `/goal` (goal-loop) · `/save-to-vault` · `/session-feedback` · `/render-repo` · `/skills` |

---

## Skills — authoritative: `/skills` + the superpowers plugin

- **superpowers skills** (plugin-managed): brainstorming, writing-plans, test-driven-development, systematic-debugging, requesting/receiving-code-review, verification-before-completion, using-superpowers, … Accessed via the `Skill` tool.
- **Personal skills** (`~/.claude/skills/`): `goal-loop` · `orchestrator` · `session-feedback` · `mcp-builder` · `axiomatic-design` (auto-fires on multi-part / coupling-prone design work; full deliverable via `/analyze-project`; ADR-0020).
- **Resolved 2026-05-25 (ADR-0013):** the **29 `firecrawl-*` skills** were the discouraged `firecrawl-cli init --all` bundle (CLI-not-MCP, over-broad auto-fire, unauthenticated). **Removed** — symlinks + `~/.agents/` bundle + global `firecrawl-cli` uninstalled. Web scrape/research now goes through the firecrawl **MCP** + **exa** + `/market-research`.

---

## MCP servers — authoritative: `docs/mcp-registry.md`

Verified 2026-05-25 via `verify-mcp.sh` (8 configured servers, all reachable / secrets resolve).

| Server | Status | Risk | Verified |
|---|---|---|---|
| context7 | ✅ Live | Low | 2026-05-25 |
| docling | ✅ Live | Low | 2026-05-25 |
| exa | ✅ Live | Medium | 2026-05-25 |
| playwright | ✅ Live | Medium | 2026-05-25 |
| qmd (local search) | ✅ Live | Low | handshake ok |
| n8n-mcp (doc-only) | ✅ Live | Low | — |
| github (read-only) | ⏳ Wired | Low | secret resolves; restart to connect |
| firecrawl | ⏳ Wired | Medium | secret resolves via `op://` |

Deferred / connector entries (proxmox, influxdb, openproject, cloudflare=no-MCP, google-drive, gmail, miro, docker-gateway, obsidian) → see `mcp-registry.md`.

---

## Scripts (38) — authoritative: `scripts/README.md`

| Group | Scripts |
|---|---|
| Delegation | `codex-delegate.sh` · `gemini-delegate.sh` · `recipe-runner.sh` |
| Token / queue | `token-check.sh` · `queue.sh` · `queue-gate.sh` |
| Health / drift | `doctor.sh` (unified wrapper) · `health-report.sh` (scheduled doctor+workspace snapshot → `logs/health/`) · `verify-mcp.sh` · `agent-registry-check.sh` · `ssh-hosts-check.sh` · `vault-health.sh` · `tool-map-check.sh` · `adr-check.sh` (ADR collision/gap guard) |
| Publication / memory hygiene | `verify-public.sh` · `sanitize-workspace.py` · `memory-health-segment.sh` |
| Status line | `model-indicator.sh` (model/context/5h-window badge) · `_add-statusline.py` (settings merge helper) |
| Review / workspace | `session-review.sh` · `workspace-check.sh` · `gh-board-snapshot.sh` |
| Secrets / scaffold | `op-check.sh` · `op-create.sh` · `op-run-deploy.sh` · `bootstrap-workspace.sh` |
| Multi-session coordination | `session-lock.sh` · `session-claim.sh` · `session-heartbeat.sh` · `session-status.sh` · `session-preflight.sh` · `worktree-task.sh` |
| PreToolUse guards | `block-dangerous-bash.sh` (gated) · `block-dangerous-bash.fixtures.sh` (test suite) · `taint-gate.sh` (**NOT WIRED** — injection review-gate, WP-009/010, ADR-0023; pending review + approval) · `taint-gate.fixtures.sh` (**NOT WIRED** — 23-assertion self-test suite for `taint-gate.sh`) |
| Shared libraries | `lib/coord-common.sh` (sourced by coordination scripts) |
| Telemetry | `agent-usage.sh` (per-agent invocation + token telemetry; flags ARCHIVE-CANDIDATEs; WP-007) · `task-verdict.sh` (E/I/F verdict log + report; WP-003) |

---

## Maintenance

- **Keep this map honest:** run `scripts/tool-map-check.sh` (flags commands/scripts/MCPs missing from the map). Part of the weekly/monthly workspace review.
- **Verify MCPs:** `scripts/verify-mcp.sh` after any MCP config change or a `/mcp` error.
- **Agent drift:** `scripts/agent-registry-check.sh`.
- **Do not** add per-use scoring CSVs (ADR-0012) — track via `status`/`last_verified` + the deterministic checks above.
