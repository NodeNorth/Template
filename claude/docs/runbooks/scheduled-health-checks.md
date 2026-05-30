# Runbook — Scheduled Workspace Health Checks

Proactive, automated execution of the deterministic health suite so workspace
drift is caught on a cadence instead of reactively. Implements the orchestrator
doctrine's **Daily / Weekly periodic reviews**.

## What runs

| Piece | Path | Role |
|---|---|---|
| Runner | `scripts/health-report.sh` | Read-only. Runs `doctor.sh` + `workspace-check.sh`, writes a Markdown report. |
| Schedule | `launchd/is.your-org.health-report.plist` | **Template — not installed.** Daily 09:20 local; `RunAtLoad` writes one report on install. |
| Installer | `_working/tasks/install-health-report.sh` | Confirmation-gated activation (copy plist → `bootstrap` → verify). |

The runner self-selects scope: **weekly** review on Mondays (`WEEKLY_DOW=1`),
**daily** otherwise. Weekly reports append a manual-follow-ups checklist
(`doctor.sh --full`, `token-check.sh --scope week`, `/board-maintenance`,
`adr-check.sh`, MEMORY-cap review, stale-branch review) — listed, never run.

## Outputs

```
~/.claude/logs/health/<UTC-ISO8601>.md   per-run report
~/.claude/logs/health/latest.md          most recent
~/.claude/logs/health/history.log        append-only: "<ts> <scope> pass=N warn=N fail=N"
~/.claude/logs/health/launchd-err.log    launchd stderr (catches script breakage)
```

Reports older than `RETENTION_DAYS` (default 30) are pruned automatically;
`latest.md` and `history.log` are kept.

## Activate (gated — user runs)

```bash
bash ~/.claude/_working/tasks/install-health-report.sh
```

It validates the runner, copies the plist into `~/Library/LaunchAgents`,
bootstraps it under `gui/$(id -u)`, verifies, and writes one report.

## Verify

```bash
launchctl list | grep health-report          # loaded?
cat ~/.claude/logs/health/latest.md           # newest report
tail ~/.claude/logs/health/history.log        # trend
```

## Run on demand (no launchd needed)

```bash
~/.claude/scripts/health-report.sh --scope auto     # daily/weekly by weekday
~/.claude/scripts/health-report.sh --scope weekly    # force a weekly report
```

## Uninstall (reversible)

```bash
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/is.your-org.health-report.plist
rm ~/Library/LaunchAgents/is.your-org.health-report.plist
```

## Safety notes

- The runner is **read-only** beyond its own files under `logs/health/`.
- It deliberately **does not** run `doctor.sh --full` / `verify-mcp` /
  `vault-health` / `token-check` — those need `op` / network / `npx` and would
  break unattended runs. The weekly report links them as manual TODOs.
- Activation is a **gated user action** (launchd is a system-level change);
  the orchestrator does not load it autonomously.
- Tune cadence by editing `StartCalendarInterval` in the plist; tune retention
  via `RETENTION_DAYS`, weekly day via `WEEKLY_DOW`.

## Optional: surface the report at session start

Not wired (SessionStart hooks live in `settings.json`, which is classifier-gated
— the user edits it directly). To show the latest report each session, add a
SessionStart hook running:

```bash
[ -f ~/.claude/logs/health/latest.md ] && head -8 ~/.claude/logs/health/latest.md
```
