#!/usr/bin/env bash
# codex-delegate.sh — Orchestrator wrapper for delegating a task brief to Codex CLI.
#
# Usage:
#   codex-delegate.sh --brief PATH [--cwd DIR] [--dry-run] [--model MODEL] \
#                     [--reasoning LEVEL] [--sandbox MODE] [--approval POLICY]
#
# Per-task controls (override the global ~/.codex/config.toml). Codex is used
# generously (Claude Max 20x covers Claude tokens only; Codex is separate API spend
# the user has authorized maxing), so reasoning defaults to `high`; the sandbox still
# defaults safer than the global danger-full-access:
#   --reasoning  minimal|low|medium|high|xhigh                 (default: high)
#   --sandbox    read-only|workspace-write|danger-full-access  (default: workspace-write)
#   --approval   on-request|never                              (default: never)
#   --model      MODEL                                         (default: Codex config default)
#
# Reasoning guide: inspect/review -> low ; light edits -> medium ;
#                  normal coding -> high ; genuinely hard work -> xhigh.
# Sandbox guide:   read-and-report -> read-only ; repo edits -> workspace-write ;
#                  danger-full-access only when explicitly justified + approved.
# Approval note:   exec is non-interactive, so the SANDBOX is the real guardrail.
#                  'never' lets Codex work autonomously WITHIN the sandbox; use
#                  'on-request' only when babysitting a semi-interactive run.
#
# Behaviour:
#   - Requires `codex` on PATH (codex-cli >= 0.132.0 tested).
#   - Reads the brief file, runs `codex exec --skip-git-repo-check` with the brief
#     as the prompt, captures stdout+stderr into a transcript under
#     <cwd>/_working/codex-runs/<timestamp>-<brief-slug>.log
#   - With --dry-run prints the command it would run and exits 0.
#
# Safety:
#   - Defaults to workspace-write + never (NOT the global danger-full-access), so a
#     delegated run cannot touch the system outside cwd unless you explicitly pass
#     --sandbox danger-full-access.
#   - Refuses to run if the brief file contains likely secret material:
#     PASSWORD=/PASSWD=/API_KEY=/APIKEY=/TOKEN=/SECRET=/ACCESS_KEY=/PRIVATE_KEY=,
#     a "BEGIN ... PRIVATE KEY" PEM header, a postgres/mysql URL with inline
#     credentials, or an AWS access-key id (cheap secret guard — not exhaustive).
#   - Does not pass secrets via env; rely on Codex's existing auth at ~/.codex/auth.json.
#
# Exit codes: 0 ok · 2 usage · 3 codex not found · 4 secret guard ·
#   5 = engine EXHAUSTED (rate-limit / quota / usage-limit signature detected in the
#       transcript, regardless of Codex's own exit code — Codex may exit 0 while printing
#       "hit your usage limit") → orchestrator should FAIL OVER to another engine (see
#       "Cross-Engine Token Failover" in orchestrator.md).
#       Any OTHER non-zero code = genuine task failure (no exhaustion signature found).

set -euo pipefail

BRIEF=""
CWD=""
DRY_RUN=0
MODEL=""
REASONING="high"
SANDBOX="workspace-write"
APPROVAL="never"

print_help() { sed -n '2,43p' "$0"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --brief)     BRIEF="$2"; shift 2 ;;
    --cwd)       CWD="$2"; shift 2 ;;
    --model)     MODEL="$2"; shift 2 ;;
    --reasoning) REASONING="$2"; shift 2 ;;
    --sandbox)   SANDBOX="$2"; shift 2 ;;
    --approval)  APPROVAL="$2"; shift 2 ;;
    --dry-run)   DRY_RUN=1; shift ;;
    -h|--help)   print_help; exit 0 ;;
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

# Validate enum-style flags early so a typo fails fast (before spending tokens).
case "$REASONING" in minimal|low|medium|high|xhigh) ;; *)
  echo "ERROR: --reasoning must be one of: minimal low medium high xhigh" >&2; exit 2 ;; esac
case "$SANDBOX" in read-only|workspace-write|danger-full-access) ;; *)
  echo "ERROR: --sandbox must be one of: read-only workspace-write danger-full-access" >&2; exit 2 ;; esac
case "$APPROVAL" in on-request|never) ;; *)
  echo "ERROR: --approval must be one of: on-request never" >&2; exit 2 ;; esac

if ! command -v codex >/dev/null 2>&1; then
  echo "ERROR: codex CLI not found on PATH. Install with: npm i -g @openai/codex" >&2
  exit 3
fi

# Secret guard — extended pattern set (WP-005).
# Prints the PATTERN NAME (never the matched value) and exits 4 on any match.
# Each entry: "PATTERN_NAME" "grep_regex" case_flag
# Case flag: "-i" for case-insensitive, "" for case-sensitive (e.g. base64 tokens).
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
      grep -qiE -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; echo "       Use Infisical 'infisical run --env=<env> -- <cmd>' (recommended default) or 1Password 'op run -- <cmd>' on the Codex side." >&2; return 4; }
    elif [[ -n "$pflag" ]]; then
      grep -q "$pflag" -E -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; echo "       Use Infisical 'infisical run --env=<env> -- <cmd>' (recommended default) or 1Password 'op run -- <cmd>' on the Codex side." >&2; return 4; }
    else
      grep -qE -e "$pregex" "$file" 2>/dev/null && { echo "ERROR: secret guard matched pattern [$pname] in brief. Aborting." >&2; echo "       Use Infisical 'infisical run --env=<env> -- <cmd>' (recommended default) or 1Password 'op run -- <cmd>' on the Codex side." >&2; return 4; }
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
mkdir -p "$CWD/_working/codex-runs"
# Prune run-logs older than 14 days (non-fatal).
find "$CWD/_working/codex-runs" -name '*.log' -mtime +14 -delete 2>/dev/null || true

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
SLUG="$(basename "$BRIEF" | sed -E 's/[^A-Za-z0-9._-]+/-/g' | sed -E 's/\.md$//')"
LOG="$CWD/_working/codex-runs/${TIMESTAMP}-${SLUG}.log"

