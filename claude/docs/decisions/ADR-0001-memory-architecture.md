# ADR-0001: Memory & Knowledge Architecture (Three-Tier, Collision-Safe)

## Status

**Accepted** — ratified 2026-05-25 (User). The three-tier architecture is live: Open Choices
O1/O2 were resolved by reality (the existing `~/Projects/your-org/Obsidian/` vault is adopted as
Tier 3 — see Addendum), and the lean stack (qmd) is implemented per ADR-0002. **F2 closed 2026-05-25**:
the vault `00_System/MEMORY_POLICY.md` now encodes rules 1–7 + AI-first note conventions (points
read-first anchors at existing `wiki/hot.md`/`index.md`/Tier-2 rather than a duplicate facts file).

## Context

A 2026-05-24 recommendation proposed an Obsidian-based AI memory stack (obsidian-skills, obsidian-second-brain, obsidian-mind, claude-obsidian, later pgvector/Qdrant). Repo verification (ADR companion findings, 2026-05-25) confirmed all candidates are real and non-malicious **but** surfaced a structural problem the proposal missed:

- The workspace already runs a hardened operational memory system at **`~/.claude`** (git-tracked: `agents/`, `registry.yaml`, `agent_scorecards.md`, `AGENTS.md`, `CLAUDE.md`, `scripts/`, `plans/`, `docs/`).
- Claude Code keeps **native cross-session memory** at `~/.claude/projects/.../memory/MEMORY.md` (user profile, your-org context, feedback prefs — 168 lines, compact and current).
- `~/.codex/AGENTS.md` and `GEMINI.md` carry per-tool instructions.
- **The candidate tools collide with this.** `obsidian-second-brain`'s `install.sh` writes into `~/.claude/commands/` and `~/.claude/skills/`. `obsidian-mind` and `claude-obsidian` each ship their own `CLAUDE.md` / `AGENTS.md` / `GEMINI.md` that would override the existing ones.

Without a defined boundary, adopting any of these would clobber or duplicate the workspace hardened this session. This ADR sets that boundary so a knowledge vault can coexist safely.

## Decision

Adopt a **three-tier memory architecture** with strict per-tier ownership and a **one-source-of-truth-per-fact** rule.

```text
TIER 1 — Operational / agent config        TIER 2 — Native cross-session memory
~/.claude/  (git repo A)                    ~/.claude/projects/.../memory/MEMORY.md
Owner: orchestrator                         Owner: Claude Code native + /session-feedback
agents, registry, scorecards,               identity, profile, feedback prefs,
AGENTS.md, CLAUDE.md, scripts,              project context. Compact. Canonical "what
doctrine, plans. Curated.                   Claude remembers about User."
          \                                        /
           \   cross-reference, never duplicate   /
            \                                     /
             ▼                                   ▼
TIER 3 — Knowledge vault   (NEW: separate dir, git repo B — e.g. ~/Projects/your-org-Vault)
Owner: human (User) + scoped agent writes
project knowledge, ADRs, daily logs, research, immutable raw/, references.
obsidian-skills installed HERE. Secrets NEVER here.
```

### Collision-avoidance rules (the core of this ADR)

1. **Separation:** The vault is a **separate directory and separate Git repo** from `~/.claude`. Never nested. `~/.claude` ≠ vault.
2. **No installer writes to Tier 1:** Tools whose installers write into `~/.claude` (e.g. `obsidian-second-brain`) are **not** adopted by running their installer. Desired commands/skills are cherry-picked, reviewed, and registered via the **agent-system-evolution** process (`~/.claude/docs/agent-system-evolution.md`). Tier 1 stays curated and git-clean.
3. **Bundled config defers, never overrides:** A vault may carry a *project-level* `CLAUDE.md`/`AGENTS.md` scoped to the vault, but it must **defer** to user-level `~/.claude` config — it may add vault-specific context, never redefine the agent system, routing, or safety rules. On adopting any tool, strip/neutralize bundled config that contradicts Tier 1.
4. **One source of truth per fact:** operational facts → Tier 1; identity/feedback/project-context → Tier 2; knowledge/research/decisions → Tier 3. Link by reference (path or wikilink); **never copy** a fact across tiers.
5. **Secrets:** runtime-injected keys or references only; Infisical is the recommended default and 1Password is supported. No secrets in any tier. The vault inherits the same `check_secrets` + Rule-1-style redaction discipline applied to `ssh-operator` session logs.
6. **Independent Git discipline:** each repo has its own history; pre/post-AI-change commits per the proposal's checkpoint pattern.
7. **ADRs live in Tier 3 going forward** (vault `decisions/`), EXCEPT decisions about the agent system / `~/.claude` itself, which stay here in `~/.claude/docs/decisions/`. (This ADR is the latter type.)

