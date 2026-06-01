# WORKFLOWS

Core workflows built into this Claude Code operating system template.

Cross-references: [AGENTS.md](AGENTS.md) | [SCRIPTS.md](SCRIPTS.md) | [WORKSPACE-STRUCTURE.md](WORKSPACE-STRUCTURE.md) | GETTING-STARTED.md | ARCHITECTURE.md | CUSTOMIZE.md

---

## 1. Orchestrator-First Task Loop

Every non-trivial task starts by calling the `orchestrator` agent. The loop is:

1. **Restate the goal** — confirm scope and inputs.
2. **Clarify** — ask questions when missing info would affect paths, risk, or success criteria.
3. **Classify** — assign complexity (L1–L4) and risk (Low / Medium / High / Critical).
4. **Create a Task Ledger** — list WPs, agents, verification steps.
5. **Select agents / models / tools** — cheapest capable route (see [AGENTS.md](AGENTS.md)).
6. **Define verification** — what proves the task is done.
7. **Execute or delegate** — fan out to subagents or scripts.
8. **Review outputs** — orchestrator never delegates the final check.
9. **Update logs / registries** — close the loop in `CHANGELOG.md`, queue, scorecards.
10. **Return a concise result** — task is closed only after verification passes.

### Complexity levels

| Level | Description | Examples |
|-------|-------------|---------|
| L1 | Single-step, trivial | Fix a typo, answer a fact |
| L2 | Multi-step, contained scope | Write a script, update a config |
| L3 | Multi-file or multi-agent | Refactor a module, write a runbook set |
| L4 | Cross-system, production, or irreversible | Deploy, credential rotation, data migration |

L1 tasks may skip the orchestrator. L2+ require a plan before execution.

### Risk levels

`Low` — fully reversible, no external impact. `Medium` — affects other components but recoverable. `High` — production-adjacent, data, secrets. `Critical` — irreversible, financial, auth, prod data.

High and Critical tasks require an explicit approval request (plan + risk list + rollback plan) before execution.

---

## 2. Task Queue and Token Gating

### Purpose

Work packages (WPs) wait in a persistent queue until the token gate admits them. This prevents expensive model calls during constrained windows and enables parallel fan-out.

### The three tools

| Script | Role | Read-only? |
|--------|------|-----------|
| `scripts/queue-gate.sh` | Reads current spend across Claude / Codex / Gemini; derives Green/Yellow/Red state and admissible tier set | Yes |
| `scripts/queue.sh` | Adds, lists, advances, and completes WPs in `queue/queue.yaml` | `add/update/done` mutate; rest read-only |
| `scripts/token-check.sh` | Broader token status, burn-rate projections, per-scope breakdowns | Yes |

### Gate states

| State | When | Admissible tiers |
|-------|------|-----------------|
| Green | Normal spend / burn | All: script, haiku, sonnet, opus, codex, gemini |
| Yellow | Elevated spend or burn | All (advisory — watch burn rate) |
| Red | High spend or projection exceeds ceiling | script, haiku, sonnet, codex, gemini — opus deferred |

### Adding a work package

Decompose L2+ tasks into WPs before queueing. Each WP declares the files it will touch (`--paths`) so the gate can prevent same-file conflicts in a parallel wave.

```bash
scripts/queue.sh add \
  --title "Write module validator" \
  --owner orchestrator \
  --tier sonnet \
  --engine claude \
  --priority P1 \
  --risk med \
  --paths src/validator.py,tests/test_validator.py \
  --depends WP-20260525-001 \
  --desc "Optional longer description"
```

Valid `--tier` values: `script` `haiku` `sonnet` `opus` `codex-gpt-5.5`
Valid `--priority` values: `P1` (now) `P2` (soon) `P3` (later)

### Wave dispatch (interactive drain)

```bash
# 1. Check gate state
scripts/queue-gate.sh

# 2. See what is waiting
scripts/queue.sh list --status waiting-tokens
scripts/queue.sh list --status waiting-user

# 3. Get the full next dispatchable wave
scripts/queue.sh ready
# Output example:
#   WAVE (2 WPs, gate=GREEN, cap=5) — dispatch together:
#     -> WP-20260525-002  [P1]  code-editor@sonnet  title='Add validator'
#     -> WP-20260525-003  [P2]  documentation-writer@haiku  title='Update README'

# 4. Dispatch the wave; verify each result; mark done
scripts/queue.sh done WP-20260525-002
scripts/queue.sh done WP-20260525-003

# 5. Re-run ready for the next wave; repeat until "none"
scripts/queue.sh ready
```

