---
description: Run the recurring your-org AI Tooling Intelligence review — scan official sources, evaluate candidates skeptically against the current workspace, and emit a weekly brief + proposed board issues. Default outcome is no adoption.
---

Run the **your-org AI Tooling Intelligence review** for: **$ARGUMENTS** (default = full weekly scan if no scope given).

Orchestrates existing tools — do **not** reinvent evaluation logic here:
- `/market-research` — scan for real updates (official docs, release notes, changelogs, active repos).
- `/evaluate-tool <name>` — head-to-head any candidate vs. current workspace capability (Third-Party Evaluation Rule).
- `/council` — multi-engine review for contested or high-impact calls only.
- `/render-repo <url>` — inspect a candidate repo's actual source before judging it.

This is the standing tracking loop behind board issue **"AI Intelligence: Weekly your-org tooling review"** (`topic:ai-intel`) on project #9.

## Operating rules
- **Skeptical by default.** Social media / Reddit = leads, not proof. Prefer official sources + repeatable tests.
- Compare every candidate against the current setup (`~/.claude/agents/registry.yaml`, `~/.claude/commands/`, `~/.claude/docs/mcp-registry.md`, `antigravity-policy.md`, the your-org repos).
- **Default decision is no adoption** unless value is clear and verified. Never auto-install / auto-merge. Recommend sandbox tests first. Keep the workspace lean.
- Claude Code + Codex are core; Gemini/Antigravity secondary unless clearly better for a task.
- Codex/Gemini usage is **separate API spend** — note it when relevant.

## Scope
Claude Code · Codex · Gemini / Antigravity · GitHub trending · Claude skills/commands · MCP servers ·
local your-org skills/agents · TDD/testing · security/permissions · performance/cost · docs & workspace cleanup.

## Steps
1. **Scan** the in-scope sources (or the `$ARGUMENTS` subset) for real updates since the last brief.
2. **Shortlist** candidates worth a look. Discard hype-only items immediately (log them in `rejected-tools.md` if they'll recur).
3. **Evaluate** each shortlisted candidate with `/evaluate-tool` (and `/council` if contested). Score 0–10; assign a verdict.
4. **Compare local vs available** — note duplicates, stale items, and genuine gaps in the local skill/command/MCP set.
5. **Write the brief** to Obsidian `06_Research/AI_Tools/weekly/YYYY-MM-DD-ai-tooling-brief.md` (copy `weekly/_TEMPLATE.md`).
6. **Update logs**: `watchlist.md`, `rejected-tools.md`, `recommended-upgrades.md` in `06_Research/AI_Tools/`.
7. **Propose board issues** — only for useful recommendations, tests, cleanup, or decisions. Apply labels
   (`topic:*`, `type:*`, `area:ai-agent`); set Work Type + Area. No issues for random news.
8. **Record decisions** — any actual adoption/removal becomes an ADR in `~/.claude/docs/decisions/` with re-open triggers.

## Decision gate (Research → Sandbox Test)
A candidate may only advance if it: solves a real your-org problem · has official/maintainer evidence ·
needs no broad unnecessary permissions · can be tested in isolation · has a rollback path · scores ≥ 7.0/10.

## Output
```markdown
## AI Tooling Intelligence Brief — YYYY-MM-DD
**Executive summary:** <3 bullets>  ·  **Workspace complexity:** Cleaner / Same / More complex

| Rank | Candidate | Category | Score | Source | Evidence | Verdict |
|---:|---|---|---:|---|---|---|

**Top 3 recommended actions:** …
**Rejected / watchlisted:** …
**Local vs available:** <duplicates / stale / gaps>
**Security & bloat review:** <excess permissions, duplicate capability, items to remove>
**Proposed board issues:** <title · labels · priority · verdict>  (or "none this week")
**Final recommendation:** No changes / Docs only / Test one / Adopt one / Remove-merge / Escalate
**Next review:** YYYY-MM-DD
```

## Rules
- Reuse `/evaluate-tool`, `/council`, `/market-research`, `/render-repo` — don't duplicate their logic.
- No verdict from a pitch alone; read real source + verify current facts first.
- New artifact? Artifact-Type Rule (default = command). New agent? 4-of-10 gate. Security-sensitive? `security-reviewer` pass.
- Create issues only for useful work; close rejected candidates with a reasoning comment.
