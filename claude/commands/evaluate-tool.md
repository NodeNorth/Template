---
description: Head-to-head evaluation of a third-party tool/skill/service/playbook against existing workspace capability — operationalizes the Third-Party Evaluation Rule and ends in a recorded verdict + re-open triggers.
---

Evaluate for adoption: **$ARGUMENTS**

Operationalizes the **Third-Party Evaluation Rule** (`~/.claude/docs/agent-system-evolution.md`). Use for any new skill, tool, CLI, MCP server, SaaS, marketplace plugin, or setup/integration playbook. The output is a **verdict**, not an install — never adopt or dismiss wholesale.

Do **not** run a third-party installer into Tier 1 (`~/.claude`) — ADR-0001 Rule 2. Don't import an auto-firing skill when a command captures the same value (Artifact-Type Rule).

## Steps

**1. Read the real source, not the pitch.**
Fetch the actual repo / `SKILL.md` / docs / source — not the README or the submitter's brief. For source on GitHub: `gh api <repo>/contents/<path> --jq .content | base64 -d` (quote URLs with `?`). For a live product, verify *current* state (version, pricing, deprecations, security history) via web search — your training may be stale. Marketing overstates; source reveals what a thing *is*.

**2. Map function → existing tool.**
For each claimed capability, name the workspace tool/agent/command/MCP that already does that job. Classify each: **full duplicate / partial overlap / genuine gap / inapplicable**. Check `~/.claude/agents/registry.yaml`, `~/.claude/commands/`, `~/.claude/docs/mcp-registry.md`, and the relevant project.

**3. Compare quality + mechanism, not just presence.**
A duplicate may still be better-authored or better-*maintained* (freshness). A gap may be genuine but **dormant** (no current surface to apply it to). State the delta honestly — including where the third party genuinely wins. Weigh: effectiveness, effort to adopt, ongoing cost (note if it's **separate API spend**, not the Claude plan), security/attack-surface, and maintenance burden.

**4. Check it against doctrine + reality.**
- Does it conflict with established conventions (folder layout, agent storage, PM stack, naming)? Verify **on-disk** rather than trusting the proposal.
- Security-sensitive (terminal/browser/file/network access, secrets, new auth, OAuth-broad scope)? Require a **`security-reviewer`** pass. Prefer a scoped CLI delegate over a broad-scope OAuth MCP (Cloudflare-MCP precedent).
- New agent proposed? Score the **4-of-10 gate**. New artifact? Apply the **Artifact-Type Rule** (least powerful type that fits; default = command).

**5. Extract the valued part into a workspace-controlled artifact.**
Vendor the genuinely-better content or mechanism into our own command/doc (attributed, version-pinned; prefer **live-fetch + offline-snapshot fallback** for external standards). Decline the wrapper/installer/sprawl.

**6. Record the verdict.**
Write an **ADR** (`~/.claude/docs/decisions/ADR-NNNN-*.md`, next number) or a decision note, with **re-open triggers** for dormant gaps so it isn't re-litigated.

## Output

```markdown
## Tool Evaluation — <name>
**Verdict:** ADOPT / EXTRACT / DEFER-GATED / DECLINE / REJECT  ·  **Confidence:** high/med/low

| Capability | Existing tool | Classification | Delta (where it wins / loses) |
|---|---|---|---|
| … | … | duplicate / overlap / gap / inapplicable | … |

**What to extract:** <vendored artifact, or "none">
**What to decline:** <wrapper / installer / conflicting structure>
**Security:** <attack surface; security-reviewer needed? Y/N>
**Cost:** <Claude plan / separate API spend / subscription>
**Re-open triggers:** <conditions that would flip the verdict>
```

## Rules
- Read source + verify current facts **before** verdict. No verdict from the pitch alone.
- Verify conflicts **on-disk**, not from the proposal's assumptions.
- Never run an installer into Tier 1; never adopt an auto-firing skill where a command suffices.
- Security-sensitive surfaces get a `security-reviewer` pass before any trial.
- End in a recorded ADR/decision note with re-open triggers — exemplars: **ADR-0005** (Vercel Labs), **ADR-0007** (Google Antigravity).
- For *deciding between options* use `/council` (paid, multi-engine); for *market/competitor* context use `/market-research`. This command is for *adopt-or-not* of a specific thing.
