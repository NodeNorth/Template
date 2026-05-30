# Agent System Evolution

**Canonical doctrine** for how the workspace agent system evolves over time.

All shorter references (in `CLAUDE.md`, `AGENTS.md`, `orchestrator.md`, project templates) point here. **This file is the single source of truth** — resist copy-pasting templates or decision rules elsewhere.

---

## Purpose

Define when the orchestrator should:

1. **Update an existing agent** — capability fits a current role.
2. **Create a new agent** — capability is clearly distinct, repeated, and valuable enough to justify a separate profile.
3. **Create a reusable script or tool** — work is deterministic.
4. **Create a workflow/process** — work is a repeated multi-step sequence.
5. **Document for later** — need is real but not yet urgent.
6. **Do nothing** — the existing system already covers it.

Goal: keep the agent system useful, efficient, maintainable, and verifiable — **without sprawl**.

---

## Core Statement — Agent Evolution Rule

The orchestrator is responsible for continuously improving the workspace agent system. When new work reveals a missing capability, repeated workflow, unclear responsibility, or specialist need, the orchestrator must decide whether to update an existing agent, create a new one, create a script/tool, create a process, or defer.

**New agents should only be created when they add clear value, reduce complexity, improve quality, improve safety, or make repeated work easier to manage.**

The system should evolve **deliberately**. Avoid agent sprawl. Prefer the simplest structure that gives clear responsibility, better quality, stronger verification, lower risk, or improved efficiency.

---

## Decision Rule — 9 Questions Before Creating a New Agent

Before creating a new agent, the orchestrator must answer:

1. Does this capability already belong to an existing agent?
2. Is this need repeated or likely to recur?
3. Is the role clearly different from existing agents?
4. Would a script, checklist, template, or reusable tool be better?
5. Would adding this to an existing agent make that agent too broad?
6. Does the new agent improve quality, safety, speed, or clarity?
7. Can the new agent have clear inputs, outputs, and ownership?
8. Can its performance be verified?
9. Will this reduce confusion or create more coordination overhead?

If the honest answers don't justify a new agent, **don't create one**.

---

## When to Update an Existing Agent

Update an existing agent when:

- The new capability is closely related to the agent's current role.
- The agent already owns the relevant work area.
- The update is a checklist, rule, output format, or additional responsibility.
- Creating a separate agent would be unnecessary overhead.
- The work is not frequent enough to justify a dedicated agent.

### Examples

| New Need | Better Action |
|---|---|
| Python scripts need stronger error handling | Update `toolsmith` |
| `documentation-writer` needs to curate registries and prune stale docs | Update `documentation-writer` (Librarian Duties) |
| Orchestrator needs periodic checks | Update `orchestrator` |
| Code review needs to challenge new-agent proposals against the 4-of-10 gate | Update `code-reviewer` (Proposal Review mode) |
| `project-manager` needs dependency mapping | Update `project-manager` |
| `security-reviewer` needs MCP permission checks | Update `security-reviewer` |

---

## When to Create a New Agent

Create a new agent when:

- The role is clearly distinct.
- The capability will be reused often.
- The work requires specialist judgment.
- The task type has its own methods, outputs, and risks.
- Existing agents would become too broad if expanded.
- The role improves routing clarity.
- The role supports important future development.
- The agent can have clear verification criteria.

### Examples (illustrative — not commitments to create)

| New Need | Possible Action |
|---|---|
| Statistical analysis, time-series, forecasting | Could justify `statistics-data-science-expert` |
| High-level integration and automation architecture | Could justify `high-level-systems-architect` |
| Industrial HMI, SCADA, Node-RED Dashboard design | Could justify `ui-hmi-scada-designer` |
| Adaptive Python tooling, packaging, async, typing | Could justify `python-expert` (today: `toolsmith`) |
| Dedicated critical-challenge and factual review | Could justify `skeptical-reviewer` (today: `code-reviewer` in Proposal Review mode) |

None of these are created until they pass the 4-of-10 criteria gate below and a real recurring need is documented.

---

## When to Create a Script or Tool Instead of an Agent

Create a reusable script or tool when:

- The work is deterministic.
- The task can be checked automatically.
- The task is repeated often.
- The task involves parsing, validation, conversion, checking, or reporting.
- Human judgment is not the main requirement.
- A command can produce reliable evidence.

### Examples