## Consequences

**Positive**
- Vault can grow without ever touching the agent config.
- Third-party tools become opt-in, reviewed, and registered — no surprise writes into `~/.claude`.
- Secrets contained; identity memory stays canonical and compact.
- Clear answer to "where does this fact live?"

**Costs / negatives**
- Cross-tier linking needs discipline — a `PROJECT_INDEX.md` in the vault should point back to Tier-1/Tier-2 anchors.
- Two (later three) Git repos to maintain.
- Cherry-picking commands from `obsidian-second-brain` is more work than running its installer (but keeps Tier 1 clean).

**Follow-ups** (become tasks if this ADR is accepted)
- F1: create the vault (path/name per Open Choices), `git init`, scaffold structure, install `obsidian-skills` **into the vault only**.
- F2: write `_system/MEMORY_POLICY.md` in the vault encoding rules 1–7 above.
- F3: decide which (if any) `obsidian-second-brain` commands to register into Tier 1 via agent-system-evolution.
- F4: extend the Friday/weekly health check to cover both repos + a `check_secrets` pass on the vault.
- F5: pgvector/Qdrant deferred to a future ADR — not in scope here.

## Open Choices (need User)

| # | Choice | Recommendation |
|---|---|---|
| O1 | Vault root path + name | `~/Projects/your-org-Vault/` (sits with your other Projects; clear name) |
| O2 | Vault = its own Git repo, or subdir of an existing repo? | **Its own repo** (separate history, separate access, no entanglement with code repos) |
| O3 | Adopt any `obsidian-second-brain` commands into Tier 1? | Defer — start with `obsidian-skills` in the vault only; revisit after Phase 1 proves the structure |
| O4 | Tier-3 ADR numbering vs Tier-1 | Keep separate sequences: `~/.claude/docs/decisions/ADR-NNNN` (agent system) vs `<vault>/decisions/ADR-NNNN` (knowledge) |

## Addendum — 2026-05-25 (post-recon correction)

Phase-1 recon found that the "ungoverned, non-Git Obsidian folder" premise (from stale memory) is **false**. `~/Projects/your-org/Obsidian/` is already a **mature Tier-3 vault**: own Git repo (clean, on `main`), 298 files / 2.5 MB, PARA structure (`00_System`, `02_Projects`, `04_Decisions`, `06_Research`, `99_Changelog`…), secret-hygiene `.gitignore` (`.env`/`*.pem`/`*.key`/`*secret*` excluded), and **already under daily Codex maintenance** (`00_System/Codex/daily-doc-maintenance-prompt.md`).

**Corrected decisions:**
- **O1/O2 resolved by reality:** the vault already exists at `~/Projects/your-org/Obsidian/` and is already its own Git repo. **Do NOT create `~/Projects/your-org-Vault/`. Do NOT migrate.** Adopt the existing vault as Tier 3.
- Tier-3 already satisfies rules 1 (separate dir + repo), 5 (secret hygiene present), 6 (independent Git history). 
- Remaining Phase-1 work shrinks to **layering the lean stack onto the existing vault**: `obsidian-skills` + `@tobilu/qmd` MCP — and only with explicit go-ahead, since the vault is actively Codex-maintained.
- Vault ADRs (rule 7) go in the existing `04_Decisions/` (currently empty).

## Review Date

2026-06-25, or after Phase-1 vault setup completes — whichever comes first.

## Provenance

- Repo verification findings: session 2026-05-24/25 (orchestrator, via `gh api`, no code executed).
- Source proposal: "AI Memory & Obsidian Workspace Recommendation" (User, 2026-05-24).
- Related: `~/.claude/docs/agent-system-evolution.md` (Tier-1 change process).
