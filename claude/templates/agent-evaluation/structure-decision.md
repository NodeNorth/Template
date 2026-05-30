# Agent Structure Decision

Record a keep / narrow / merge / split / rename / retire / rewrite decision.

- Agent reviewed:
- Related agents:
- Problem found:
- Date / decided by:

## Options considered
| Option | Benefit | Risk | Recommend? |
|---|---|---|---|
| Keep as-is | | | |
| Narrow scope | | | |
| Merge with `<agent>` | | | |
| Split into `<a>` / `<b>` | | | |
| Rename | | | |
| Retire (→ `_archive/`) | | | |
| Rewrite prompt | | | |

## Decision
- Recommended action:
- Reason:
- Implementation steps:
  1.
  2.
- Impact on orchestrator routing:

## Required updates (per doctrine §"Register Change")
- [ ] `~/.claude/agents/registry.yaml`
- [ ] `~/.claude/metadata/agent_scorecards.md`
- [ ] `~/.claude/agents/<name>.md` (or move to `_archive/`)
- [ ] `~/.claude/AGENTS.md` / `CLAUDE.md` (only if workspace/user rules change)
- [ ] `run agent-registry-check.sh` to confirm no drift
