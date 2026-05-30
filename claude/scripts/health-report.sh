#!/usr/bin/env bash
# health-report.sh — Scheduled, read-only workspace health snapshot.
#
# Purpose:   Run the deterministic health suite on a cadence and persist a
#            timestamped Markdown report, so workspace drift (registry / tool-map
#            / ADR-number collisions, MEMORY over cap, git + branch drift, stale
#            SSH hosts) is caught PROACTIVELY instead of reactively. Implements
#            the orchestrator doctrine's Daily / Weekly periodic reviews that were
#            previously only ever run by hand.
#
# Behaviour:
#   - Always runs `doctor.sh` (the read-only check suite) against ~/.claude.
#   - Always appends a `workspace-check.sh --scope daily` git/branch drift section
#     for ~/.claude (full detail; doctor only keeps a 2-line tail per check).
#   - On the weekly day (default Monday) it is flagged a WEEKLY review and appends
#     a manual-follow-ups checklist (doctor --full, token-check --scope week,
#     /board-maintenance, MEMORY review) — listed, never executed.
#   - Writes $REPORT_DIR/<UTC-ISO8601>.md, refreshes latest.md, appends one line
#     to history.log, prunes *.md older than RETENTION_DAYS (keeps latest.md + log).
#
# Design:    Fully non-interactive and offline-safe so it can run unattended under
#            launchd. It deliberately does NOT run doctor --full / verify-mcp /
#            vault-health / token-check (those need `op` / network / npx) — the
#            weekly report links them as manual TODOs instead.
#
# Usage:     health-report.sh [--scope daily|weekly|auto] [--quiet] [-h|--help]
#              auto (default) → weekly on WEEKLY_DOW, otherwise daily.
#
# Env:       CLAUDE_DIR (default ~/.claude) · REPORT_DIR (default
#            $CLAUDE_DIR/logs/health) · RETENTION_DAYS (default 30) ·
#            WEEKLY_DOW (default 1 = Monday, matches `date +%u`)
#
# Exit:      0 ok (incl. WARN findings) · 1 doctor reported a FAIL · 2 bad usage
# Read-only except its own files under REPORT_DIR.
set -uo pipefail

CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
SCRIPTS="$CLAUDE_DIR/scripts"
REPORT_DIR="${REPORT_DIR:-$CLAUDE_DIR/logs/health}"
RETENTION_DAYS="${RETENTION_DAYS:-30}"
WEEKLY_DOW="${WEEKLY_DOW:-1}"

SCOPE="auto"
QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE="${2:-}"; shift 2 ;;
    --quiet) QUIET=1; shift ;;
    -h|--help) sed -n '2,33p' "$0"; exit 0 ;;
    *) echo "health-report: unknown arg: $1" >&2; exit 2 ;;
  esac
done

case "$SCOPE" in
  daily|weekly) ;;
  auto)
    if [ "$(date +%u)" = "$WEEKLY_DOW" ]; then SCOPE="weekly"; else SCOPE="daily"; fi ;;
  *) echo "health-report: bad --scope: $SCOPE (daily|weekly|auto)" >&2; exit 2 ;;
esac

say() { [ "$QUIET" = "1" ] || printf '%s\n' "$*"; }

mkdir -p "$REPORT_DIR"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
DATE="$(date +%Y-%m-%d)"
REPORT="$REPORT_DIR/${TS}.md"

# ── doctor suite (read-only). Run from inside CLAUDE_DIR so doctor's embedded
#    workspace-check targets the ~/.claude repo. ────────────────────────────────
DOCTOR_OUT="$(cd "$CLAUDE_DIR" && "$SCRIPTS/doctor.sh" 2>&1)"; DOCTOR_RC=$?

# Parse "Summary: N pass · N warn · N fail".
SUMLINE="$(printf '%s\n' "$DOCTOR_OUT" | grep -E '^Summary:' | tail -1)"
PASS="$(printf '%s' "$SUMLINE" | grep -oE '[0-9]+ pass' | grep -oE '[0-9]+' || echo 0)"
WARN="$(printf '%s' "$SUMLINE" | grep -oE '[0-9]+ warn' | grep -oE '[0-9]+' || echo 0)"
FAIL="$(printf '%s' "$SUMLINE" | grep -oE '[0-9]+ fail' | grep -oE '[0-9]+' || echo 0)"

# ── git / branch drift detail for ~/.claude ───────────────────────────────────
WS_OUT="$("$SCRIPTS/workspace-check.sh" --scope daily --cwd "$CLAUDE_DIR" 2>&1)" || true

# ── compose the report ────────────────────────────────────────────────────────
# Use heredocs (not printf) so leading-dash markdown lines are literal on bash 3.2.
FAILFLAG=""
[ "$DOCTOR_RC" -ne 0 ] && FAILFLAG="  ⚠️ FAIL present"
HOST="$(hostname -s 2>/dev/null || echo unknown)"
FENCE='```'

{
  cat <<EOF
# Workspace Health Report

- **Scope:** $SCOPE
- **Timestamp (UTC):** $TS
- **Host:** $HOST
- **Workspace:** \`$CLAUDE_DIR\`
- **Doctor summary:** $PASS pass · $WARN warn · $FAIL fail$FAILFLAG

---

## doctor.sh (health / drift suite)

$FENCE
EOF
  printf '%s\n' "$DOCTOR_OUT"
  cat <<EOF
$FENCE

---

## workspace-check.sh — git & branch drift

$FENCE
EOF
  printf '%s\n' "$WS_OUT"
  printf '%s\n' "$FENCE"

  if [ "$SCOPE" = "weekly" ]; then
    cat <<'EOF'

---

## Weekly manual follow-ups (run interactively)

- [ ] `doctor.sh --full` — adds verify-mcp + vault-health (needs `op` / network).
- [ ] `token-check.sh --scope week` — review 7-day spend across Claude / Codex / Gemini.
- [ ] `/board-maintenance` — GitHub Projects board hygiene.
- [ ] `adr-check.sh` — confirm no ADR-number collisions before authoring a new ADR.
- [ ] Review `MEMORY.md` size vs the 24400 B cap; prune if approaching.
- [ ] Review stale branches flagged above; merge or prune.
EOF
  fi
} > "$REPORT"

# latest.md pointer + append-only history + retention prune.
cp -f "$REPORT" "$REPORT_DIR/latest.md"
printf '%s  %-7s pass=%s warn=%s fail=%s\n' "$TS" "$SCOPE" "$PASS" "$WARN" "$FAIL" \
  >> "$REPORT_DIR/history.log"
find "$REPORT_DIR" -maxdepth 1 -name '*.md' -type f -mtime "+${RETENTION_DAYS}" \
  ! -name 'latest.md' -delete 2>/dev/null || true

say "health-report: $SCOPE report written → $REPORT"
say "  $PASS pass · $WARN warn · $FAIL fail"
[ "$FAIL" -gt 0 ] && exit 1
exit 0
