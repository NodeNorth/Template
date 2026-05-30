#!/usr/bin/env bash
# vault-health.sh — Read-only health check for the your-org Obsidian vault.
#
# Usage:
#   vault-health.sh [-h|--help]
#
# Env overrides:
#   VAULT_DIR    Path to the Obsidian vault git repo (default: ~/Projects/your-org/Obsidian)
#   INDEX_PATH   Path to the qmd SQLite index       (default: ~/.qmd/your-org-vault/.qmd/index.sqlite)
#
# Checks (Markdown report on stdout):
#   1. qmd index freshness  — stat mtime + size; WARN if missing or older than 36 h.
#   2. Vault git state      — clean/dirty + last commit; read-only, no mutations.
#   3. Secret-name scan     — find *.env *.pem *.key *secret* *.p12 id_rsa* in vault;
#                             reports filenames only, never contents.
#
# Exit codes:
#   0  healthy
#   1  warnings (stale/missing index, dirty repo, or secret-name hits)
#   2  bad usage / VAULT_DIR not a directory

# shellcheck disable=SC2016  # Backticks in printf format strings are Markdown literals, not subshells.
set -euo pipefail

# ── defaults ────────────────────────────────────────────────────────────────
VAULT_DIR="${VAULT_DIR:-$HOME/Projects/your-org/Obsidian}"
INDEX_PATH="${INDEX_PATH:-$HOME/.qmd/your-org-vault/.qmd/index.sqlite}"

# Maximum acceptable index age in seconds (36 hours).
MAX_AGE_SECS=129600

# ── arg parse ────────────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      sed -n '2,16p' "$0"
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done

# ── validate VAULT_DIR ───────────────────────────────────────────────────────
if [[ ! -d "$VAULT_DIR" ]]; then
  printf 'ERROR: VAULT_DIR is not a directory: %s\n' "$VAULT_DIR" >&2
  exit 2
fi

# ── helpers ──────────────────────────────────────────────────────────────────
NOW_EPOCH="$(date +%s)"
DATE="$(date +%Y-%m-%d)"
NOW="$(date +%Y-%m-%dT%H:%M:%S%z)"

hdr() { printf '\n## %s\n' "$1"; }

# Overall exit code accumulator: 0 = healthy, 1 = warnings found.
WARNINGS=0

# ── report header ─────────────────────────────────────────────────────────────
printf '# Vault Health Check\n\n'
printf '## Date\n%s\n\n' "$DATE"
printf '## Vault\n`%s`\n' "$VAULT_DIR"
printf '\n## Index\n`%s`\n' "$INDEX_PATH"

# ── 1. qmd index freshness ───────────────────────────────────────────────────
hdr "1. qmd Index Freshness"

if [[ ! -f "$INDEX_PATH" ]]; then
  printf 'Status: **WARN — index file missing**\n\n'
  printf 'Expected path: `%s`\n' "$INDEX_PATH"
  printf '\nThe daily launchd job (`qmd update && qmd embed`) may not have run yet.\n'
  WARNINGS=1
else
  # Portable mtime: BSD stat (macOS) uses -f "%m" for epoch seconds.
  INDEX_MTIME="$(stat -f "%m" "$INDEX_PATH" 2>/dev/null || echo 0)"
  INDEX_SIZE="$(stat -f "%z" "$INDEX_PATH" 2>/dev/null || echo 0)"
  INDEX_MTIME_HUMAN="$(stat -f "%Sm" -t "%Y-%m-%dT%H:%M:%S" "$INDEX_PATH" 2>/dev/null || echo unknown)"

  AGE_SECS=$(( NOW_EPOCH - INDEX_MTIME ))
  AGE_HOURS=$(( AGE_SECS / 3600 ))
  AGE_MINS=$(( (AGE_SECS % 3600) / 60 ))

  printf 'Last modified: `%s` (%d h %d min ago)\n' \
    "$INDEX_MTIME_HUMAN" "$AGE_HOURS" "$AGE_MINS"
  printf 'Size: %d bytes\n' "$INDEX_SIZE"

  if [[ $AGE_SECS -gt $MAX_AGE_SECS ]]; then
    printf 'Status: **WARN — index is older than 36 h** (threshold: %d s, actual: %d s)\n' \
      "$MAX_AGE_SECS" "$AGE_SECS"
    printf '\nCheck whether the launchd job fired. Do NOT run `qmd embed` manually (model download).\n'
    WARNINGS=1
  else
    printf 'Status: **OK** (within 36 h threshold)\n'
  fi
fi

# ── 2. Vault git state ───────────────────────────────────────────────────────
hdr "2. Vault Git State"

if ! git -C "$VAULT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  printf 'Status: **WARN — not a git repository**: `%s`\n' "$VAULT_DIR"
  WARNINGS=1
else
  STATUS_LINES="$(git -C "$VAULT_DIR" status --short 2>/dev/null || true)"
  LAST_COMMIT="$(git -C "$VAULT_DIR" log -1 --oneline 2>/dev/null || echo '(no commits)')"
  BRANCH="$(git -C "$VAULT_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '(detached)')"

  printf 'Branch: `%s`\n\n' "$BRANCH"
  printf 'Last commit: `%s`\n\n' "$LAST_COMMIT"

  if [[ -z "$STATUS_LINES" ]]; then
    printf 'Working tree: **clean**\n'
  else
    printf 'Working tree: **dirty**\n\n'
    printf '### `git status --short`\n```\n%s\n```\n' "$STATUS_LINES"
    WARNINGS=1
  fi
fi

# ── 3. Secret-name scan ──────────────────────────────────────────────────────
hdr "3. Secret-Name Scan"
printf 'Searching vault for files matching `*.env *.pem *.key *secret* *.p12 id_rsa*`.\n'
printf 'Reports **filenames only** — contents are never read.\n\n'

SECRET_HITS="$(
  find "$VAULT_DIR" \
    \( \
      -name "*.env"     -o \
      -name "*.pem"     -o \
      -name "*.key"     -o \
      -name "*secret*"  -o \
      -name "*.p12"     -o \
      -name "id_rsa*"   \
    \) \
    -not -path "*/.git/*" \
    2>/dev/null || true
)"

if [[ -z "$SECRET_HITS" ]]; then
  printf 'Status: **OK** — no secret-named files found\n'
else
  printf 'Status: **WARN — potential secret files found**\n\n'
  printf '```\n%s\n```\n' "$SECRET_HITS"
  printf '\nVerify these are not real credentials. The vault `.gitignore` should exclude them.\n'
  WARNINGS=1
fi

# ── footer ────────────────────────────────────────────────────────────────────
hdr "Summary"
if [[ $WARNINGS -eq 0 ]]; then
  printf 'Overall: **healthy** — no warnings.\n'
else
  printf 'Overall: **warnings present** — review sections above.\n'
fi
printf '\n---\n_Generated by `vault-health.sh` at %s._\n' "$NOW"

exit "$WARNINGS"
