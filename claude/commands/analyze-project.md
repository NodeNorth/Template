---
description: Structured design analysis of a project, feature, system, or automation using Axiomatic Design (functional decomposition + coupling check) + Design Thinking + acceptance tests — turns a vague or multi-part idea into independent, testable, buildable requirements with an MVP cut and a design-readiness verdict. Deliberate, on-demand; hands execution off to the orchestrator.
---

Analyze for design soundness and buildability: **$ARGUMENTS**

A deliberate **design-analysis lens** — point it at a project, feature, system, automation, or workflow to turn a vague or multi-part idea into independent, testable, buildable requirements. It is **not** an execution planner: it produces the design + tests + verdict, then **hands off** — L1–L4 classification, Task Ledger, work-package decomposition, and verification-running stay with the `orchestrator`; test execution with `qa-test-runner`; tracked work with `/intake` + Command Center #9; decisions with the ADR convention. Don't reimplement those here.

**Pick a depth (state it, or infer from scope):**
- **Quick Review** — small/L1–L2 task: Planning Mode → key finding → coupling/risk flags → acceptance check → next 3 actions. Skip the heavy tables.
- **Full Analysis** — medium/large/L3: the whole output below.
- **Project Governance** — true project/L4 (multi-stakeholder, multi-system, prod/compliance): Full Analysis + RACI, risk register, change-control + handover notes.

## Steps

