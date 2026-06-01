# AGENTS

The agent roster, model-tier philosophy, delegation tiers, and how to extend the system.

This is the human-facing companion to `claude/AGENTS.md` (doctrine) and `claude/agents/registry.yaml` (the authoritative index).

Cross-references: [WORKFLOWS.md](WORKFLOWS.md) | [SCRIPTS.md](SCRIPTS.md) | ARCHITECTURE.md | CUSTOMIZE.md

---

## Agent Roster

Sourced from `claude/agents/registry.yaml`. 16 active agents across five model tiers.

| Agent | Model | When to call | When NOT to call |
|-------|-------|-------------|-----------------|
| `orchestrator` | opus | Any L2+ task; multi-step or multi-file work; ambiguous or risky work | Single-line trivial edits; pure factual questions |
| `executor` | sonnet | Orchestrator-scoped bulk reads, summarization, context-gathering, running/collating scripts, routine mechanical edits | Ambiguous scope; architecture/security/prod decisions; code edits requiring logic understanding; live remote ops |
| `code-editor` | sonnet | Scope is clear and reviewed; edit affects a known set of files | Ambiguous scope; repo-wide changes (use Codex instead) |
| `code-reviewer` | sonnet | Diff review; implementation quality check; Proposal Review for new/updated agents | Author-only style review |
| `code-commenter` | sonnet | Documentation-only code-comment/docstring standardization; documentation-vs-code review; handover readiness | Logic, behavior, formatting, correctness review, security judgment, workspace prose docs |
| `security-reviewer` | opus | L4 / High / Critical-risk tasks; credential / auth / permissions changes; production-touching changes | Low-risk reversible changes |
| `secrets-manager` | opus | Infisical-default secret records/runtime injection; full 1Password support; autonomous non-prod provisioning | Tasks that don't touch secrets; creating/rotating production credentials without prior approval |
| `documentation-writer` | haiku | README, MkDocs, Obsidian notes, changelogs, runbooks, ADRs; registry/scorecard formatting; doc index curation | Code review or implementation |
| `qa-test-runner` | haiku | Verification phase of any L2+ task; lint/format/build checks; metadata validation | Architectural decisions |
| `data-reviewer` | haiku | Data quality checks; schema validation; duplicate/integrity checks; CSV/JSON/log ingestion | Code or doc review |
| `toolsmith` | sonnet | Validation/extraction/automation scripts; registry updates; command wrappers; template creation | One-shot edits |
| `cloud-architect` | opus | Cloud/infra design or review; deployment topology decisions; networking/DNS/Cloudflare work | Application-level coding |
| `website-designer` | sonnet | Website design review or improvement; landing pages, CTAs, visual hierarchy | Backend or infra work |
| `project-manager` | sonnet | Multi-session work; WBS/30-60-90 planning; risk register/dependency mapping | Single-session L1/L2 work |
| `localization-copy` | sonnet | Copy review or translation into any target language; bilingual alignment check; terminology consistency | Content that needs no localization |
| `ssh-operator` | opus | Live remote command execution on an approved host; diagnostics or maintenance on a running VPS/VM; editing remote config files on a live host | Topology design without touching a live host (use `cloud-architect`); credential lifecycle (use `secrets-manager`); security posture audit (use `security-reviewer`) |

---

## Model-Tier Philosophy

**Cheapest capable route** — not cheapest possible route. Downshift because a cheaper tier is the right tool, not to save tokens.

| Tier | Use for |
|------|---------|
| **scripts** | Deterministic checks: lint, format, tests, secret scans, validation |
| **haiku** | Classification, metadata, summaries, bulk-read collation |
| **sonnet** | Implementation, normal coding, documentation, mechanical edits |
| **opus** | Judgment work: architecture, security, production, financial, ambiguous/planning/synthesis |
| **Codex** | Large repo context, many files, repo-wide refactor, local execution |
| **Gemini** | Google ecosystem, second opinions, exploratory work, extra-large context reads |

The question to ask before calling a model: "Could a script do this? Is this bulk/mechanical work for `executor@sonnet` or Codex? Is this judgment work that needs opus?"

