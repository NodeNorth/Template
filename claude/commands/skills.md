---
description: List available skills/commands and route to the right one for the task.
---

Help with skills/commands: **$ARGUMENTS** (a task to match, or leave empty to list what's available).

1. Apply the **`superpowers:using-superpowers`** skill — check whether any installed skill applies before acting.
2. If a task was given: name the best-fit skill(s) or command(s) and why, then invoke the top match.
3. If empty: list the available capability groups —
   - **superpowers skills** (brainstorming, writing-plans, test-driven-development, systematic-debugging, requesting/receiving-code-review, verification-before-completion, …),
   - **personal skills** (`goal-loop`, `orchestrator`, `session-feedback`, `mcp-builder`, `axiomatic-design` — auto-fires on multi-part / coupling-prone design work),
   - **custom commands** (`/goal`, `/save-to-vault`, `/session-feedback`, `/render-repo`, `/council`, plus the set below),
   - **reasoning lenses** (`/brutal`, `/steelman`, `/eli5`, `/what-am-i-missing`, `/10x`, `/pre-mortem`, `/redteam`, `/first-principles`) — the free "fast council" rung; escalate to `/council` (paid, multi-engine) only when one engine won't do (ladder + ADR-0006),
   - **review wrappers** (`/code-review`, `/security-review`, `/frontend-design`, `/memory`),
   - **startup / research** (`/validate` — staged idea-validation funnel; `/market-research` — market/competitor research pack, analysis-only),
   - **design / analysis** (`/analyze-project` — Axiomatic Design + Design Thinking analysis of a project/feature/system: vague or multi-part idea → independent testable requirements + coupling check + MVP + readiness verdict; the `axiomatic-design` skill is its auto-fire entry),
   - **intake / coordination** (`/intake` — front-door triage of a raw pre-issue inbound: classify, clarify, dedup-check, route; `/board-maintenance` — GitHub Command Center #9 maintenance cycle; `/ai-intel-review` — recurring AI-tooling intelligence review),
   - **evaluation** (`/evaluate-tool` — head-to-head adopt-or-not verdict on a third-party tool/skill/service/playbook, ending in an ADR + re-open triggers).

Surface the right existing tool; don't reinvent what already exists.
