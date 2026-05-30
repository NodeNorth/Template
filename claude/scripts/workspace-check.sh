#!/usr/bin/env bash
# workspace-check.sh — Deterministic periodic check for a workspace.
#
# Usage:
#   workspace-check.sh [--scope daily|weekly|monthly] [--cwd DIR]
#
# Behaviour:
#   - Default scope: daily. Weekly/monthly are stubs that print
#     a "see runbook" pointer (the orchestrator runs those interactively).
#   - For daily: collects git status / diff / log, lists untracked files,
#     detects stale branches, and discovers whether common test/lint/build
#     tools are present (but does NOT run them — qa-test-runner's job).
#   - Emits a Markdown report on stdout matching the runbook format.
#   - Handles non-git directories gracefully (reports "not a git repo").

set -euo pipefail

SCOPE="daily"
CWD=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --scope) SCOPE="$2"; shift 2 ;;
    --cwd)   CWD="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,17p' "$0"
      exit 0
      ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

CWD="${CWD:-$(pwd)}"
if [[ ! -d "$CWD" ]]; then
  echo "ERROR: --cwd not a directory: $CWD" >&2
  exit 2
fi
cd "$CWD"

DATE="$(date +%Y-%m-%d)"
NOW="$(date +%Y-%m-%dT%H:%M:%S%z)"

# Markdown helpers.
hdr() { printf '\n## %s\n' "$1"; }

emit_header() {
  printf '# Workspace Periodic Check\n\n'
  printf '## Date\n%s\n\n' "$DATE"
  printf '## Scope\n%s\n\n' "$SCOPE"
  printf '## CWD\n`%s`\n' "$CWD"
}

emit_git_section() {
  hdr "Git Status"
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf 'Not a git repository.\n'
    return
  fi
  local branch dirty status_lines
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '(detached)')"
  status_lines="$(git status --short 2>/dev/null || true)"
  if [[ -z "$status_lines" ]]; then
    dirty="clean"
  else
    dirty="dirty"
  fi
  printf 'Branch: `%s`\n\n' "$branch"
  printf 'Working tree: **%s**\n\n' "$dirty"

  if [[ -n "$status_lines" ]]; then
    printf '\n### `git status --short`\n```\n%s\n```\n' "$status_lines"
    printf '\n### `git diff --stat`\n```\n%s\n```\n' "$(git diff --stat 2>/dev/null || true)"
  fi

  printf '\n### Recent commits (`git log --oneline -5`)\n```\n%s\n```\n' \
    "$(git log --oneline -5 2>/dev/null || echo '(no commits)')"

  # Stale branches: local branches not merged into the default branch.
  local default
  default="$(git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@' || true)"
  if [[ -z "$default" ]]; then
    default="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
  fi
  if [[ -n "$default" ]]; then
    local stale
    stale="$(git branch --no-merged "$default" 2>/dev/null | sed 's/^[* ]*//' | grep -v "^$default$" || true)"
    printf '\n### Branches not merged into `%s`\n' "$default"
    if [[ -z "$stale" ]]; then
      printf '(none)\n'
    else
      printf '```\n%s\n```\n' "$stale"
    fi
  fi
}

emit_tools_section() {
  hdr "Tests and Verification (discovery only)"
  printf 'Discovered tooling in `%s` (this script does **not** run them; delegate to `qa-test-runner`):\n\n' "$CWD"
  local found=0
  if [[ -f "package.json" ]];               then printf -- '- `package.json` present — try `npm test` / `npm run build` / `npm run lint`\n'; found=1; fi
  if [[ -f "pyproject.toml" || -f "setup.py" || -f "requirements.txt" ]]; then printf -- '- Python project markers present — try `pytest` / `ruff check .`\n'; found=1; fi
  if [[ -f "Cargo.toml" ]];                 then printf -- '- `Cargo.toml` present — try `cargo test` / `cargo clippy`\n'; found=1; fi
  if [[ -f "go.mod" ]];                     then printf -- '- `go.mod` present — try `go test ./...` / `go vet ./...`\n'; found=1; fi
  if [[ -f "mkdocs.yml" || -f "mkdocs.yaml" ]]; then printf -- '- MkDocs config present — try `mkdocs build --strict`\n'; found=1; fi
  if [[ -f "Makefile" ]];                   then printf -- '- `Makefile` present — try `make test` / `make check`\n'; found=1; fi
  if [[ -f ".pre-commit-config.yaml" ]];    then printf -- '- pre-commit config present — try `pre-commit run --all-files`\n'; found=1; fi
  if [[ $found -eq 0 ]]; then
    printf 'No common test/lint/build tooling detected.\n'
  fi
}