---

## Delegation Tiers

```
T0 — orchestrator (opus)         Control layer; routing; verification gate
T1 — specialists (sonnet/opus)   code-editor, code-reviewer, security-reviewer,
                                  secrets-manager, cloud-architect, ssh-operator
T1 — support (haiku)             documentation-writer, qa-test-runner, data-reviewer
T2 — bulk work (sonnet)          executor, toolsmith, project-manager, website-designer,
                                  localization-copy
T3 — scripts                     Deterministic, no-model checks
     Codex                        High-context repo work, local execution
     Gemini                       Optional support, second opinions
```

### The model-pin rule

Every agent declared in the registry has a baked-in model tier. A subagent dispatched by the orchestrator **cannot silently inherit the orchestrator's model** (opus). The model tier must be explicitly pinned in the agent profile so bulk sonnet/haiku work doesn't run on opus by accident.

When fanning out a wave of WPs, each WP declares its `--tier` in the queue. The orchestrator dispatches each WP at its declared tier, not its own.

---

## Three-Engine Model (Claude / Codex / Gemini)

| Engine | Primary role |
|--------|-------------|
| **Claude** | Central orchestrator; planning; critique; final synthesis; operational interface |
| **Codex** | High-context repo inspection; implementation; testing; refactoring; local execution |
| **Gemini** | Optional support — Google ecosystem, second opinions, terminal/IDE assistant |

Claude is always the final decision layer. Codex and Gemini return results to the orchestrator for review. Neither closes tasks directly.

For high-stakes calls (architecture, security, irreversible decisions) where model diversity helps, use the `/council` command — independent takes from Claude + Codex + Gemini, then a Claude-chaired synthesis.

---

## How to Add a New Agent

### 1. Check whether you need a new agent at all

Before creating one, answer the 9 decision questions in `claude/docs/agent-system-evolution.md`. Prefer updating an existing agent, creating a reusable script, or writing a process document. New agents require a score of **4 or more out of 10** on the criteria gate defined in that file.

### 2. Write the agent profile

Create `claude/agents/<name>.md`. Required sections: purpose, when to call, when not to call, responsibilities, inputs, outputs, restrictions, verification method, model/tool routing, integration with other agents.

### 3. Register the agent

Add an entry to `claude/agents/registry.yaml`:

```yaml
- name: my-agent
  profile: ~/.claude/agents/my-agent.md
  model: sonnet          # haiku | sonnet | opus
  color: cyan
  status: active
  role: "One-line role description"
  when_to_call:
    - "Condition A"
  when_not_to_call:
    - "Condition B"
  integrates_with: [orchestrator, ...]
  owner: user
  created: YYYY-MM-DD
  last_reviewed: YYYY-MM-DD
  review_cadence_days: 30
  scorecard_ref: ~/.claude/metadata/agent_scorecards.md#my-agent
```

### 4. Add a scorecard entry

Add a row in `~/.claude/metadata/agent_scorecards.md`. This is required for `agent-registry-check.sh` and `agent-usage.sh` to pass cleanly.

### 5. Run verification

```bash
bash scripts/agent-registry-check.sh
bash scripts/doctor.sh
```

### 6. Proposal Review for major agents

For significant new agents, call `code-reviewer` in Proposal Review mode before accepting. The review checks the 4-of-10 gate, blocking revisions, and integration correctness.

See `claude/docs/agent-system-evolution.md` for the full lifecycle, decision matrix, and criteria gate.

---

## Project-Level Agent Overrides

Each bootstrapped workspace includes `agents/registry.yaml` (see [WORKSPACE-STRUCTURE.md](WORKSPACE-STRUCTURE.md)). This file inherits all user-level agents and only needs entries when the project genuinely overrides or extends an agent for project-specific needs.

```yaml
# agents/registry.yaml (project-level)
schema_version: 1
inherits: ~/.claude/agents/registry.yaml

agents: []   # add project-specific overrides here only
```

Keep overrides minimal. Global improvements belong in `claude/agents/`, not in project-level files.