**1. Frame (Planning Mode).** State Objective / Assumptions / Next Steps. Apply the `orchestrator` clarification-vs-assume policy — ask only when a missing detail changes the design or carries risk; otherwise proceed on stated assumptions. Map the size onto **L1–L4** (don't invent a parallel scheme).

**2. Define the real problem (Design Thinking — Empathize + Define).** Identify stakeholders (users, operators, maintainers, approvers, who's harmed if it fails). Write one problem statement: `[stakeholder] needs [capability] because [pain], and success means [measurable outcome]`. Capture current pain, root cause, desired outcome, success metric, decision owner, and explicit out-of-scope.

**3. Axiomatic Design mapping (the core).** Decompose top-down, not tool-first:
- **CA** (Customer Attributes) — what the stakeholder values.
- **FR** (Functional Requirements) — *what* it must do. Solution-neutral, measurable, independent where possible, each with acceptance criteria, one owner, and a verification method. (Use the FR quality checklist: Clear / Measurable / Independent / Necessary / Feasible / Owned / Verified / Safe / Maintainable / Traceable — flag any FR that fails.)
- **DP** (Design Parameters) — *how* each FR is satisfied. Choose only after the FR is clear.
- **PV** (Process Variables) — implementation/config/deploy details.

**4. Independence review (Independence Axiom).** Classify each FR↔DP: **Uncoupled** (clean 1:1, preferred) / **Decoupled** (sequence-dependent but manageable) / **Coupled** (FRs interfere — redesign). Flag coupling smells: one DP driving multiple unrelated FRs; a single failure disabling several functions; reporting/control/storage mixed without reason; testing one function requiring the whole system; a manual approval blocking unrelated automation. Give an overall classification + the critical coupling issues.

**5. Information Axiom — prefer the simplest design with the highest probability of success.** Weigh solution archetypes before committing: manual → checklist/spreadsheet → low-code → scripted → full software → AI-assisted → hybrid. Flag over-engineering, tool sprawl, fragile integrations, scaling before the workflow is validated, complexity that adds no risk reduction or value. List concrete simplification opportunities.

**6. Acceptance tests (test-first thinking).** For each key FR write a Given/When/Then acceptance spec with a pass/fail criterion and owner. These are **acceptance-level** specs — for code-level red-green-refactor, hand off to `superpowers:test-driven-development`; don't duplicate it. Cover failure modes and recovery, not just the happy path.

**7. MVP cut (Prototype).** Must / Should / Could / **Do-not-build-yet**. The MVP must prove or disprove the core value, be reversible, produce evidence, and have clear ownership. Document what is intentionally excluded and why.

**8. Ownership + risk.** Assign **RACI** for the build (Responsible / Accountable / Consulted / Informed — the gap `project-manager` doesn't cover). Add a risk register in the `project-manager` format (`Risk | Cause | Probability | Impact | Detection | Mitigation | Owner | Escalation trigger`); don't invent a new template.

**9. Readiness gate.** Score 1–5 on: problem clarity · stakeholder alignment · requirement quality · independence/low-coupling · simplicity · test coverage · security/safety · maintainability · auditability · implementation readiness. Average → **Block (≤2.0) / Revise (2.1–3.0) / Proceed-with-controls (3.1–4.0) / Proceed (4.1–5.0)**. This is a *design-readiness* gate — distinct from `/evaluate-tool` (adopt-or-not) and `code-review` (code quality).

**10. Hand off.** End with the next 3 concrete actions and the routing: execution → `orchestrator`; run the tests → `qa-test-runner`; turn into tracked issues → `/intake` + Command Center #9; record the key decision → ADR. For a GitHub issue, emit a ready body (Objective / Scope / FRs + acceptance / tests / risks / Definition of Done / evidence) rather than a new tracking scheme.

## Output

```markdown
# Project Analysis — <name>   ·   Depth: Quick / Full / Governance   ·   Size: L1–L4

## 1. Planning Mode
**Objective:** … **Assumptions:** … **Next Steps:** …

## 2. Problem Definition
**Stakeholders:** … **Pain / Root cause:** … **Desired outcome:** …
**Problem statement:** [stakeholder] needs [capability] because [pain]; success = [metric].
**Out of scope:** …

## 3. Axiomatic Design Mapping
| ID | Customer Attribute | Functional Requirement (solution-neutral) | Design Parameter | Process Variable | Acceptance test |
|---|---|---|---|---|---|

## 4. Independence Review
| FR | DP | Coupling risk | Classification | Note |
|---|---|---|---|---|
**Overall:** Uncoupled / Decoupled / Coupled  ·  **Critical coupling issues:** …

## 5. Information Axiom Review
**Archetype chosen + why simplest viable:** …  **Over-engineering / fragility flags:** …  **Simplifications:** …

## 6. Acceptance Tests
| Test | FR | Given / When / Then | Pass criterion | Owner |
|---|---|---|---|---|

## 7. MVP
**Must:** … **Should:** … **Could:** … **Do-not-build-yet:** …

## 8. Ownership + Risk
**RACI:** …   **Risk register:** (project-manager format)

## 9. Readiness Gate
Scores (1–5) … → **Average X.X → Block / Revise / Proceed-with-controls / Proceed**

## 10. Verdict + Hand-off
**Decision:** Proceed / Revise / Block / Split-into-project
**Next 3 actions:** 1… 2… 3…   **Routes to:** orchestrator / qa-test-runner / /intake / ADR
```

## Rules
- Be skeptical and practical. Do **not** approve a design because it sounds impressive — approve only when the problem is clear, FRs are testable, coupling is controlled, the implementation path is realistic, risks are understood, and the next action is obvious.
- **FRs are solution-neutral.** Don't pick tools (DPs) before the FR is clear. Separate *what* from *how*.
- **Reference, don't reimplement** the orchestrator (L1–L4, Task Ledger, verification-before-completion), `qa-test-runner`, `/intake`, `project-manager` (risk register), and `superpowers:tdd` (code-level tests).
- Chains naturally after `superpowers:brainstorming` (which produces a *freeform* spec) — this command adds the FR→DP traceability + coupling layer brainstorming lacks, then hands to `writing-plans`.
- Escalate/flag before proceeding on: safety/security risk, exposed secrets, coupled design, missing owner, missing rollback, scope too large (→ split into project), unstable external dependency. Don't mark anything "verified" without evidence.
- Match output depth to size; don't force Project Governance onto a small task.
