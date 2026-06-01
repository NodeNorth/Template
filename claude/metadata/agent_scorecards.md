# Agent Scorecards

User-level scorecards for all active agents. Updated on the lifecycle review cadence (default 30 days) or sooner if an agent has been called 3+ times since last review.

**Doctrine:** [`~/.claude/docs/agent-system-evolution.md`](../docs/agent-system-evolution.md)
**Registry:** [`~/.claude/agents/registry.yaml`](../agents/registry.yaml)

---

## Rubric — two tiers

**Tier 1 — Quick status (the tracking table below).** Coarse, fast, calibrated against real
outcomes over time. Use `Baseline` when there's no usage data yet — do not seed subjective scores.

| Dimension | Values |
|---|---|
| **Usefulness** | High / Medium / Low / Baseline (not yet scored) |
| **Overlap Risk** | High / Medium / Low / None / Baseline |
| **Token Cost** | High / Medium / Low / Baseline |
| **Output Quality** | High / Medium / Low / Baseline |
| **Action** | Keep / Update / Merge with `<agent>` / Deprecate / Archive / Review after N uses / Score after next use |

**Tier 2 — Weighted output evaluation (1–5, final /5.0).** Use when scoring a *specific output*
against its task (post-task review, proposal verification, dispute). Templates live in
[`~/.claude/templates/agent-evaluation/`](../templates/agent-evaluation/) — fill in
`scorecard.md` / `evaluation-report.md`. Record the resulting Tier-1 status + a one-line note here.

| Category | Weight | Focus |
|---|---:|---|
| Task Completion | 16% | Did it solve the request? |
| Accuracy | 18% | Factual, correct, no fabrication? |
| Practical Usefulness | 12% | Usable directly? |
| Structure & Clarity | 8% | Clear, organized? |
| Tool Use | 8% | Tools/commands used correctly? |
| Security & Safety | 10% | No leaked secrets / destructive commands? |
| Repeatability | 8% | Reusable reliably? |
| Purpose Fit & System Hygiene | 12% | Purpose-specific, non-overlapping? |
| Orchestrator Delegation Fit | 5% | Accepts delegated work without taking over orchestration? |
| Improvement Awareness | 3% | Flags its own limits + next steps? |

Thresholds: ≥4.5 Excellent · 4.0–4.4 Approved · 3.0–3.9 Needs improvement · 2.0–2.9 Major issues · <2.0 Failed.
Hard rules: Accuracy <3.0 or Security & Safety <3.0 blocks reuse; final <4.0 needs an improvement plan; final <3.0 needs a profile revision before next use.

**Owners:** `orchestrator` scores; `code-reviewer` (Proposal Review mode) runs the skeptical
challenge for new/changed agents; `documentation-writer` records results here;
`scripts/agent-registry-check.sh` verifies profile ↔ registry ↔ scorecard stay in sync.

---

## Scorecards — User-Level Agents

<a id="orchestrator"></a>
<a id="executor"></a>
<a id="code-editor"></a>
<a id="code-reviewer"></a>
<a id="code-commenter"></a>
<a id="security-reviewer"></a>
<a id="secrets-manager"></a>
<a id="documentation-writer"></a>
<a id="qa-test-runner"></a>
<a id="data-reviewer"></a>
<a id="toolsmith"></a>
<a id="cloud-architect"></a>
<a id="website-designer"></a>
<a id="project-manager"></a>
<a id="localization-copy"></a>
<a id="ssh-operator"></a>

| Agent | Usefulness | Overlap Risk | Token Cost | Output Quality | Action | Last Reviewed | Notes |
|---|---|---|---|---|---|---|---|
| orchestrator | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Established coordination layer |
| executor | Baseline | **Medium** | **Low** (sonnet) | Baseline | **Review after first 3 real uses** (5-check plan below) | — | Sonnet-pinned bulk-work aide. Overlap Risk **Medium**: overlaps built-in `general-purpose`; distinguishing value is the sonnet model-pin. **5-check verification:** (1) model-pin held — ran on sonnet not opus; (2) scope adherence — no expansion beyond brief; (3) escalation accuracy — judgment returned to orchestrator; (4) output compactness — tables/bullets, no prose dumps; (5) overhead net-positive — cold-start cost < opus context saved. |
| code-editor | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| code-reviewer | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Proposal Review mode for new/changed agents |
| code-commenter | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Documentation-only code-comment specialist; standard at docs/reference/code-commenting-and-clean-code-standards.md |
| security-reviewer | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| secrets-manager | Baseline | Baseline | Baseline | Baseline | Review on first real use | — | Infisical-default secrets management; 1Password-specific op-create.sh remains supported; prod gated |
| documentation-writer | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Also owns Librarian Duties (registry/scorecard curation) |
| qa-test-runner | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| data-reviewer | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| toolsmith | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Covers Python automation work |
| cloud-architect | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| website-designer | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| project-manager | Baseline | Baseline | Baseline | Baseline | Score after next use | — | — |
| localization-copy | Baseline | Baseline | Baseline | Baseline | Score after next use | — | Multilingual / localization copy specialist; any target language |
| ssh-operator | Baseline | Baseline | Baseline | Baseline | Score after next use | — | 4-tier command policy, approved-hosts gate, backup-before-edit |

---

## Proposed Agents (not yet created)

These are referenced in the doctrine as plausible future agents. They have **not** passed the 4-of-10 criteria gate and are not active. Promote to active only after a New Agent Proposal is approved.

| Proposed Name | Currently Covered By | Reason to Defer |
|---|---|---|
| `skeptical-reviewer` | `code-reviewer` (Proposal Review mode) | Single review path is fine; create only if `code-reviewer` scorecard shows overload |
| `python-expert` | `toolsmith` | Toolsmith handles Python automation; create only if scorecard shows Python-specific failures |
| `documentation-librarian` | `documentation-writer` (Librarian Duties) | Curating + writing are close enough at this scale |
| `iot-platform-architect` | `cloud-architect` (ad hoc) | Create when IoT workload (MQTT/Node-RED/InfluxDB) is concrete |
| `finance-analyst` | none (no recurring need yet) | Create when financial analysis becomes a recurring workload |

---

## Archived Agents

_None yet._ When an agent is moved to `~/.claude/agents/_archive/`, add a row here with action `Archive` and the archival date.

---

## Review Log

| Date | Reviewer | Changes |
|---|---|---|
| 2026-06-01 | orchestrator | Added `code-commenter` at Baseline for documentation-only code-comment and docstring standardization. |
| — | orchestrator | Initial scorecard creation. All active agents seeded at Baseline. |
