---
description: High-stakes multi-engine council — independent takes from Claude + Codex + Gemini, then a synthesized verdict. Use sparingly (Codex/Gemini are separate API spend).
---

Convene a council on: **$ARGUMENTS**

Adapts Karpathy's `llm-council` pattern to the local engines. **High-stakes decisions only** — architecture, security, irreversible or expensive calls. For routine single-engine pushback prefer `/redteam`, `/steelman`, `/brutal`, `/what-am-i-missing`. Codex + Gemini cost real API spend (not covered by the Claude plan).

## Council mode ladder — pick the cheapest rung that fits

Most work needs **no** council. Escalate only when the stakes justify the cost. (ADR-0006.)

| Rung | When | Cost | Tool |
|---|---|---|---|
| **0 — No council** (~70-80%) | Routine edits, clear scope, reversible | free | Just do it |
| **1 — Fast council** (~15-20%) | Need pushback / blind-spot check, but one engine is enough | free (Claude only) | Run 1-2 **reasoning lenses**: `/redteam` `/steelman` `/brutal` `/what-am-i-missing` `/pre-mortem` `/first-principles` |
| **2 — Technical council** (~5-10%) | Architecture / infra / security / cost tradeoff where model *diversity* genuinely helps | **Codex + Gemini API spend** | **This command** — 3 engines, chairman synthesis |
| **3 — Decision council** (rare) | Irreversible / high-cost / client-facing call where rung 2 felt thin | API spend + extra pass | Run rung 2, then a **fresh-context synthesis** (see Rules) + tradeoff map; gate behind ADR-0006 re-open trigger |

If a lens (rung 1) would answer it, **don't** convene a paid council. Confirm the rung with the user before spending on external engines.

## Steps

**1. Frame the question (neutral)**
- If `$ARGUMENTS` is thin, restate the decision, the options, and the constraints crisply; confirm scope with the user before spending on external engines.
- Write a **neutral** brief (don't lead toward an answer) to a temp file:
  ```bash
  BRIEF="$(mktemp -t council-XXXX).md"   # /tmp — never committed
  ```
- **SECRET SCAN** the brief before any external send (same quiet pattern as `/save-to-vault`). The wrappers also have a secret guard (exit 4), but scan first. Abort if flagged — never send secrets or client-confidential data to Codex/Gemini.

**2. Stage 1 — independent answers (parallel)**
- **Claude:** write your own answer first, before reading the others.
- **Codex** (read-only — this is an opinion, not an edit):
  ```bash
  ~/.claude/scripts/codex-delegate.sh --brief "$BRIEF" --cwd "$PWD" --reasoning high --sandbox read-only
  ```
- **Gemini:**
  ```bash
  ~/.claude/scripts/gemini-delegate.sh --brief "$BRIEF" --cwd "$PWD"
  ```
- **Handle exit codes:** `3` = engine not installed → note and continue with fewer voices; `5` = engine exhausted → note failover and continue; `4` = secret guard → abort and report category only. Read each transcript path the wrapper prints.

**3. Stage 2 — cross-critique**
- Read the Codex + Gemini transcripts. Compare all three answers: where they **agree**, where they **diverge**, and any **unique** point each raises. Keep it factual; attribute positions to engines.

**4. Stage 3 — chairman synthesis (Claude)**
- Produce a final recommendation with: the consensus, the key disagreements (who argued what), the decisive factors, a confidence level, and **what would change the answer**.

**5. Output**
```markdown
## Council Verdict — <question>
**Recommendation:** …  ·  **Confidence:** high/med/low

| Engine | Position | Key reason | Notable unique point |
|---|---|---|---|
| Claude | | | |
| Codex  | | | |
| Gemini | | | |

**Consensus:** …
**Key disagreement:** …
**Decisive factors:** …
**What would change this:** …
**Transcripts:** <codex path> · <gemini path>
```
- If the decision is worth keeping, offer to record it via `/save-to-vault` or as an ADR draft in vault `04_Decisions/`.

## Rules (non-negotiable)
- High-stakes only; Codex/Gemini are separate API spend — confirm scope before spending.
- Secret-scan the brief before any external send; never include secrets or client-confidential data.
- Engines **advise**; Claude (chairman) synthesizes and **you** decide. The council executes nothing.
- **Single round, no debate, no vote.** Critics answer independently; synthesis *ranks* arguments (a lone correct dissent beats a wrong consensus) — it does not tally votes. Never run a second debate round (conformity drift).
- **Max 5 voices.** Default is 3 (Claude + Codex + Gemini). For a Decision Council (rung 3) you may add a 4th/5th *persona* seat within Claude (e.g. security or cost reviewer) — capped at 5; beyond that, synthesis gets noisier, not richer.
- **Fresh-context synthesis for rung 3.** Claude both answers (Stage 1) and chairs (Stage 3), so its synthesis is the tail of its own participation — fine for rung 2, but for a Decision Council run the synthesis as a **separate fresh pass** (a subagent given only the raw critic outputs as input data) to avoid hedged self-consensus.
- Degraded mode is fine: if both others are unavailable, say so and give the Claude-only answer labeled as such.
- The brief is a throwaway temp file; do not commit council artifacts.
