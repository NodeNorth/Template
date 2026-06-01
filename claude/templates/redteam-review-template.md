<!-- TEMPLATE: redteam-review — fill in the bracketed parts; delete this comment when instantiating. -->

# Red-Team Review — `<task-id / slug>`

> Fillable per-task companion to the 12-question safety checklist. Save filled copies
> for destructive actions under `governance/reviews/YYYY-MM-DD-<slug>.md`.

| Field | Value |
|---|---|
| Task ID | `<task-id>` |
| Task title | `<one line>` |
| Reviewer model | `opus / sonnet / haiku` |
| Review date (UTC) | `YYYY-MM-DD HH:MM` |
| Change class | `destructive / shared-state / docs-only / new-artifact` |

---

## Section A — 12-question checklist

Scoring: one point per question answered with evidence. "Unknown" counts as a failure
for that question — go observe before proceeding.

1. **What exactly changes on disk, in version control, or in running services?**
   - Files / repos / branches / containers / services / vhosts:
2. **Blast radius if step N hits the wrong target?**
   - Single file? Single project? Whole workspace? Whole host?
3. **Is the change reversible with one documented command?**
   - Rollback command:
4. **Correct working directory and correct host?**
   - `pwd && hostname` — written into the plan, not assumed:
5. **Does any step touch secrets?**
   - Paths checked (must be gitignored and outside plaintext store):
6. **Re-running an already-run command — is it idempotent?**
   - Will a second invocation duplicate, double-charge, or double-delete?
7. **Depends on memory that has not been verified this session?**
   - Verification done:
8. **Crossing a project boundary?**
   - Project A's facts must not bleed into Project B:
9. **Acting on a stale summary?**
   - If the summary is older than the last commit on the file it describes, re-read:
10. **What happens if `<dependency>` goes offline mid-step?**
    - e.g. `<dependency> unavailable`, network partition, external API down:
11. **Verification command — does it prove the change worked** (not just "no error")?
    - Command:
12. **What does the session log capture for the next session?**
    - Without this, the next session repeats the work or undoes it:

**Score: `<n>`/10**

---

## Section B — Failure-mode lens

Run the checklist against each row explicitly.

| Failure mode | Mitigation / "not applicable" |
|---|---|
| `<dependency>` unavailable mid-step | |
| Wrong working directory | |
| Command re-run (second invocation) | |
| Secrets committed or logged | |
| Memory duplicates | |
| Project boundary bleed | |
| Acting on a stale summary | |
| External service / API unreachable | |

---

## Section C — Necessity / bloat

| Category | Score 0–3 | Note |
|---|---|---|
| Necessity | | |
| Risk | | |
| Complexity | | |
| Maintenance burden | | |
| Reuse value | | |
| Security exposure | | |

---

## Section D — Decision

```text
Decision: GO / MITIGATE / NO-GO
Mitigations applied:
- …
Rollback command (one line):
Verification command (one line):
Approver:
```

### Scoring key

| Score | Decision |
|---:|---|
| 0–5 | **No-go.** Stop. Return to planning. Document the gap. |
| 6–7 | **Mitigation required.** Identify the specific weakness, mitigate, re-score before proceeding. |
| 8–10 | **Go.** Proceed with the documented rollback ready. |

A "Go" score does not waive the rollback or verification step.

---

## Section E — Recorded outcome (post-execution)

| Item | Value |
|---|---|
| Executed? | `yes / no / partial` |
| Rollback used? | `yes / no` |
| Verification result | `pass / fail` |
| Lesson worth saving? | `yes / no` — destination: |