`ready` returns every WP whose dependencies are satisfied, tier is admissible under the current gate, parallel cap is not exceeded (Green ≤5 / Yellow ≤3 / Red =1), and whose `--paths` do not collide with another WP in the same wave. Conflicting WPs are listed as deferred with a reason.

### Cross-engine failover

Declare a fallback tier when a WP's primary engine may be constrained:

```bash
scripts/queue.sh add --title "Repo-wide refactor" \
  --tier codex-gpt-5.5 --engine codex \
  --fallback-tier opus --fallback-engine claude \
  --priority P1 --risk med
```

The wrappers `scripts/codex-delegate.sh` and `scripts/gemini-delegate.sh` emit **exit 5** when they detect an exhaustion signature (rate limit / quota / `RESOURCE_EXHAUSTED`) in the transcript — even if the engine exits 0. Exit 5 triggers failover; any other non-zero exit is a genuine task failure.

**Default failover map:**
- Codex exhausted → Claude (sonnet for mechanical, opus for judgment) or Gemini for large reads
- Gemini exhausted → Codex or Claude, or drop the second opinion
- Claude Red → keep sonnet/haiku, push heavy work to Codex

---

## 3. Goal Loop (`/goal`)

### When to use

Invoke the goal loop for any L2+ task where the first pass is unlikely to be the final answer: quality-sensitive docs, architecture decisions, scripts with uncertain scope, or any work with a concrete verification gate.

Set the `--goal-loop` flag when adding a WP:

```bash
scripts/queue.sh add --title "Write runbook" --tier sonnet --goal-loop ...
```

Or invoke directly via the `/goal <target>` command, which loads `skills/goal-loop.md`.

### The loop

**Write the Goal Function before doing any work:**

```markdown
## Goal Function

Primary objective: [what this task optimises for]

Optimization priorities:
1. Correctness
2. Clarity
3. Coverage

Tradeoffs: [what you are willing to sacrifice]

Stop condition: [concrete, testable state at which iteration ends]
```

Then run: `Define goal → Plan → Execute → Evaluate → Improve → Verify → Stop`

Each iteration outputs:
```markdown
### Iteration N — [Label]
**Changes made:** [what changed]
**Verification run:** [command + result]
**Goal function status:** [met / partial / not met]
**Decision:** [continue / stop — reason]
```

### Hard loop breaker

If the same check fails **3 consecutive times**, halt. Report the failing step, the three attempts, the observed error, and a recommended next action. Do not start a 4th cycle. For failures that touch production, secrets, data, or hardware, escalate on the **first** failure.

---

## 4. Multi-Session Coordination

Running multiple live sessions against the same workspace requires cooperative locking. State lives in `queue/coord/` (`locks/`, `claims/`, `heartbeats/`). The principle is cooperative, not enforced — sessions must opt in.

### Worker SOP (per task, per session)

```bash
# 1. Isolate the task in its own git worktree
scripts/worktree-task.sh start ~/Projects/your-org/<repo> <TASK-ID> <short-name>
cd ~/Projects/your-org/_agent-worktrees/<repo>/<TASK-ID>-<short-name>

# 2. Claim the work package
scripts/session-claim.sh claim <TASK-ID> --note "<repo> <short-name>"

# 3. Pre-flight before editing shared files
scripts/session-preflight.sh ~/Projects/your-org/<repo> path/to/file1 path/to/file2
# exit 0 = clear; exit 3 = conflict — coordinate, do not force

# 4. Lock shared resources you will write
scripts/session-lock.sh acquire system "git-index:<repo>"
scripts/session-lock.sh acquire system cloudflare      # before any Cloudflare op

# 5. Heartbeat as you change phase (feeds the monitor)
scripts/session-heartbeat.sh beat --phase implementing --cmd "editing X"

# 6. Release when done
scripts/session-lock.sh release system "git-index:<repo>"
scripts/session-claim.sh release <TASK-ID>

# 7. Clean up the worktree after merge
scripts/worktree-task.sh clean ~/Projects/your-org/<repo> <TASK-ID> <short-name>
```

### Monitor (read-only)

```bash
scripts/session-status.sh          # human-readable view
scripts/session-status.sh --json   # machine-readable
scripts/session-status.sh --reap   # remove orphaned locks from dead sessions
```