| Need | Better as |
|---|---|
| Check for missing metadata fields | Python script |
| Detect likely secrets before commit | Python/Bash script |
| Validate JSON/YAML schema | Python script |
| Generate changed files summary | Python script |
| Check broken links | Script or CI job |
| Run test suite | Script / command |
| Check that every `~/.claude/agents/*.md` has a registry entry | Script (`agent-registry-check.sh`) |

---

## When to Create a Process Instead of an Agent

Create a process or workflow when:

- The same sequence of actions repeats.
- Multiple agents or tools are involved.
- Approval, review, and verification steps are needed.
- The work should be documented as a standard operating procedure.
- The process involves triggers, states, and outputs.

### Examples

| Need | Better as |
|---|---|
| File ingestion workflow | Process + scripts + agents |
| Weekly workspace health check | Scheduled process |
| Release preparation | Process + project-manager + qa-test-runner |
| MCP permission review | Security process |
| Documentation publishing | Process + documentation-writer |

---

## Artifact-Type Rule — Script / Command / Skill / Hook / MCP / Process / Agent

The doctrine above answers "agent vs script vs process." This section adds the **skill vs command** axis (previously only de-facto) and the **hook / MCP integration** types. Together they cover every artifact the workspace can grow.

**Pick the LEAST powerful type that fits.** Ordered by escalating commitment and blast radius:

| Type | Trigger model | Use when | Cost of getting it wrong |
|---|---|---|---|
| **Script** | You run it | Deterministic, checkable, no judgment | Low — easy to delete |
| **Command** (`/x <arg>`) | You invoke it deliberately, on demand | A repeatable lens or procedure you *choose* to apply to an explicit target; judgment required but you decide when | Low — inert until called |
| **Skill** (`skills/*.md`) | Auto-fires by `description` match | A capability that SHOULD interrupt and apply itself whenever its condition is met, without being asked | **High** — fires unpredictably; pollutes unrelated tasks |
| **Hook** (`hooks/*.sh` + `settings.json`) | Fires on a lifecycle event (PreToolUse / PostToolUse / Stop) | Deterministic safety/automation that must run on *every* matching event | **High** — can block or auto-run tools; misconfiguration can deadlock a session |
| **MCP integration** (`.mcp.json` / `~/.claude.json`) | Exposed as tools the model may call | An external tool/data bridge worth giving the model standing access to | **High** — standing capability + external surface; prod exposure is dangerous |
| **Process** (`docs/runbooks/*`) | Followed as an SOP | A repeated multi-step sequence across agents/tools with approval/verification states | Low |
| **Agent** (`agents/*.md`) | Routed to by the orchestrator | A distinct reusable specialist role | **Highest** — sprawl, routing ambiguity, scorecard upkeep; must pass the 4-of-10 gate |

### The skill-vs-command discriminator (formalized)

A capability becomes a **skill** ONLY if BOTH hold:

1. It is *wrong* for the model to skip it when its condition is met (it must auto-interrupt), AND
2. Its trigger condition can be written tightly enough that it fires on the right tasks and stays silent on everything else.

If you would *choose* when to apply it → **command**. If you cannot write a trigger that won't misfire → **command** (or process). Auto-triggering is a liability budget: every skill widens the surface that fires on unrelated work.

**Default for net-new judgment capabilities = command.** Promote a command to a skill only after evidence (3+ sessions) that forgetting to invoke it caused real misses. *(This is why the reasoning lenses — `/brutal`, `/redteam`, `/pre-mortem`, etc. — are commands, not an auto-firing pack: they are deliberate, on-demand lenses.)*

### Hooks and MCP integrations require security review

- A **hook** can block or auto-execute tools. Every new hook needs a `security-reviewer` pass, a deny/allow fixture test, and confirmation it doesn't break normal `git`/`docker`/file flows or deadlock the session.
- An **MCP integration** is standing model-callable access to an external surface. Apply least-privilege (scoped tokens via `op`), start with one read-only/test capability, never expose production execution until reviewed. Record non-trivial integrations as an ADR.

### Net-new artifact checklist (lighter mirror of the agent gate)

Before creating ANY skill, command, hook, or MCP integration, confirm:

