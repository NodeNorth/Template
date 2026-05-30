---
name: axiomatic-design
description: Use when a project, feature, system, or automation is multi-part or coupling-prone and needs decomposition into independent functional requirements before a tech stack or architecture is chosen — when scope, interactions, or what-depends-on-what are unclear, or when one part's failure could take out several. Not for single-function changes, bug fixes, or already-scoped tasks.
---

# Axiomatic Design

A lightweight discipline that fires *before* architecture on multi-part work, to prevent four failures a capable model makes naturally (confirmed by baseline test): jumping to a tech stack before functions are clear, **blurring what-it-must-do into how**, skipping a **formal coupling check**, and **writing acceptance tests after the design instead of before**.

## When to Use

Invoke this skill when:

- A project/feature/system/automation has **multiple interacting parts** or unclear boundaries (data + alerting + dashboard + audit; ingestion + storage + UI; several services).
- **Coupling matters** — one part's failure could disable several functions, or one design choice forces others.
- Requirements are **vague or solution-first** ("build us something", "we want a dashboard that…").

Do **NOT** invoke when:

- The task is a **single function or bug fix**, or is **already scoped** with clear independent requirements → that's `superpowers:brainstorming` (idea→spec) or straight to implementation.
- It's a **pure idea-exploration / "what should we even build"** conversation with no multi-part structure yet → `superpowers:brainstorming` owns that moment; this skill adds structure *after* the idea exists.

## Procedure

Reference existing skills/commands; do not restate them.

1. **Separate WHAT from HOW.** State **Functional Requirements** as observable behaviors — solution-neutral, measurable, each with one owner. Do **not** name a tool, protocol, database, or framework yet. (Baseline failure: stack chosen early; function/implementation blurred.)
2. **Map the hierarchy:** Customer Attribute → Functional Requirement → Design Parameter (how) → Process Variable (config/deploy). Keep an explicit **FR↔DP traceability** line per requirement — one DP per FR is the goal.
3. **Classify coupling (Independence Axiom).** For each FR↔DP mark **Uncoupled** (clean 1:1 — preferred) / **Decoupled** (sequence-dependent, manageable) / **Coupled** (FRs interfere — redesign). Explicitly flag any single point whose failure takes out multiple functions, and any DP driving several unrelated FRs.
4. **Write acceptance tests now — before architecture.** For each key FR, a Given/When/Then with a pass criterion, *including failure + recovery*. These are acceptance-level; defer code-level red-green-refactor to `superpowers:test-driven-development`. (Baseline failure: tests were written after the design.)
5. **Information Axiom check.** Before committing to a stack, weigh the simplest viable archetype (manual → checklist → low-code → scripted → full build → AI-assisted → hybrid). Justify the choice; flag over-engineering / tool sprawl / fragile integrations.
6. **Stop gate.** Apply `superpowers:verification-before-completion` before claiming the decomposition is done — every FR is testable, owned, and traceable; coupling is classified, not assumed.

For the **full multi-mode deliverable** (Quick / Full / Project-Governance output, RACI, risk register, design-readiness scorecard), run the **`/analyze-project`** command — this skill is the auto-fire entry; the command is the complete treatment.

## Output Format

```markdown
## Axiomatic Decomposition — <name>
| CA | FR (solution-neutral) | DP (how) | Coupling |
|---|---|---|---|
| … | FR-1 … | … | Uncoupled / Decoupled / Coupled |

**Critical coupling:** <single failures that hit multiple FRs; DPs driving unrelated FRs — or "none">
**Acceptance tests (pre-architecture):**
- FR-1 — Given … When … Then … (pass: …)
**Simplest viable archetype:** <choice + why; over-engineering flags>
**Next:** run `/analyze-project` for full analysis · `writing-plans` to implement · `tdd` for code.
```

## Wiring

- **Chains after:** `superpowers:brainstorming` (when its freeform spec needs FR→DP structuring + a coupling check), or fires first on an explicitly multi-part brief.
- **Hands off to:** `/analyze-project` (full deliverable) · `superpowers:writing-plans` (implementation) · `superpowers:test-driven-development` (code-level); routes RACI/milestones to `project-manager`, execution to `orchestrator`.
- **Owned by:** Claude-driven, no agent.

## Verification

- Positive trigger test: "Design a system for our aquaculture tanks: live equipment status, alert the on-call operator on stale/out-of-range readings, keep reviewable history, log who changed any threshold." → **should fire** (multi-part, coupling-prone).
- Misfire negative test: "Build a small login form for our marketing site." → must **NOT** fire (single function); `superpowers:brainstorming` handles it.
- Output check: FRs contain no tool/protocol names; every FR↔DP has a coupling classification; acceptance tests appear before any architecture.