emit_workspace_section() {
  hdr "Workspace Hygiene"
  # Review queue and ingestion log presence.
  if [[ -f "metadata/review_queue.yaml" ]]; then
    local rq
    rq="$(grep -c '^\s*- ' metadata/review_queue.yaml 2>/dev/null || true)"
    rq="${rq:-0}"
    printf -- '- Review queue items: %s (`metadata/review_queue.yaml`)\n' "$rq"
  fi
  if [[ -d "_inbox" ]]; then
    local inbox_count
    inbox_count="$(find _inbox -type f ! -name '.gitkeep' 2>/dev/null | wc -l | tr -d ' ' || echo 0)"
    printf -- '- Items in `_inbox/`: %s\n' "$inbox_count"
  fi
  if [[ -f "CHANGELOG.md" ]]; then
    printf -- '- `CHANGELOG.md` present — confirm latest entry matches recent commits\n'
  else
    printf -- '- `CHANGELOG.md` **missing** — consider adding\n'
  fi
}

emit_multisession_section() {
  hdr "Multi-Session Coordination"
  local sstat="$HOME/.claude/scripts/session-status.sh"
  if [[ ! -x "$sstat" ]]; then
    printf 'session-status.sh not found — multi-session layer not installed.\n'
    return
  fi
  # Read-only roll-up of live sessions, held locks, claims, and orphans.
  printf '```\n%s\n```\n' "$("$sstat" 2>/dev/null || echo '(session-status failed)')"
  # Surface an actionable nudge if orphaned state exists.
  if "$sstat" --json 2>/dev/null | python3 -c '
import json,sys
try: d=json.load(sys.stdin)
except Exception: sys.exit(1)
o=d.get("orphans",{}); n=len(o.get("locks",[]))+len(o.get("claims",[]))
sys.exit(0 if n>0 else 1)' 2>/dev/null; then
    printf '\n> **Action:** orphaned locks/claims detected — run `session-status.sh --reap`.\n'
  fi
}

emit_weekly_monthly_stub() {
  hdr "Scope: $SCOPE"
  printf 'Weekly and monthly checks are mostly judgment-based and not yet automated.\n'
  printf 'See the runbook for the full checklist:\n'
  printf '`<project>/docs/runbooks/periodic-checks.md`\n'
  printf '\nThe orchestrator should walk the checklist interactively, then append\n'
  printf 'a report to `metadata/verification_log.md`.\n'
}

emit_footer() {
  hdr "Next Check"
  case "$SCOPE" in
    daily)   printf 'Next session start.\n' ;;
    weekly)  printf 'In 7 days.\n' ;;
    monthly) printf 'In 30 days.\n' ;;
    *)       printf 'TBD.\n' ;;
  esac
  printf '\n---\n_Generated by `workspace-check.sh` at %s._\n' "$NOW"
}

# Main.
emit_header

case "$SCOPE" in
  daily)
    emit_git_section
    emit_tools_section
    emit_workspace_section
    emit_multisession_section
    ;;
  weekly|monthly)
    emit_git_section
    emit_weekly_monthly_stub
    ;;
  *)
    echo "ERROR: unknown scope: $SCOPE (use daily|weekly|monthly)" >&2
    exit 2
    ;;
esac

emit_footer