- [ ] Not already covered by a superpowers skill (run `superpowers:using-superpowers`).
- [ ] Not already an existing command, hook, MCP server, or an existing/planned agent's job.
- [ ] If **skill**: the auto-trigger description is tight enough not to misfire, and it is authored using `superpowers:writing-skills` (template: `~/.claude/templates/skill/SKILL.md`).
- [ ] If **hook** or **MCP**: a `security-reviewer` pass is scheduled; least-privilege confirmed.
- [ ] Registered: skills/commands listed in the `/skills` command capability map (their registry — they do **not** get `registry.yaml`/scorecard entries the way agents do).
- [ ] Verified invocable (skill auto-fires on a positive prompt and stays silent on a near-miss; command runs with `$ARGUMENTS`; hook fires on its event without false positives).

When a candidate touches a *distinct domain repeatedly* (e.g. IoT, industrial automation, finance), it is an **agent** question — route it through the 4-of-10 gate below. Do not smuggle a domain specialist in as a skill to dodge the gate.

### Third-Party Evaluation Rule — head-to-head, then extract value

When **adding or exploring any new skill, tool, or service** (marketplace plugin, agent-skill, CLI, MCP server, SaaS), do **not** adopt or dismiss it wholesale. Run a **head-to-head against existing capability and extract only what is genuinely valued**:

1. **Read the real source, not the pitch.** Fetch the actual `SKILL.md` / repo / docs — not the README or a summary brief. Marketing overstates; source reveals what a thing *is* (e.g. a "skill" that turns out to be a 30-line live-fetch wrapper).
2. **Map function → existing tool.** For each capability, name the workspace tool that already does that job. Classify: full duplicate / partial overlap / genuine gap / inapplicable.
3. **Compare quality + mechanism, not just presence.** A duplicate may still be better-authored or better-*maintained* (freshness). A gap may be genuine but *dormant* (no current surface to apply it to). State the delta honestly — including where the third party genuinely wins.
4. **Extract the valued part into a workspace-controlled artifact.** Vendor the better content or mechanism into our own command/doc (attributed, version-pinned) — never run a third-party installer into Tier 1 (ADR-0001 Rule 2), and don't import an auto-firing skill when a command captures the same value.
5. **Record the comparison + verdict** as an ADR or decision note (adopt / extract / defer-gated / decline / reject), with **re-open triggers** for dormant gaps, so the evaluation is not re-litigated.

Reference exemplars: **ADR-0005** (Vercel Labs) — extracted the Web Interface Guidelines' live-fetch *mechanism*, declined the installers (ADR-0001), used the existing Playwright MCP over a duplicate `agent-browser`, and gated `react-best-practices` as better-but-dormant pending a React surface — and **ADR-0007** (Google Antigravity) — declined the additive-specialist framing + structural sprawl, extracted the safety policy, and surfaced a buried CLI-deprecation deadline.

This rule is operationalized as the **`/evaluate-tool`** command (`~/.claude/commands/evaluate-tool.md`) — use it to run a third-party tool/skill/service/playbook through these steps and land a recorded verdict.

