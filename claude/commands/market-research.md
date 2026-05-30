---
description: Produce a structured market/competitor research pack — market map, segments, competitors, pricing signals, local/regional market context, with source-quality and risk scoring. Research and analysis only — never financial advice or trade execution.
---

Produce a market-research pack on: **$ARGUMENTS**

Gather evidence with the available tools (`WebSearch`/`WebFetch`, Firecrawl MCP, Context7) before concluding. Cite sources and label confidence — do not present assumption as fact.

## Output

1. **Market map** — what this market is, size/direction at the level the evidence supports (state when a number is an estimate vs. sourced; no fabricated TAM/SAM/SOM).
2. **Segments** — who the buyers are, their jobs-to-be-done, and buying process (authority, budget, urgency).
3. **Competitors & alternatives** — direct, indirect, and "do nothing"; positioning, strengths/gaps, and where the white space is.
4. **Pricing signals** — observed pricing/packaging in the space (signals, not a recommendation).
5. **Local / regional market context** — regulation, market maturity, language, procurement norms, relevant trade-bloc factors (e.g. EU/EEA, regional standards) where applicable.
6. **Risks & unknowns** — what would most change the conclusion; what to validate next.
7. **Source-quality scoring** — rate each key source (primary/secondary, recency, bias) High / Medium / Low.

End with a short **so-what**: the 1–3 implications most worth acting on, and what to research or test next (hands off to `/validate` for demand-testing).

## Guardrail (hard)

This command produces **research and analysis only**. It must **not** give personalized investment advice, recommend buying/selling specific securities, or execute/automate trades. Financial-market analysis stays descriptive (what exists, what the data shows) — decisions and capital allocation are the user's. This mirrors the deferred `finance-analyst` boundary; escalate anything beyond research to a human decision.

Save the pack with `/save-to-vault` (vault `06_Research/`).