CMD=(codex exec --skip-git-repo-check --cd "$CWD")
CMD+=(--sandbox "$SANDBOX")
CMD+=(-c "model_reasoning_effort=$REASONING")
CMD+=(-c "approval_policy=$APPROVAL")
if [[ -n "$MODEL" ]]; then
  CMD+=(--model "$MODEL")
fi
# Brief is piped to codex on STDIN (not passed as an argv prompt): large briefs
# don't hit ARG_MAX and the content doesn't appear in `ps`. codex reads
# instructions from stdin when no PROMPT argument is given.

if [[ $DRY_RUN -eq 1 ]]; then
  printf 'DRY RUN — would execute:\n'
  printf '  %q ' "${CMD[@]}"; printf '\n'
  printf '  (brief piped on stdin from: %s)\n' "$BRIEF"
  printf 'Transcript would be written to: %s\n' "$LOG"
  exit 0
fi

echo "Codex delegation starting at $TIMESTAMP"
echo "  cwd:        $CWD"
echo "  brief:      $BRIEF"
echo "  model:      ${MODEL:-<codex default>}"
echo "  reasoning:  $REASONING"
echo "  sandbox:    $SANDBOX"
echo "  approval:   $APPROVAL"
echo "  transcript: $LOG"
echo

{
  echo "===== codex-delegate.sh transcript ====="
  echo "timestamp:  $TIMESTAMP"
  echo "cwd:        $CWD"
  echo "brief:      $BRIEF"
  echo "model:      ${MODEL:-<codex default>}"
  echo "reasoning:  $REASONING"
  echo "sandbox:    $SANDBOX"
  echo "approval:   $APPROVAL"
  echo "===== brief ====="
  cat "$BRIEF"
  echo "===== codex stdout/stderr ====="
} >"$LOG"
chmod 600 "$LOG"  # Belt-and-suspenders: umask 077 already enforces this.

cat "$BRIEF" | "${CMD[@]}" 2>&1 | tee -a "$LOG"
EXIT_CODE="${PIPESTATUS[1]}"

# --- Cross-engine failover signal ------------------------------------------
# Exit 5 ("engine exhausted") when Codex's OWN output contains a usage-limit
# or rate-limit signal, so the orchestrator can FAIL OVER to another engine.
#
# TWO bugs this addresses:
#   Bug 1 (false positive): the transcript contains both the brief AND any file
#     content Codex wrote/echoed — bare substrings like "quota" or "rate-limit"
#     match legitimate doc content (e.g. a threat-model that discusses rate
#     limiting). FIX: scan ONLY the "===== codex stdout/stderr =====" section
#     of the log (everything after that sentinel), so brief content and Codex-
#     edited file snippets echoed before the sentinel are excluded.  Use EXACT
#     multi-word phrases that Codex (and the OpenAI API) actually emit — not
#     bare single words like "quota".
#   Bug 2 (false negative): Codex can exit 0 while printing a usage-limit
#     message.  FIX: check UNCONDITIONALLY — the grep runs regardless of
#     EXIT_CODE so exit-0 + exhaustion message still yields exit 5.
#
# EXHAUSTION_RE matches only full phrases emitted by the Codex CLI or the
# underlying OpenAI API:
#   "You've reached your usage limit" / "hit your usage limit" / "usage limit reached"
#   "rate limit reached" / "rate limited"
#   "429 Too Many Requests" / HTTP 429 with surrounding context
#   "RESOURCE_EXHAUSTED"  (gRPC / Google-style quota error)
#   "insufficient_quota" / "exceeded your current quota"
#   "purchase more credits" / "try again after" / "try again at"
#   "quota exceeded"
# Deliberately excluded bare words: "quota", "rate", "limit", "exhaustion" —
# these are too common in normal technical writing.
EXHAUSTION_RE='you.?ve reached your usage limit|hit your usage limit|usage limit reached|rate limit reached|rate[ -]limited|429 too many requests|resource_exhausted|insufficient_quota|exceeded your current quota|purchase more credits|try again after|try again at [0-9]|quota exceeded'

# Extract only the Codex stdout/stderr section (after the sentinel line).
# awk prints from the line AFTER "===== codex stdout/stderr =====" to EOF.
CODEX_OUTPUT_SECTION="$(awk '/^===== codex stdout\/stderr =====/{found=1; next} found' "$LOG")"

if echo "$CODEX_OUTPUT_SECTION" | grep -qiE "$EXHAUSTION_RE"; then
  echo
  echo "Exhaustion signature detected in Codex output (Codex exit $EXIT_CODE) → signalling EXHAUSTED (exit 5)." >&2
  echo "Codex is at its usage limit. Orchestrator: fail over to another engine. Transcript: $LOG" >&2
  exit 5
fi

echo
echo "Codex exit: $EXIT_CODE — transcript: $LOG"
exit "$EXIT_CODE"
