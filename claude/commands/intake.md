---
description: Front-door triage for a raw, pre-issue inbound (idea, note, bug, screenshot, request) — classify, clarify if unclear, dedup-check, then route to the right existing tool or draft a Command Center issue. A thin dispatcher: reuses orchestrator + /board-maintenance + the specialist commands; reimplements none of them.
---

Triage this raw inbound: **$ARGUMENTS**

The deliberate front door for fuzzy, **pre-issue** work — a thought before it is a task. You classify it,
ask clarifying questions only when the outcome depends on them, check it isn't a duplicate, then **hand it
off** to the correct existing destination. You do **not** plan execution (that's the orchestrator) or run the
board maintenance cycle (that's `/board-maintenance`). You decide *what kind of thing this is and where it goes.*

**Reuse, never reinvent.** Clarification policy + L1–L4/risk classification → the `orchestrator` agent
(`~/.claude/agents/orchestrator.md`). New-issue quality bar + live #9 schema → `/board-maintenance`. Specialist
lanes → the commands below. Bind GitHub work to the **live Command Center #9** schema, never the proposal's
invented fields/labels.

## Steps

**1. Classify + early-route.** Decide what the inbound *is*. If it matches a specialist lane, route there and stop:
- Startup / venture / product idea to test → **`/validate`**.
- Adopt-or-not a specific third-party tool / skill / MCP / service / playbook → **`/evaluate-tool`**.
- Market / competitor / sector question → **`/market-research`**.
- AI-tooling news / model release / coding-tool intel → **`/ai-intel-review`**.
- Board hygiene, stale items, the weekly/monthly cycle → **`/board-maintenance`**.
- A vague thought ("improve the system") with no target/outcome → go to Mode 1 (clarify), don't route yet.

Otherwise it's a normal task/bug/feature/research/docs item → continue.

**2. Readiness gate + clarify.** Apply the orchestrator **Clarification Question Policy** (ask only when a
missing detail changes the outcome; max 7, prefer 3–5; otherwise proceed with stated assumptions). Pick a mode:
- **Mode 1 — Ask** (unclear: no clear outcome / target / success criteria, or a risky multi-interpretation): 3–7
  targeted questions. Create nothing yet.
- **Mode 2 — Draft** (mostly clear, small gaps): a draft task package + explicit assumptions + what's missing.
- **Mode 3 — Ready** (clear): a complete task package + routing instruction.

**3. Dedup check** (before proposing any new issue). Search the relevant repo:
```bash
gh issue list --repo your-org/<repo> --state open --search "<key terms>"
```
If a match exists → recommend **updating** it (add the new context), not a new issue.

**4. Shape to the live #9 taxonomy** (Mode 2/3 only). Classify into: `Work Type`
(Feature/Bug/Research/Docs/Automation/Refactor) · `Area` (Website/IoT/AI Agents/Infrastructure/Documentation/Business)
· `Priority` (P0–P3) · `Risk` (Low/Med/High) and the matching `type:*` / `area:*` / `priority:*` labels. Use the
standard issue body (Objective / Context / Scope / Acceptance criteria / Notes for AI agent) and the
`/board-maintenance` quality bar: verb-first title, measurable objective, testable acceptance criteria, obvious
next step. Map to the right existing template (`feature` / `bug` / `research` / `ai-task` / `documentation` /
`decision` / `automation`, or infra `lightweight-task` / `operations-task`). Invent no new fields or labels.

**5. Route the ready item.**
- Needs execution planning / delegation → hand to the **orchestrator**.
- Belongs on the board → produce a **ready-to-run `gh issue create` command** (template + labels). Default is to
  *produce the command, not auto-file*. If the user explicitly says "auto-file" or "file it", `/intake` MAY run
  `gh issue create` itself and add the issue to board #9 in the **`To Do`** column (auth has `project`+`workflow`
  scopes). Auto-file only on explicit request; never auto-file security-sensitive items.
- Security-sensitive (secrets / credentials / customer data / cloud perms / prod infra / Actions secrets / MCP /
  external integration) → flag, require approval, route through **`security-reviewer`** (and `ssh-operator` for
  remote ops). Never write a secret into an issue.
- Low value (hype-only, untestable, no owner/next step, irrelevant within ~90 days, duplicate) → **reject** with a
  one-line reason, or `status:watchlist` if worth revisiting. Don't create a task.

## Output

```markdown
## Intake — <one-line restatement>
**Mode:** Ask / Draft / Ready  ·  **Type:** <task/bug/feature/research/docs/idea/tool/decision>  ·  **Risk:** Low/Med/High

<If Mode 1:> **Questions:** 1. … 2. … (3–7, then stop)

<If Mode 2/3:>
**Task package** — Objective · Scope (in/out) · Work Type · Area · Priority · Acceptance criteria (testable)
**Assumptions:** <Mode 2 only>
**Duplicate check:** <existing #N to update, or "no match in <repo>">
**Routing:** <orchestrator / /validate / /evaluate-tool / /market-research / board issue / reject>
**GitHub:** <ready-to-run `gh issue create …` line, or "n/a">
**Next action:** <single next step>
```

## Rules
- Thin dispatcher: route to existing tools; reimplement no clarification/classification/issue logic.
- One well-scoped item beats five vague ones. Never create a vague or duplicate task. Prefer updating an existing issue.
- Ask only when the answer changes the outcome; otherwise proceed with explicit assumptions.
- Bind to the live #9 schema (8-stage Status: `To Do → Ready → Planning → In Progress → Review → Blocked → Done → Archived`). New intake items land in **`To Do`**; the user moves `To Do → Ready` to dispatch. No invented fields.
- Default = produce the `gh issue create` command, don't auto-file. Security-sensitive → `security-reviewer` first.
- For *deciding between options* use `/council`; for *board upkeep* use `/board-maintenance`. This command is the *front door* only.
