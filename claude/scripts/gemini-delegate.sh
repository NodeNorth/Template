#!/usr/bin/env bash
# gemini-delegate.sh — Orchestrator wrapper for delegating a task brief to Google Gemini CLI.
#
# Usage:
#   gemini-delegate.sh --brief PATH [--cwd DIR] [--dry-run] [--model MODEL]
#
# Behaviour:
#   - Requires `gemini` on PATH. If missing, prints install instructions and exits 3.
#   - Reads the brief file and runs `gemini -p "$(cat brief)"` non-interactively.
#   - Captures transcript under <cwd>/_working/gemini-runs/<timestamp>-<brief-slug>.log.
#   - With --dry-run prints the command it would run and exits 0.
#
# Safety:
#   - Same secret guard as codex-delegate.sh.
#   - Gemini outputs return to the orchestrator for review — Gemini does not close tasks.
#
# Exit codes: 0 ok · 2 usage · 3 gemini not found · 4 secret guard ·
#   5 = engine EXHAUSTED (rate-limit / quota / RESOURCE_EXHAUSTED detected) → orchestrator
#       should fail over to Codex/Claude (see "Cross-Engine Token Failover" in
#       orchestrator.md). Any OTHER code = gemini's own exit = a genuine task failure.

set -euo pipefail

BRIEF=""
CWD=""
DRY_RUN=0
MODEL=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --brief)   BRIEF="$2"; shift 2 ;;
    --cwd)     CWD="$2"; shift 2 ;;
    --model)   MODEL="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      sed -n '2,20p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "$BRIEF" ]]; then
  echo "ERROR: --brief PATH is required" >&2
  exit 2
fi

if [[ ! -f "$BRIEF" ]]; then
  echo "ERROR: brief file not found: $BRIEF" >&2
  exit 2
fi

if ! command -v gemini >/dev/null 2>&1; then
  cat >&2 <<'MSG'
ERROR: gemini CLI not found on PATH.

Install:
  npm i -g @google/gemini-cli

After install, authenticate by running `gemini` interactively and signing in
with your Google account, then re-run gemini-delegate.sh.
MSG
  exit 3
fi

# ---------------------------------------------------------------------------
# Auth mode selection — WP-002 (2026-05-27)
#
# Migration path: @google/gemini-cli OAuth tier deprecates 2026-06-18.
# Switch to paid Gemini API key before that date.
#
# Priority:
#   1. GEMINI_API_KEY already set in environment → API-key mode (no gcloud needed).
#   2. GEMINI_OP_REF set (an op://... path) and GEMINI_API_KEY is empty
#      → resolve via 1Password CLI, export as GEMINI_API_KEY, then API-key mode.
#   3. Neither set → OAuth/gcloud fallback (current behaviour, kept for compatibility
#      until a key is provisioned).
#
# NOTE: GEMINI_API_KEY is confirmed as the env var in @google/gemini-cli v0.43.0
# bundle (chunk-4N6JQGX6.js: `process.env["GEMINI_API_KEY"]`). Re-verify if you
# upgrade the CLI to a major version.
# ---------------------------------------------------------------------------

_AUTH_MODE="oauth"  # default; overridden below

if [[ -n "${GEMINI_API_KEY:-}" ]]; then
  # Path 1: key already present in environment — use it directly.
  _AUTH_MODE="apikey"
  echo "(auth: API key)"

elif [[ -n "${GEMINI_OP_REF:-}" ]]; then
  # Path 2: caller supplied an op:// reference; resolve it if 1Password CLI is available.
  if ! command -v op >/dev/null 2>&1; then
    echo "WARNING: GEMINI_OP_REF is set but 'op' is not on PATH — falling back to OAuth/gcloud." >&2
  else
    # Validate that the 1Password CLI session is usable (op vault list is the
    # canonical session check; cheaper than op whoami which can false-negative).
    if ! op vault list >/dev/null 2>&1; then
      echo "WARNING: 1Password CLI session check failed — falling back to OAuth/gcloud." >&2
    else
      _RESOLVED="$(op read "$GEMINI_OP_REF" 2>/dev/null || true)"
      if [[ -z "$_RESOLVED" ]]; then
        echo "WARNING: 'op read $GEMINI_OP_REF' returned empty — falling back to OAuth/gcloud." >&2
      else
        export GEMINI_API_KEY="$_RESOLVED"
        unset _RESOLVED
        _AUTH_MODE="apikey"
        echo "(auth: API key via 1Password)"
      fi
    fi
  fi
fi

if [[ "$_AUTH_MODE" == "oauth" ]]; then
  # Path 3 (fallback): OAuth / gcloud. Workspace accounts (e.g. @your-domain.example)
  # require GOOGLE_CLOUD_PROJECT; auto-fill from gcloud's active project.
  echo "(auth: OAuth/gcloud)"
  if [[ -z "${GOOGLE_CLOUD_PROJECT:-}" ]] && command -v gcloud >/dev/null 2>&1; then
    PROJECT="$(gcloud config get-value project 2>/dev/null || true)"
    if [[ -n "$PROJECT" && "$PROJECT" != "(unset)" ]]; then
      export GOOGLE_CLOUD_PROJECT="$PROJECT"
    fi
  fi
fi

unset _AUTH_MODE