It is also run on a **tracked recurring cadence** via **`/ai-intel-review`** (`~/.claude/commands/ai-intel-review.md`), surfaced as standing issues on the your-org Command Center board (#9, label `topic:ai-intel`). Weekly briefs, watchlist, and rejected-tools log live in Obsidian `06_Research/AI_Tools/`; adoption decisions land here as ADRs. See **ADR-0009**. Setup: `your-org-project-management/docs/GITHUB_PROJECTS_COMMAND_CENTER.md` → "AI Tooling Intelligence lane".

### Tool/artifact tracking — lightweight, the unified map, and where things live

- **Cross-artifact index:** the single entry point spanning agents + commands + skills + MCPs + scripts is **`~/.claude/docs/tool-and-skill-map.md`**. It is a thin **overlay that links to** the authoritative registries (`registry.yaml` for agents, `mcp-registry.md` for MCPs) — it never copies their content (single source of truth). `scripts/tool-map-check.sh` keeps it honest.
- **Performance is tracked lightweight, not per-use.** Tool/artifact health uses **`status` + `last_verified` + notes** columns, plus deterministic checks (`verify-mcp.sh`, `agent-registry-check.sh`) and routing-efficiency telemetry (`session-review.sh`). Do **not** build manual per-use 1–10 scoring CSVs — they rot for a solo operator. (Agents are the exception: event-driven scorecards, recomputed at 30d/3-use.) Deprecation = a status flip, not a separate file.
- **User-level artifacts live in `~/.claude/`**, not a project `/docs/system/` tree. See **ADR-0012** (the "Tool Intelligence & Skill Router Agent" proposal — declined as a duplicate of the orchestrator; its two real gaps extracted as `verify-mcp.sh` + the unified map).

---

## Agent Creation Criteria — 4-of-10 Gate

A new agent must meet **at least four** of the following criteria:

- [ ] Repeated use is expected.
- [ ] Role is clearly distinct from existing agents.
- [ ] Specialist knowledge is required.
- [ ] Outputs are different from existing agents.
- [ ] Risk is high enough to justify a specialist review.
- [ ] The agent improves routing clarity.
- [ ] The agent reduces token usage or rework.
- [ ] The agent improves testing or verification.
- [ ] The agent improves safety or factual reliability.
- [ ] The agent supports an important future project direction.

**If fewer than four criteria are met, update an existing agent or create a tool/process instead.**

---

## Agent Lifecycle

### 1. Identify Need

A need may come from:

- repeated user requests,
- failed or weak outputs from existing agents,
- unclear responsibility / ambiguous routing,
- repeated manual work,
- new domain area,
- new project type,
- new workflow,
- tool or technology adoption,
- security or quality gap.

### 2. Decide Action

The orchestrator chooses exactly one:

```text
Update existing agent
Create new agent
Create script/tool
Create workflow/process
Document for later
Do nothing
```

### 3. Define Scope

For any new agent or update, define:

- purpose,
- role,
- when to call,
- when not to call,
- responsibilities,
- inputs,
- outputs,
- restrictions,
- verification method,
- model/tool routing,
- integration with other agents.

### 4. Register Change

Update:

- `~/.claude/agents/registry.yaml` (user-level) and/or `<project>/agents/registry.yaml`
- `~/.claude/AGENTS.md`, if the change affects workspace-wide rules
- `~/.claude/CLAUDE.md`, if the change affects user-level workflow
- `~/.claude/GEMINI.md`, if Gemini routing changes
- `<project>/tools/registry.md` and `<project>/metadata/tool_registry.yaml`, if tools are created
- `<project>/metadata/task_ledger.yaml`, if implementation tasks are created
- `CHANGELOG.md`, if the workspace standard changes

### 5. Verify

Before accepting the new or updated agent:

- Check that it does not duplicate another agent.
- Check that responsibilities are clear.
- Check that output format is defined.
- Check that routing rules are clear.
- Check that the agent has examples.
- For **major** new agents (new opus-tier or new specialist role), run a **Proposal Review** pass via `code-reviewer` to challenge whether the agent is actually needed and scores ≥4/10 on the criteria gate.

### 6. Review Later

New agents are reviewed after use. Track in `~/.claude/metadata/agent_scorecards.md`:

- usefulness,
- overlap with other agents,
- confusion / routing ambiguity,
- output quality,
- token cost,
- whether to keep, merge, change, or remove.

**Default review cadence: 30 days** from creation or last review. Sooner if the agent has been called 3+ times.

---

## Agent Evaluation Process

The agent system is evaluated with a **process + templates**, not a dedicated evaluation agent.
A standalone "Agent Evaluation & Improvement Agent" was proposed 2026-05-25 and **declined**
(scored 3/10 on the 4-of-10 gate; failed role-distinctness — heavy overlap with `orchestrator`,
`code-reviewer`, and `documentation-writer`, and would have created a second authority over agent
governance). Its *framework* was adopted instead. See `~/.claude/templates/agent-evaluation/`.

### When to evaluate

- After meaningful specialist work (setup guides, infra automation, code generation,
  security-sensitive tasks, client-facing deliverables).
- On the 30-day scorecard cadence (sooner if an agent has been called 3+ times).
- Before promoting a `proposed` agent to `active` (alongside the `code-reviewer` Proposal Review).

### How — two tiers

- **Tier 1 (quick status):** the `agent_scorecards.md` table — Usefulness / Overlap / Token Cost /
  Output Quality + Action. Calibrated against real outcomes.
- **Tier 2 (weighted 1–5, final /5.0):** score a *specific output* with
  `templates/agent-evaluation/scorecard.md` + `evaluation-report.md`. Minimum acceptance for
  technical/client-facing work: final ≥ 4.0, Accuracy ≥ 4.0, Security & Safety ≥ 4.0.

### Ownership

| Role | Owner |
|---|---|
| Run the rubric / score outputs | `orchestrator` (verification gate) |
| Skeptical "is this needed / ≥4-of-10?" challenge | `code-reviewer` (Proposal Review mode) |
| Record results, maintain scorecard formatting | `documentation-writer` (Librarian Duties) |
| Profile ↔ registry ↔ scorecard drift check | `scripts/agent-registry-check.sh` (deterministic) |

### Improvement loop (when an agent scores below target)

1. Identify the exact failure.
2. Diagnose the source: poor prompt / missing context / wrong tool / weak reasoning /
   incomplete instructions / unclear request / lack of testing.
3. Propose a specific fix (not "improve quality" — name the concrete change).
4. Rewrite the weak part of the agent profile.
5. Create a small test case (`templates/agent-evaluation/test-case.md`).
6. Re-evaluate; update the scorecard + Review Log.

Periodic purpose/scope reviews use `templates/agent-evaluation/purpose-review.md`; structural
changes (merge/split/retire/rewrite) are recorded with `structure-decision.md`.

---

## Storage Conventions

| Type | Location |
|---|---|
| Active user-level agents | `~/.claude/agents/<name>.md` |
| Project-level overrides | `<project>/agents/<name>.md` |
| Proposed agents (draft, not yet approved) | `~/.claude/agents/_proposals/<name>.md` |
| Deprecated/archived agents | `~/.claude/agents/_archive/<name>.md` |
| User-level scripts | `~/.claude/scripts/<name>.sh\|.py` |
| Project-level scripts | `<project>/scripts/<category>/<name>.<ext>` + registry entry |
| Doctrine (this file) | `~/.claude/docs/agent-system-evolution.md` |
| Registry | `~/.claude/agents/registry.yaml` |
| Scorecards | `~/.claude/metadata/agent_scorecards.md` |

A `_proposals/` or `_archive/` directory is created lazily — only when the first proposed or archived agent appears.

---

## Templates

### Agent Update Proposal

Use when adding capability to an existing agent.

```markdown
# Agent Update Proposal

## Existing Agent
`agent-name`

## New Capability
[Describe capability]

## Reason
[Why this belongs in this agent]

## Updated Responsibilities
- [Responsibility]

## Updated When to Call
- [Trigger]

## Updated Outputs
- [Output]

## Verification
- [How to check the update is useful]

## Files to Update
- `~/.claude/agents/<name>.md`
- `~/.claude/agents/registry.yaml`
- `~/.claude/AGENTS.md` (only if workspace-wide rule changes)
```

### New Agent Proposal

Use **before** creating a new agent. Must include the 4-of-10 scorecard.

```markdown
# New Agent Proposal

## Proposed Agent Name
`agent-name`

## 4-of-10 Criteria Scorecard
- [ ] Repeated use is expected.
- [ ] Role is clearly distinct from existing agents.
- [ ] Specialist knowledge is required.
- [ ] Outputs are different from existing agents.
- [ ] Risk is high enough to justify a specialist review.
- [ ] The agent improves routing clarity.
- [ ] The agent reduces token usage or rework.
- [ ] The agent improves testing or verification.
- [ ] The agent improves safety or factual reliability.
- [ ] The agent supports an important future project direction.

**Score: X/10** — must be ≥ 4.

## Purpose
[What problem this agent solves]

## Why Existing Agents Are Not Enough
[Specifically: which existing agent was closest, and why expanding it would make it too broad]

## When to Call
- [Trigger]

## When Not to Call
- [Avoid condition]

## Core Responsibilities
1. [Responsibility]
2. [Responsibility]
3. [Responsibility]

## Inputs
- [Input]

## Outputs
- [Output]

## Model / Tool Routing
- Default model: [haiku | sonnet | opus]
- Escalation model: [if applicable]
- Preferred tools:

## Integration With Other Agents
| Agent | Interaction |
|---|---|
| `orchestrator` | [How it coordinates] |
| `code-reviewer` | Proposal Review (initial), then code review of agent outputs |

## Verification Method
- [How output quality is checked]

## Registry Entry Required
Yes — added to `~/.claude/agents/registry.yaml` at creation time, status: `proposed`

## Scorecard Entry Required
Yes — added to `~/.claude/metadata/agent_scorecards.md` with "Baseline — score after next use"

## Documentation Updates Required
- `~/.claude/agents/registry.yaml`
- `~/.claude/metadata/agent_scorecards.md`
- `~/.claude/AGENTS.md` (only if it changes workspace-wide rules)
- `~/.claude/CLAUDE.md` (only if it changes user-level workflow)
```

### Reusable Tool Proposal

Use when a deterministic tool is better than a new agent.

```markdown
# Reusable Tool Proposal

## Tool Name
`tool-name`

## Purpose
[What task it automates]

## Why a Tool Is Better Than an Agent
[Reason]

## Inputs
- [Input]

## Outputs
- [Output]

## Location
`~/.claude/scripts/...` (workflow-level) or `<project>/scripts/...` / `<project>/tools/reusable/...`

## Implementation
Python / Bash / Node / Other

## Verification
- [Test or command]

## Registry Updates
- `<project>/tools/registry.md`
- `<project>/metadata/tool_registry.yaml`
```

### Agent Scorecard

Maintained in `~/.claude/metadata/agent_scorecards.md`.

```markdown
| Agent | Usefulness | Overlap Risk | Token Cost | Output Quality | Action | Last Reviewed | Notes |
|---|---|---|---|---|---|---|---|
| orchestrator | Baseline | Baseline | Baseline | Baseline | Score after next use | 2026-05-23 | — |
```

Action values: `Keep`, `Update`, `Merge with <agent>`, `Deprecate`, `Archive`, `Review after N uses`, `Score after next use`.

---

## Decision Matrix

| Situation | Best Action |
|---|---|
| Capability fits existing role | Update existing agent |
| Capability is distinct and repeated | Create new agent (if ≥ 4/10) |
| Task is deterministic and repeatable | Create script/tool |
| Task is a repeated sequence | Create process/workflow |
| Capability is uncertain or rarely used | Document for later |
| Existing agents overlap too much | Merge or simplify agents |
| Agent is unused after 90+ days | Move to `_archive/`, mark `archived` in registry |
| Agent's scorecard shows persistent low quality | Update profile, then deprecate if no improvement |

---

## Integration With Existing Agents

### `orchestrator`

Owns the decision process and updates the agent system. Reads this doctrine before any agent-system change. Updates `registry.yaml` and `agent_scorecards.md` for every accepted change.

### `code-reviewer` (Proposal Review mode)

Acts as the skeptical reviewer for major agent-system changes. When invoked in Proposal Review mode, asks:

- Is this agent solving a real, repeated problem?
- Is it different enough from existing agents?
- Would a script, checklist, or process be better?
- Does this create unnecessary coordination overhead?
- Does the proposal honestly score ≥ 4/10 on the criteria gate?
- How will we verify it improves the system?

A dedicated `skeptical-reviewer` agent may be created later if `code-reviewer`'s scorecard shows it cannot carry this load.

### `documentation-writer` (Librarian Duties)

Owns the workspace documentation index, prunes stale docs, maintains `agent_scorecards.md` formatting, flags broken cross-references on weekly review. Updates documentation, registry pointers, changelog, and runbooks for accepted agent-system changes.

A dedicated `documentation-librarian` agent may be created later if curation diverges enough from doc-writing.

### `project-manager`

Breaks agent-system improvements into work packages, dependencies, and milestones when an evolution spans multiple sessions.

### `toolsmith`

Creates reusable tools (Python / Bash) when a script is better than a new agent. Also implements validation, automation, ingestion, and reporting scripts.

A dedicated `python-expert` agent may be created later if scorecards show `toolsmith` failing on Python-specific work (typing, packaging, async).

### `security-reviewer`

Reviews any agent-system change that touches credentials, permissions, MCP scopes, production safety, or data exposure.

---

## Orchestrator Required Behavior

For every non-trivial task, the orchestrator must consider whether the task reveals a reusable system improvement:

1. Does this task expose a missing agent capability?
2. Should an existing agent be updated?
3. Should a new agent be created?
4. Should a reusable script/tool be created instead?
5. Should a documented process be created?
6. Should this become a scheduled check?
7. Should the agent registry or scorecards be updated?

The orchestrator does **not** create new agents automatically for every new topic. Agent creation must be intentional and pass the 4-of-10 gate.

In the orchestrator's output format, include an **"Agent System Impact"** block **only** when one of these triggers fires:

- (a) a repeat pattern across 3+ recent tasks,
- (b) an existing agent struggling,
- (c) a tool that would be reused,
- (d) a new domain the workspace doesn't cover.

Otherwise omit — empty sections train the orchestrator to ignore the prompt.

---

## Final Rule

The agent system evolves deliberately. Every addition must improve the system. Prefer the simplest structure that gives:

- clear responsibility,
- better quality,
- stronger verification,
- lower risk,
- or improved efficiency.

When in doubt: **don't create the agent.** Update an existing one, write a script, document a process, or defer.
