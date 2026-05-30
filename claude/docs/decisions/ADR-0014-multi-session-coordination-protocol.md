# ADR-0014 — Multi-Session Orchestrator Protocol: Extract + Improve

- **Status:** Accepted (2026-05-25)
- **Deciders:** User (owner) + orchestrator
- **Relates to:** ADR-0005 (Third-Party Evaluation Rule), ADR-0004 (token-gated queue + cross-engine failover — the layer this builds on), ADR-0011 (origin of the `block-dangerous-bash` hook, whose re-open trigger this ADR satisfies), ADR-0001 (Tier-1 stays git-tracked, no installer writes).
- **Update (2026-05-26):** the `block-dangerous-bash` PreToolUse hook is now **wired into `settings.json` and verified live** — allow-path passes and a `mkfs.ext4 /dev/null` deny-probe was blocked end-to-end with the handler's reason. This closes the ADR-0011/0014 hook-wiring re-open trigger.

## Context

A large "your-org Claude Code Multi-Session Orchestrator Protocol" was supplied (worktrees,
file/system locks, claim protocol, session registry, heartbeats, tmux monitoring, per-task files,
orchestrator/worker/monitor prompts, helper scripts). It was written **without knowledge of the
existing `~/.claude/` operating system**, which already implements ~60% of it — and implements the
overlapping parts *better* (token-gated cross-session `queue.sh`/`queue-gate.sh`, the `orchestrator`
agent + 15 scored agents, a partial risk deny-list, and the security-reviewed `block-dangerous-bash`
proposal from ADR-0011).

