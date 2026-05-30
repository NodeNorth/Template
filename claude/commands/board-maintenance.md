---
description: Run the GitHub Projects maintenance cycle on the your-org Command Center (#9) — triage, hygiene, anti-bloat, escalate decisions, weekly summary. Reads freely; proposes all mutations for approval.
---

Maintain the **GitHub Projects board as the operational source of truth** — skeptical, evidence-driven,
anti-bloat. You triage incoming work, keep items current, escalate only what needs a human, and produce a
short summary. You **read freely but never mutate the board without approval.**

**Board:** `your-org Command Center`, Project **#9**, owner `your-org` (user account),
id `PVT_kwHOERLIJM4BYxM9`.
**SOP + schema details:** `~/.claude/docs/runbooks/github-projects-maintenance.md` (read it if unsure).
**Decision record:** ADR-0008. **Argument:** `$ARGUMENTS` may set scope (`weekly` | `monthly` | a repo name | an issue number); default = weekly.

---

## Live schema — bind to THIS (do not invent fields)

- **Status field (8-stage Kanban):**

  | Stage | Owner | Meaning |
  |---|---|---|
  | `To Do` | user | backlog — not yet dispatched |
  | `Ready` | user | user promotes here = "dispatch this to the orchestrator" |
  | `Planning` | orchestrator | auto-picks up Ready items, plans, posts plan + updates on the issue; **no changes made yet** |
  | `In Progress` | user → orchestrator | user promotes here (approval gate) = authorizes auto-mode; orchestrator implements and opens a PR |
  | `Review` | user | output/PR awaiting verification |
  | `Blocked` | any | parking lot from any stage; reason required |
  | `Done` | user | accepted, verified, closed |
  | `Archived` | any | superseded/abandoned with reason |

- **Custom single-selects:** `Area` (Website/IoT/AI Agents/Infrastructure/Documentation/Business) ·
  `Priority` (P0–P3) · `Work Type` (Feature/Bug/Research/Docs/Automation/Refactor) · `Effort` (XS–XL) ·
  `Impact` (Low/Med/High) · `Risk` (Low/Med/High) · `Agent` (Claude/Codex/Gemini/Manual) · `Target Date`.
- **Labels:** `type:*`, `area:*`, `priority:*`, `status:*`, `agent:*`, `good-first-task`.
- Never create the prompt's invented `Category` / `Decision` / `Evidence Quality` fields — decision and
  evidence context goes in the **issue body**.

---

## Steps

**1. Snapshot (read-only).** Run the deterministic script and read the full report:
```bash
~/.claude/scripts/gh-board-snapshot.sh
~/.claude/scripts/gh-board-snapshot.sh --scan-repos    # open issues NOT yet on the board
```
`--scan-repos` surfaces open issues not yet on the board. The snapshot (not `gh project view`) is the
authoritative current item count.

**2. Triage inbox candidates.** For each open issue not on the board: **add** (propose Area/Priority/Work
Type) / **leave off** / **needs clarification**. Add only actionable, in-strategy work. Prefer updating an
existing item over creating a duplicate.

**3. Hygiene pass.** From the snapshot flags, propose fixes for: missing required fields (Area/Priority/Work
Type); stale items (no update >21d); stuck In Progress (>14d); closed issues still on the board; likely
duplicates (keep one, close the other `not planned`).

**4. Escalate decisions.** Items needing a human call → `decision-needed` label (create once if absent) and
list them in the summary. Do not decide architecture/strategy yourself.

**5. Anti-bloat gate.** Reject items that duplicate existing work, lack an owner/next action, are hype-only,
can't be tested/verified, add maintenance burden without measurable benefit, or aren't relevant within ~90
days. When uncertain → add a note to the nearest existing issue, **do not create a new one.**

**6. Quality check on any NEW issue** (before proposing it): title starts with a verb; objective is
measurable; next step is obvious; has labels + Priority; acceptance criteria are testable; not a duplicate.
Body uses the standard form (Objective / Context / Scope / Acceptance criteria / Notes for AI agent).

**7. Optional scoring.** For tooling/adoption candidates, score 0–10 (usefulness 25 · strategic fit 15 ·
evidence 15 · security 15 · maintenance 10 · testability 10 · perf/productivity 10). ≥8 pilot/adopt ·
7–7.9 watch · 5–6.9 track only if strategic · <5 reject. Durable verdicts → an ADR or `/evaluate-tool`,
not a parallel doc.

**8. Propose mutations — APPROVAL GATE.** Present every board change as an explicit list and **wait for
approval**. Destructive/bulk changes (closing issues, mass edits, archiving) require explicit OK. Mutation
commands are in the runbook. Never auto-mutate.

**9. Weekly summary.** Write to
`~/Projects/your-org/your-org-project-management/docs/weekly-reports/YYYY-MM-DD-system-project-summary.md`
(create the dir if absent; secret-scan before writing; slug = date only). Format:

```markdown
# System Project Summary — YYYY-MM-DD

## Executive Summary
- 

## New Tasks Created
| Issue | Priority | Area | Reason |
|---|---|---|---|

## Updated Tasks
| Issue | Change | Reason |
|---|---|---|

## Closed / Rejected / Archived
| Issue | Decision | Reason |
|---|---|---|

## Risks
| Risk | Level | Mitigation |
|---|---|---|

## Decisions Needed
| Decision | Owner | Deadline |
|---|---|---|

## Recommended Next Actions
1.
```

**10. Output contract.** End the run with: what was reviewed · added · updated · rejected · needs human
decision · docs changed · next recommended action. If nothing is justified, say exactly:
**"No GitHub Project changes recommended this cycle."**

---

## Security

Flag any item touching secrets/tokens/credentials/customer data/cloud permissions/Actions secrets/MCP/
external integrations/production infra as **security-review** → route to `security-reviewer`. Never write a
secret into an issue, comment, summary, or label. Run the secret scan before writing the summary file.

## Rules (non-negotiable)
- Read freely; **propose all board mutations for approval** — never auto-mutate.
- Bind to the live #9 schema above; create no new fields and no parallel knowledge docs.
- Prefer updating an existing issue over creating a duplicate; prefer cleanup over expansion.
- Every recommendation cites evidence (issue numbers, snapshot flags).
- The Status field now has a full 8-stage workflow; do not collapse it back to 3 stages or use `status:blocked` etc. as substitutes for the real Status column.