The daily `workspace-check.sh --scope daily` includes a multi-session coordination section automatically.

### System-lock targets

| Key | Acquire before |
|-----|---------------|
| `cloudflare` | DNS / Workers / tunnel changes |
| `proxmox` | Hypervisor / VM / LXC operations |
| `github-actions` | Workflow edits or runs |
| `deploy` | Any deployment |
| `secrets` | Secrets-manager / credential operations |
| `git-index:<repo>` | Committing in a checkout another session may also commit in |

### Failure recovery

| Symptom | Cause | Fix |
|---------|-------|-----|
| `BLOCKED … held by live session` | Another live session holds the lock | Wait, coordinate, or pick different work |
| Lock shows STALE/DEAD | Holder session crashed | `session-status.sh --reap` |
| `session-preflight` exit 3 on `.git/index.lock` | Crashed git op | Confirm no git running, then remove the lock file |

---

## 5. Codex and Gemini Delegation

### When to use each

| Engine | Use for |
|--------|---------|
| **Codex** | Large repo context, repo-wide inspection, many-file implementation, local execution, high-token-capacity work |
| **Gemini** | OPTIONAL / opt-in second opinions, Google ecosystem work, exploratory reads, extra-large context scans |

Both are **separate API spend** from the Claude Max subscription. Actively prefer Codex for
high-context repo work; keep Gemini opt-in (Codex: $150/day runaway guard; Gemini: $80/day runaway
guard).

### Codex delegation

```bash
# Write a scoped brief to a file (never embed secrets)
scripts/codex-delegate.sh \
  --brief ~/Projects/your-org/briefs/refactor-validator.md \
  --cwd ~/Projects/your-org/my-repo \
  --reasoning high \
  --sandbox workspace-write

# Dry-run to preview the command without executing
scripts/codex-delegate.sh --brief briefs/task.md --cwd ~/Projects/... --dry-run
```

Reasoning levels: `minimal` `low` `medium` `high` `xhigh`
Sandbox levels: `read-only` `workspace-write` `danger-full-access`

Transcripts land in `<cwd>/_working/codex-runs/<timestamp>-<slug>.log` (mode 600, auto-pruned after 14 days).

### Gemini delegation

```bash
scripts/gemini-delegate.sh \
  --brief ~/Projects/your-org/briefs/review-docs.md \
  --cwd ~/Projects/your-org/my-repo
```

Transcripts land in `<cwd>/_working/gemini-runs/<timestamp>-<slug>.log`.

### Brief format rules

- State goal, allowed scope, relevant files, restrictions, verification commands, required output.
- **Never embed secrets** — the wrappers scan for tokens, PEM headers, env assignments, and database URLs with inline credentials; they abort with exit 4 on any match.
- Use your secrets manager's runtime injection — **Infisical
  `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password
  `op run -- <cmd>`** — never hardcode or commit secret values.
- Codex/Gemini do not close tasks — the orchestrator reviews the transcript and decides accept / follow-up / escalate.

### Recipe runner (autonomous, opt-in)

`scripts/recipe-runner.sh` runs allowlisted recipes from `queue/recipes.yaml` on a schedule (launchd). Default state is **dry-run** (logs only). Live mode requires both `RECIPE_RUNNER_LIVE=1` and a kill-switch file. Only vetted script-engine recipes are allowlisted in v1.

---

## 6. Verification Gates

No task is marked done until verification passes.

### Before closing any L2+ task

- [ ] Identify the command or check that proves the claim.
- [ ] Run it fresh, read the complete output.
- [ ] Confirm against the goal function's stop condition.
- [ ] Review `git diff` for unintended changes.
- [ ] No secrets visible in transcripts, diffs, or logs.
- [ ] `CHANGELOG.md` updated if the change is meaningful.

### Delegation-specific

- [ ] Transcript saved under `_working/<codex-runs|gemini-runs>/`.
- [ ] Diff reviewed — only intended files changed.
- [ ] Verification commands from the brief executed and passing.
- [ ] No secrets visible in the transcript.

### High-risk (L4 / Critical) additional gates

- [ ] Rollback plan documented.
- [ ] Backup verified non-zero-byte before any destructive step.
- [ ] Explicit named approval in the conversation before execution.
- [ ] `security-reviewer` pass completed (for auth / credentials / production changes).

Full checklist: `docs/runbooks/verification-checklist.md` in every bootstrapped workspace.
