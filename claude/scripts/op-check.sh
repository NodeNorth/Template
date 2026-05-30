#!/usr/bin/env bash
# op-check.sh — Verify 1Password CLI is installed and authenticated.
#
# Usage:
#   op-check.sh [--quiet]
#
# Exit codes:
#   0  op installed and signed in
#   1  op not installed
#   2  op installed but not signed in

set -euo pipefail

QUIET=0
case "${1:-}" in
  --quiet|-q) QUIET=1 ;;
  -h|--help)
    sed -n '2,12p' "$0"
    exit 0
    ;;
esac

if ! command -v op >/dev/null 2>&1; then
  [[ $QUIET -eq 0 ]] && cat >&2 <<'MSG'
ERROR: 1Password CLI 'op' is not installed.

Install:
  brew install --cask 1password-cli
  # or download from https://developer.1password.com/docs/cli/get-started/
MSG
  exit 1
fi

# Auth check via `op vault list` — NOT `op whoami`, which false-negatives under the
# 1Password desktop-app CLI integration even when op is fully working.
if ! op vault list >/dev/null 2>&1; then
  [[ $QUIET -eq 0 ]] && cat >&2 <<'MSG'
ERROR: 1Password CLI not reachable (op vault list failed).

Sign in:
  eval "$(op signin)"
  # or enable the 1Password desktop-app CLI integration.
  # Note: 'op whoami' may report "not signed in" under desktop integration even when
  # op works — this check uses 'op vault list' instead.
MSG
  exit 2
fi

if [[ $QUIET -eq 0 ]]; then
  echo "1Password CLI is available and authenticated."
  op account list 2>/dev/null | sed 's/^/  /'
fi