Two facts made this more than a routine decline: (1) the protocol **correctly identifies a real,
unfilled gap** — no cross-session safety (claims, file/system locks, live heartbeats, orphan
recovery); and (2) that gap maps to a **pain already hit in practice** ("≥5 sessions racing the git
index", recorded in memory). Three environment assumptions in the protocol do **not** hold here:
your-org is **9 repos** (so per-repo `.orchestrator/` ×9 is wrong), **tmux is not installed**, and
the workspace already uses `_agent-worktrees/<repo>/<task>` (not `.claude/worktrees/`).

Applying the **Third-Party Evaluation Rule** (ADR-0005): map each element to the existing tool,
extract only the genuine delta, adapt to the real environment, record the verdict.

## Decision

| Protocol element | Decision | Rationale |
|---|---|---|
| Task queue / statuses | **DECLINE (use existing)** | `queue.sh`+`queue-gate.sh` is richer (token-gating, dependency/parallel groups, cross-engine failover). A parallel `.orchestrator/queue/` would split the source of truth. |
| Orchestrator / Worker / Monitor **prompts** | **DECLINE (reference existing)** | `orchestrator.md` is far more developed; duplicating prompts guarantees drift. Monitor becomes `session-status.sh` + `/sessions`, not a long prompt. |
| Sub-agent roles (Scout/Code/Test/Review/Security/UI/Docs) | **DECLINE (map to existing)** | Already covered by Explore, code-editor, qa-test-runner, code-reviewer, security-reviewer, website-designer, documentation-writer. |
| Per-repo `.orchestrator/` ×9 | **DECLINE / ADAPT** | Coordination state lives once under `~/.claude/queue/coord/` (cross-repo; correct home for system locks + session registry). |
| tmux-based monitoring | **DECLINE / ADAPT** | tmux not installed; liveness comes from session pids (`kill -0`) + heartbeats, no tmux dependency. |
| **Cross-session file + system locks** | **EXTRACT** | Genuine gap; highest value. `session-lock.sh` — atomic mkdir lock (reusing `recipe-runner.sh` pattern), TTL + dead-pid reclaim. System locks (cloudflare/proxmox/deploy/secrets/github-actions/git-index) prevent concurrent infra edits. |
| **Queue WP claims** | **EXTRACT** | `session-claim.sh` — one live session owns a WP; reclaimable when the holder dies. |
| **Session registry + heartbeats** | **EXTRACT** | `session-heartbeat.sh` + `session-status.sh` add activity/phase + liveness on top of the static Claude session JSON. |
| **Orphan recovery** | **EXTRACT (improvement)** | `--reap` releases locks/claims held by dead sessions (verified via `kill -0`). Fills the protocol's named "orphan task recovery" gap. |
| **Pre-flight conflict check** | **EXTRACT (improvement)** | `session-preflight.sh` — file-lock / git-index-lock / stale `.git/index.lock` / same-repo live-session checks. Directly targets the git-index-race pain. |
| **Worktree-per-task** | **EXTRACT / ADAPT** | `worktree-task.sh` formalizes the existing `_agent-worktrees/` convention + seeds TASK_PLAN/SESSION_LOG/CHANGE_SUMMARY. |
| `/sessions` command + `workspace-check.sh` section | **EXTRACT (improvement)** | Command-first visibility; multi-session state folded into the daily check. |
| Risk-command detection | **RECONCILE → finish ADR-0011 hook** | Built `block-dangerous-bash.sh` + 37-case fixture suite (all pass). Wiring still gated on explicit owner approval of the `settings.json` diff. |
| A "session-coordinator" agent | **DECLINE** | Scores ~2/10 on the 4-of-10 gate (safety + repeat-use only) → script + process + command (consistent with ADR-0003/0008/0010/0012). |

**Build executed this session:** `lib/coord-common.sh`, `session-lock.sh`, `session-claim.sh`,
`session-heartbeat.sh`, `session-status.sh`, `session-preflight.sh`, `worktree-task.sh` (+ 3
templates), `/sessions` command, `workspace-check.sh` multi-session section, `block-dangerous-bash.sh`
+ fixtures (Codex-built, independently re-verified), this ADR, an orchestrator doctrine section, and
`runbooks/multi-session-coordination.md`. No new agent. `settings.json` **not** changed (hook gated).

## Expected Performance Evaluation

| Extraction | Expected effectiveness | Workflow impact | Effort | Ongoing cost | Confidence |
|---|---|---|---|---|---|
| file/system locks | **High** | Stops two live sessions editing the same file or operating the same infra system — the core gap | Med (one script + lib) | Low | High |
| orphan reaper | **High** | A crashed session no longer wedges a lock/claim forever | Low | ~zero | High |
| pre-flight check | **Med-High** | Catches the git-index-race class before it happens | Low | Low | Med |
| claims | **Med** | Prevents duplicate work pickup across sessions; advisory layer over the queue | Low | Low | Med |
| worktree-task helper | **Med** | Lowers friction of the already-correct `_agent-worktrees/` isolation pattern | Low | Low | High |
| dangerous-bash hook (if wired) | **High** | Boundary-level enforcement of destructive-command doctrine | Med (done; awaiting wiring approval) | Low (FP tuning) | Med |
| Adopting the protocol wholesale | **Negative** | Parallel queue + per-repo ×9 + tmux dep + duplicate prompts → drift + maintenance burden | — | High | High |

**Headline:** the cooperation layer (locks/claims/heartbeats/orphan-recovery/preflight) is the real
prize; the protocol's queue, prompts, agent roles, and per-repo/tmux assumptions are redundant or
wrong for this environment. The supplied protocol was a good *requirements* document; its *mechanism*
did not fit.

## Consequences

**Positive:** first real cross-session safety net (no more silent same-file / same-infra / git-index
collisions); crashed sessions self-heal via reaping; visibility via `/sessions` + the daily check; the
ADR-0011 hook reaches fixture-complete. All Tier-1, git-tracked, reversible, no new agent, no new
maintenance daemon.

**Negative / trade-offs:** the layer is **cooperative, not enforced** — it only protects sessions
that call the scripts (the orchestrator/worker doctrine must drive adoption; it is not a security
boundary). Session self-identification relies on a parent-process-chain walk to the `claude` pid
(robust in practice, with a `$COORD_SESSION` override) and degrades to a newest-busy-session fallback
if the walk fails. The dangerous-bash hook stays *chosen-not-enforced* until the wiring approval.

**Re-open triggers:**
- **Unattended queue draining** (Phase-3 `queue-runner.sh`) — only if autonomous multi-session
  dispatch is ever approved; today's layer is interactive/cooperative.
- **Claim-aware `queue.sh next`** — if duplicate WP pickup across sessions actually occurs, wire the
  lock check into queue admission (currently optional/deferred).
- **Dangerous-bash hook wiring** — ✅ DONE: wired into `settings.json` + verified live 2026-05-26 (owner-approved; `mkfs.ext4 /dev/null` deny-probe blocked end-to-end).
- **tmux adoption** — if tmux is later installed and richer terminal capture is wanted.

## Verification

- All seven coordination scripts exercised: acquire → block-from-other-session → self-refresh →
  release → stale/dead reclaim → reap; preflight PASS (exit 0) and CONFLICT (exit 3); worktree
  start/list/clean against a throwaway repo. All correct.
- Hook independently re-verified: deny/ask/allow spot checks, clean JSON-only stdout, loud fail-open,
  37/37 self-test. **Wired into `settings.json` + verified live 2026-05-26** (config present; allow-path passes; `mkfs.ext4 /dev/null` deny-probe blocked end-to-end).
- `agent-registry-check.sh` stays clean (no agent change).
- No secrets introduced; secret-scan + `git status` before any commit; commit by explicit path; no push without explicit instruction.
