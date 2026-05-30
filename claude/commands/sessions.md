---
description: Read-only multi-session monitor — show live Claude/Codex sessions, held file/system locks, queue claims, and orphaned state (locks/claims held by dead sessions), then recommend reaping if needed. Thin wrapper over session-status.sh; the no-tmux replacement for the protocol's Terminal Monitor.
---

Show the current multi-session coordination state and flag conflicts/orphans.

This is the **visibility** front end for the multi-session coordination layer (ADR-0014). It does
not interrupt, kill, or control sessions — it observes, summarizes, and recommends. Per the
protocol's monitor doctrine: *prefer visibility over interruption.*

## Steps

**1. Roll up the state.**
```bash
~/.claude/scripts/session-status.sh
```
This reports: live sessions (pid + heartbeat phase + cwd), held file/system locks (with TTL
remaining + stale flag), queue claims, and an orphan summary.

**2. Interpret.**
- **Live sessions sharing a repo** → call out a potential collision; recommend `session-preflight.sh`.
- **Locks near TTL expiry / marked STALE** → note them.
- **Orphans present** (locks/claims held by dead sessions) → recommend the reap below.

**3. Reap orphans only when there are any** (releases state held by *dead* sessions; never touches
a live session's locks/claims):
```bash
~/.claude/scripts/session-status.sh --reap
```

**4. (Optional) machine-readable** for scripting/automation:
```bash
~/.claude/scripts/session-status.sh --json
```

## Output

```markdown
## Sessions — <N live, M locks, K claims>
**Live sessions:** <id (phase, cwd)> …
**Locks:** <type:key — holder, ttl_left> … (or "none")
**Claims:** <wp — holder> … (or "none")
**Orphans:** <none ✓ | N locks + K claims held by dead sessions → reap recommended>
**Conflicts:** <none | two live sessions in <repo>: run session-preflight.sh before editing>
**Recommended action:** <single next step>
```

## Rules
- Read-only by default. Reaping only removes state held by **dead** sessions (verified via `kill -0`).
- Never kill, interrupt, or merge another session's work. Prefer reporting over control.
- Before editing in a repo where another live session is active, run
  `session-preflight.sh <repo> [files…]` first.
- This complements `queue.sh stats` (work backlog) — `/sessions` is about *who is active and what
  is locked right now*.
