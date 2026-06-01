# Runbook — Multi-Session Coordination

Operator procedure for running multiple live Claude/Codex sessions against the same workspace
without collisions. Implements the coordination layer from **ADR-0014**. Replaces the supplied
protocol's long Orchestrator/Worker/Monitor prompts with the workspace's existing
`orchestrator.md` doctrine + these scripts.

**Principle:** cooperative, not enforced. The locks/claims only protect sessions that call them.
Liveness comes from session pids (`kill -0`) + heartbeats — no tmux. State lives in
`~/.claude/queue/coord/` (`locks/`, `claims/`, `heartbeats/`).

---

## Scripts (all in `~/.claude/scripts/`)

| Script | What it does |
|---|---|
| `session-lock.sh` | `acquire\|release\|list\|reap <file\|system> <key>` — file/system locks, TTL + dead-holder reclaim |
| `session-claim.sh` | `claim\|release\|list\|reap <wp-id>` — one live session owns a queue WP |
| `session-heartbeat.sh` | `beat [--phase P --cmd C]` / `show [--json]` — activity + liveness |
| `session-status.sh` | `[--json\|--reap]` — unified read-only monitor + orphan reaper |
| `session-preflight.sh` | `<repo> [files…]` — pre-edit conflict check (exit 3 = conflict) |
| `worktree-task.sh` | `start\|list\|clean` — one task = one worktree under `_agent-worktrees/` |
| `lib/coord-common.sh` | shared lib (self-session resolution, liveness, JSON) — sourced, not run |

Session identity is resolved by walking the parent-process chain to the `claude` pid in
`~/.claude/sessions/*.json`. Override with `COORD_SESSION=<id>` (e.g. in tests / non-interactive).

---

## Worker SOP (each session, per task)

1. **Isolate** — create a worktree for the task:
   ```bash
   worktree-task.sh start ~/Projects/your-org/<repo> <TASK-ID> <short-name>
   cd ~/Projects/your-org/_agent-worktrees/<repo>/<TASK-ID>-<short-name>
   ```
2. **Claim the work** (so no other session picks it up):
   ```bash
   session-claim.sh claim <TASK-ID> --note "<repo> <short-name>"
   ```
3. **Pre-flight before editing**:
   ```bash
   session-preflight.sh ~/Projects/your-org/<repo> path/to/file1 path/to/file2
   # exit 0 = clear; exit 3 = conflict → coordinate, do not force
   ```
4. **Lock shared resources** you will write (skip for files only you touch in your own worktree):
   ```bash
   session-lock.sh acquire file path/to/shared-file
   session-lock.sh acquire system cloudflare        # before any Cloudflare op
   session-lock.sh acquire system "git-index:<repo>"  # before committing in a shared checkout
   ```
5. **Heartbeat** as you change phase (optional but feeds the monitor):
   ```bash
   session-heartbeat.sh beat --phase implementing --cmd "editing X"
   ```
6. **Release** when done (locks + claim):
   ```bash
   session-lock.sh release system cloudflare
   session-lock.sh release file path/to/shared-file
   session-claim.sh release <TASK-ID>
   ```
7. **Clean up** the worktree after merge (branch is preserved):
   ```bash
   worktree-task.sh clean ~/Projects/your-org/<repo> <TASK-ID> <short-name>
   ```

## System-lock targets (single-owner operations)

Acquire the matching `system` lock before, release after:

| Key | Use before |
|---|---|
| `cloudflare` | DNS / Workers / tunnel changes |
| `proxmox` | example-hypervisor / VM / LXC operations |
| `github-actions` | workflow edits / runs |
| `deploy` | any deployment |
| `secrets` | Secrets-manager / credential operations |
| `git-index:<repo>` | committing in a checkout another session may also commit in |

---

## Monitor SOP (visibility, never control)

- Quick view: **`/sessions`** (or `session-status.sh`). Shows live sessions, locks, claims, orphans.
- Machine-readable: `session-status.sh --json`.
- The daily `workspace-check.sh --scope daily` now includes a **Multi-Session Coordination** section.
- **Reap orphans** (state held by dead sessions) when flagged:
  ```bash
  session-status.sh --reap
  ```
  Reaping only removes locks/claims whose holder pid is dead (verified via `kill -0`) — it never
  touches a live session's state.
- Prefer visibility over interruption. Never kill, merge, or deploy from the monitor.

---

## Failure modes & recovery

| Symptom | Cause | Recovery |
|---|---|---|
| `BLOCKED … held by live session` | another live session holds it | wait, coordinate, or pick different work |
| Lock/claim shows **STALE/DEAD** | holder session crashed | `session-status.sh --reap` |
| Lock won't reclaim though holder is gone | pid reused by another process (rare) | `session-lock.sh release <type> <key> --force` |
| `session-preflight` exit 3 on `.git/index.lock` | crashed git op | confirm no git running, then `rm <repo>/.git/index.lock` |
| Wrong self-session resolved | unusual process tree | export `COORD_SESSION=<id>` for the session |

---

## Dangerous-command hook (related, gated)

`block-dangerous-bash.sh` (+ `block-dangerous-bash.fixtures.sh`) is a fixture-complete PreToolUse
guard (ADR-0011 / ADR-0014) that is **not wired** until the owner approves the `settings.json` diff.
It is independent of the coordination layer. See `docs/proposals/block-dangerous-bash-hook.md`.