# Secret guard — extended pattern set (WP-005); mirrors codex-delegate.sh.
# Prints the PATTERN NAME (never the matched value) and exits 4 on any match.
_check_secrets() {
  local file="$1"
  local -a patterns=(
    # name                         regex                                                                                case
    "GITHUB_TOKEN(ghp_/gho_/ghu_/ghs_)" "ghp_[A-Za-z0-9]{1,}" ""
    "GITHUB_TOKEN(gho_)"           "gho_[A-Za-z0-9]{1,}" ""
    "GITHUB_TOKEN(ghu_)"           "ghu_[A-Za-z0-9]{1,}" ""
    "GITHUB_TOKEN(ghs_)"           "ghs_[A-Za-z0-9]{1,}" ""
    "GITHUB_PAT(github_pat_)"      "github_pat_[A-Za-z0-9_]{1,}" "-i"
    "OPENAI_KEY(sk-)"              "sk-[A-Za-z0-9]{3,}" ""
    "SLACK_TOKEN(xox)"             "xox[baprs]-[A-Za-z0-9]" "-i"
    "AWS_ACCESS_KEY(AKIA)"         "AKIA[0-9A-Z]{16}" ""
    "PEM_PRIVATE_KEY"              "-----BEGIN [A-Z ]*PRIVATE KEY-----" ""
    "JWT_TOKEN"                    "eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\." ""
    "BEARER_TOKEN"                 "Bearer [A-Za-z0-9._-]{20,}" "-i"
    "OP_REF(op://)"                "op://" "-i"
    "ENV_SECRET_ASSIGNMENT"        "(SECRET|TOKEN|PASSWD|PASSWORD|APIKEY|API[_-]KEY|ACCESS[_-]KEY|PRIVATE[_-]KEY)[A-Z0-9_]*[[:space:]]*[:=][[:space:]]*['\"]?[^[:space:]'\"]" "-iE"
    # Legacy patterns preserved from original guard
    "DB_URL_WITH_CREDENTIALS"      "(postgres(ql)?|mysql)://[^[:space:]]*:[^[:space:]]*@" "-iE"
  )
  local i=0
  while [[ $i -lt ${#patterns[@]} ]]; do
    local pname="${patterns[$i]}"
    local pregex="${patterns[$((i+1))]}"
    local pflag="${patterns[$((i+2))]}"
    i=$((i+3))
    # Always pass the regex via -e so leading dashes in the pattern (e.g. PEM headers
    # "-----BEGIN ...") are never misinterpreted as grep options.
    if [[ -n "$pflag" && "$pflag" == "-iE" ]]; then
      grep -qiE -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; return 4; }
    elif [[ -n "$pflag" ]]; then
      grep -q "$pflag" -E -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; return 4; }
    else
      grep -qE -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; return 4; }
    fi
  done
  return 0
}

if ! _check_secrets "$BRIEF"; then
  exit 4
fi

CWD="${CWD:-$(pwd)}"
# Harden transcript directory: umask 077 ensures new files/dirs are owner-only (600/700).
umask 077
mkdir -p "$CWD/_working/gemini-runs"
# Prune run-logs older than 14 days (non-fatal).
find "$CWD/_working/gemini-runs" -name '*.log' -mtime +14 -delete 2>/dev/null || true

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
SLUG="$(basename "$BRIEF" | sed -E 's/[^A-Za-z0-9._-]+/-/g' | sed -E 's/\.md$//')"
LOG="$CWD/_working/gemini-runs/${TIMESTAMP}-${SLUG}.log"

# Brief is piped to gemini on STDIN (not passed as an argv prompt): large briefs
# don't hit ARG_MAX and the content doesn't appear in `ps`. `-p` triggers
# non-interactive (headless) mode; its value is appended to stdin, so we pass a
# short directive and feed the actual brief on stdin.
CMD=(gemini)
if [[ -n "$MODEL" ]]; then
  CMD+=(--model "$MODEL")
fi
CMD+=(-p "Follow the task brief provided on standard input.")

if [[ $DRY_RUN -eq 1 ]]; then
  printf 'DRY RUN — would execute:\n'
  printf '  %q ' "${CMD[@]}"; printf '\n'
  printf '  (brief piped on stdin from: %s)\n' "$BRIEF"
  printf 'Transcript would be written to: %s\n' "$LOG"
  exit 0
fi

echo "Gemini delegation starting at $TIMESTAMP"
echo "  cwd:        $CWD"
echo "  brief:      $BRIEF"
echo "  transcript: $LOG"
echo

{
  echo "===== gemini-delegate.sh transcript ====="
  echo "timestamp: $TIMESTAMP"
  echo "cwd:       $CWD"
  echo "brief:     $BRIEF"
  echo "model:     ${MODEL:-default}"
  echo "===== brief ====="
  cat "$BRIEF"
  echo "===== gemini stdout/stderr ====="
} >"$LOG"
chmod 600 "$LOG"  # Belt-and-suspenders: umask 077 already enforces this.

cat "$BRIEF" | "${CMD[@]}" 2>&1 | tee -a "$LOG"
EXIT_CODE="${PIPESTATUS[1]}"

# --- Cross-engine failover signal ------------------------------------------
# If Gemini FAILED and the transcript shows a rate-limit / quota / exhaustion
# signature, exit 5 ("engine exhausted") so the orchestrator can fall back to
# Codex/Claude — distinct from a genuine task failure (which keeps gemini's own
# exit code). Heuristic: signatures are CLI-version-dependent; tune as needed.
EXHAUSTION_RE='rate[ _-]?limit|ratelimitexceeded|(^|[^0-9])429([^0-9]|$)|too many requests|quota|resource_exhausted'
if [[ "$EXIT_CODE" -ne 0 ]] && grep -qiE "$EXHAUSTION_RE" "$LOG"; then
  echo
  echo "Gemini exit $EXIT_CODE + exhaustion signature in transcript → signalling EXHAUSTED (exit 5)." >&2
  echo "Orchestrator: fall back to Codex/Claude. Transcript: $LOG" >&2
  exit 5
fi

echo
echo "Gemini exit: $EXIT_CODE — transcript: $LOG"
exit "$EXIT_CODE"
