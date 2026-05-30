#!/usr/bin/env bash
# op-run-deploy.sh — Run a deploy/run script with 1Password secret injection.
#
# Usage:
#   op-run-deploy.sh [ENV_FILE] [-- COMMAND [ARGS...]]
#
# Defaults:
#   ENV_FILE = secrets/.env.example (must contain only op:// references — no real values)
#   COMMAND  = ./deploy.sh
#
# Examples:
#   op-run-deploy.sh                                    # secrets/.env.example -- ./deploy.sh
#   op-run-deploy.sh .env.example                        # custom env file
#   op-run-deploy.sh -- ./scripts/migrate.sh             # custom command, default env
#   op-run-deploy.sh ops/.env.example -- ./deploy.sh prod

set -euo pipefail

ENV_FILE="secrets/.env.example"
CMD=(./deploy.sh)

# Parse: optional env file before --, optional command after --.
if [[ $# -gt 0 && "$1" != "--" ]]; then
  ENV_FILE="$1"
  shift
fi
if [[ $# -gt 0 && "$1" == "--" ]]; then
  shift
  if [[ $# -gt 0 ]]; then
    CMD=("$@")
  fi
fi

# Preflight: env file must exist.
if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: Environment file not found: $ENV_FILE" >&2
  exit 3
fi

# Preflight: op must be installed.
if ! command -v op >/dev/null 2>&1; then
  echo "ERROR: 1Password CLI 'op' not installed. Run ~/.claude/scripts/op-check.sh." >&2
  exit 1
fi

# Cheap safety check — refuse if the env file looks like it contains plaintext secrets
# rather than op:// references. Portable shell loop (avoids GNU-vs-BSD grep differences).
LEAKS=""
LINENO_=0
while IFS= read -r line || [[ -n "$line" ]]; do
  LINENO_=$((LINENO_ + 1))
  # Skip blanks and comments.
  [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
  # Skip lines that aren't VAR=VALUE.
  [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || continue
  # Extract value.
  val="${line#*=}"
  # Strip surrounding single or double quotes.
  val="${val#\"}"; val="${val%\"}"
  val="${val#\'}"; val="${val%\'}"
  # Safe forms: empty, op:// reference, ${VAR} expansion, $(cmd) substitution.
  [[ -z "$val" ]] && continue
  [[ "$val" == op://* ]] && continue
  [[ "$val" == \$* ]] && continue
  # Trivial / placeholder values (< 8 chars) — skip to reduce noise.
  # TRADE-OFF: this means a *short* real secret (< 8 chars, e.g. a 4-digit PIN
  # or a short DB password) would NOT be flagged. Acceptable here because the
  # primary defense is "values must be op:// references"; this leak-guard is a
  # secondary net biased against false positives.
  [[ ${#val} -lt 8 ]] && continue
  LEAKS+="  line $LINENO_: ${line%%=*}=<redacted>"$'\n'
done < "$ENV_FILE"

if [[ -n "$LEAKS" ]]; then
  echo "ERROR: $ENV_FILE appears to contain plaintext secrets (not op:// references):" >&2
  printf '%s' "$LEAKS" >&2
  echo "Refusing to run. Convert all values to op:// references." >&2
  exit 4
fi

# Finally — verify op is reachable. Use `op vault list`, NOT `op whoami`, which
# false-negatives under the 1Password desktop-app CLI integration even when op works.
if ! op vault list >/dev/null 2>&1; then
  echo "ERROR: 1Password CLI not reachable (op vault list failed). Run: eval \"\$(op signin)\"" >&2
  echo "       (or enable 'Connect with 1Password CLI' in the 1Password desktop app settings)" >&2
  exit 2
fi

echo "Injecting secrets from $ENV_FILE and running: ${CMD[*]}"
exec op run --env-file "$ENV_FILE" -- "${CMD[@]}"
