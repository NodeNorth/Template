# Runbook: Weekly Memory & Vault Maintenance

## Overview

This workspace runs a **three-tier memory model** (see [`ADR-0001: Memory & Knowledge Architecture`](../decisions/ADR-0001-memory-architecture.md)):

- **Tier 1** — Operational / agent config at `~/.claude/` (git repo A). Owner: orchestrator.
- **Tier 2** — Native cross-session memory at `~/.claude/projects/.../memory/MEMORY.md`. Owner: Claude Code native + `/session-feedback` command.
- **Tier 3** — Knowledge vault at `~/Projects/your-org/Obsidian/` (git repo B, separate history). Owner: User + scoped agents. **Already under daily Codex maintenance** via launchd job `is.your-org.codex-daily-obsidian-maintenance` (runs `qmd update && qmd embed` at end of cycle).

The qmd index (at `~/.qmd/your-org-vault/.qmd/index.sqlite`) is shared by Claude Code and Codex against the same vault collection.

**Full context:** [`ADR-0002: Third-Party Memory Tooling`](../decisions/ADR-0002-third-party-memory-tooling.md) · [`ADR-0003: Memory/Vault Workflow — No Specialist Agent`](../decisions/ADR-0003-memory-workflow-no-specialist-agent.md).

---

## Weekly Checklist

**Run as part of `orchestrator` workspace review. Estimated time: 5 min.**

### 1. Vault Health Check

```bash
~/.claude/scripts/vault-health.sh
```

**Interpret exit codes:**
- `0` — Healthy (index fresh, no stale secrets, vault Git clean).
- `1` — Warnings (index >1 day stale, or git uncommitted changes; non-blocking if explainable).
- `2` — Bad usage (secrets detected in vault file names, or critical Git issues; investigate immediately).

**Expected output:** brief summary of index age, vault Git status, and secret-name scan results.

### 2. Confirm qmd Index Freshness

After running `vault-health.sh`:
- If index age is **< 24h**, no action needed.
- If **≥ 24h**, verify the daily Codex job ran:
  - Check `~/.qmd/your-org-vault/.qmd/index.sqlite` **modified time** (should be yesterday or today).
  - Check `~/Projects/your-org/Obsidian/` for a recent commit from Codex (launchd job signed by `is.your-org.codex-daily-obsidian-maintenance`; often contains `qmd embed` or vault edits in the message).
  - If both are stale (>1 day), alert — the Codex job may be broken or disabled.

### 3. Confirm Vault Git is Clean & Committed

```bash
cd ~/Projects/your-org/Obsidian/
git status
git log --oneline -5
```

- **Expected:** working tree clean, most recent commit from Codex (or User if edited manually).
- **If uncommitted changes:** decide whether they're intended (e.g., daily note being written) or stale edits. Commit or discard.
- **If Codex commits are stale (>24h):** investigate whether the job is running.

### 4. Secret-Name Scan

`vault-health.sh` already does this, but manually spot-check if paranoid:

```bash
cd ~/Projects/your-org/Obsidian/
find . -type f \( -name '*secret*' -o -name '*.env' -o -name '*.pem' -o -name '*.key' -o -name '*password*' \)
```

**Expected:** no results (vault `.gitignore` excludes these; they should never exist in-repo).

### 5. Spot-Check Daily Codex Job Status

```bash
# See if the job is registered and when it last ran:
launchctl list | grep is.your-org.codex-daily-obsidian-maintenance

# View recent runs (macOS):
log show --predicate 'process == "launchd"' --level debug | grep is.your-org.codex-daily-obsidian-maintenance | tail -5
```

**Expected:** job is `loaded`, most recent run is within the last 24h.

If the job is missing or disabled, escalate to the `orchestrator` — the job may need to be re-registered or debugged.

### 6. Verify MCP Index is in Sync

Both Claude Code and Codex should point at the same index:

```bash
# Verify INDEX_PATH is set in both:
echo "Claude Code MCP:" && cat ~/.claude.json | grep -A5 qmd-your-org
echo "Codex MCP:" && cat ~/.codex/config.toml | grep -A3 qmd-your-org
```

**Expected:** both have `INDEX_PATH=~/.qmd/your-org-vault/.qmd/index.sqlite` (or identical path).

---

## Monthly / Ad-Hoc

### Manual Re-Index (if Needed)

The daily Codex job runs `qmd update && qmd embed` automatically. **Manual re-index is only needed if:**
- Index is confirmed stale after checking the Codex job status.
- A large vault edit was made and you want immediate re-index (don't wait for the daily job).

```bash
cd ~/.qmd/your-org-vault
qmd update
qmd embed
```

**Time: ~30 sec for update + 2–3 min for embed (depending on new docs).**

### Inspect Index Metadata

```bash
qmd status
```

**Shows:** collection paths, doc count, embedding coverage, index path. Useful for debugging stale-index issues.

---

## Deferred / Open Items

(Tracked in ADR follow-ups.)

1. ✅ **`MEMORY_POLICY.md` in vault `00_System/`** (ADR-0001 follow-up F2) — **DONE 2026-05-25.**
   - Encodes the three-tier rules + AI-first note conventions; points read-first anchors at the existing `wiki/hot.md` / `wiki/index.md` / Tier-2 `MEMORY.md` (no duplicate "critical facts" file, per ADR-0001 rule 4).
   - File: `~/Projects/your-org/Obsidian/00_System/MEMORY_POLICY.md`.

2. **vsearch / MCP `vec` cold-start test** (ADR-0002 open item)
   - Whether the MCP `vec` tool depends on the 1.28 GB `qmd-query-expansion-1.7B` model (like CLI `vsearch` does) is unverified.
   - Blocked on session restart to expose MCP tools in-session.
   - Decision: re-add the 1.28 GB model vs. pin an embedding-only path deferred until tested.

---

## Owner & Cadence

- **Owner:** `orchestrator`, run during **weekly workspace review**.
- **Cadence:** Friday (or your weekly review cycle).
- **Cross-reference:** `~/.claude/scripts/workspace-check.sh --scope weekly` (if/when that script is created — currently a planned artifact).
- **Time budget:** 5 min (mostly reading status output).

If any check returns `2` (bad usage), investigate immediately and escalate before end-of-week.

---

## Quick Reference: Exit Codes for `vault-health.sh`

| Code | Meaning | Action |
|---|---|---|
| `0` | Healthy | No action needed. |
| `1` | Warnings | Index >24h old or uncommitted vault changes. Verify Codex job ran; commit or discard edits. |
| `2` | Bad usage | Secrets detected in file names, or critical Git error. Investigate and fix immediately. |

---

## Related Documentation

- **Architecture:** [`ADR-0001`](../decisions/ADR-0001-memory-architecture.md) | **Tooling:** [`ADR-0002`](../decisions/ADR-0002-third-party-memory-tooling.md) | **Workflow:** [`ADR-0003`](../decisions/ADR-0003-memory-workflow-no-specialist-agent.md)
- **Agent System Evolution:** [`~/.claude/docs/agent-system-evolution.md`](../agent-system-evolution.md)
- **Session Feedback:** `~/.claude/commands/session-feedback.md` (Tier-2 memory capture)
