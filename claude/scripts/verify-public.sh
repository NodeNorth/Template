#!/usr/bin/env bash
# verify-public.sh — pre-publish verification for a repo/workspace intended to be
# public. Designed to run clean on a security-heavy repo (it requires real secret
# *bodies*, not prose about secrets) while still failing hard on genuine leaks.
#
# FAIL (exit 1) on:   real secret-bearing filenames · real token/key bodies
#                     (GitHub/GitLab/AWS/Slack tokens, PEM private keys) ·
#                     any org-forbidden term listed in .sanitize-denylist.txt
# WARN (non-fatal):   RFC-1918 private IPs · secret-shaped key:value prose ·
#                     gitleaks / shellcheck / mkdocs build (if those tools exist)
#
# Usage:  verify-public.sh [DIR] [--strict-warn]
#   DIR defaults to the current directory.
#   --strict-warn promotes warnings to failures.
#
# Org-specific forbidden terms (brand/client/personal names) go, one ERE per line
# (# comments allowed), in a gitignored  <DIR>/.sanitize-denylist.txt  — so the
# list itself is never published. See .sanitize-denylist.example.txt.
set -uo pipefail

DIR="."
STRICT_WARN=0
for a in "$@"; do
  case "$a" in
    --strict-warn) STRICT_WARN=1 ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "verify-public: unknown option: $a" >&2; exit 2 ;;
    *) DIR="$a" ;;
  esac
done
[ -d "$DIR" ] || { echo "verify-public: not a directory: $DIR" >&2; exit 2; }

FAIL=0
WARN=0
# Files that legitimately contain secret-shaped *patterns* (their own regexes /
# fixtures / policy prose) — excluded from the content greps to avoid self-matches.
EXCL=( --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=.venv
       --exclude=verify-public.sh --exclude=sanitize-workspace.py
       --exclude='*.fixtures.sh' --exclude=block-dangerous-bash.sh
       --exclude='check_secrets*' --exclude=taint-gate.sh
       --exclude=.sanitize-denylist.txt --exclude=.sanitize-denylist.example.txt )

say()  { printf '%s\n' "$*"; }
fail() { echo "  ✗ FAIL: $1"; FAIL=$((FAIL+1)); }
warn() { if [ "$STRICT_WARN" -eq 1 ]; then fail "$1 (promoted by --strict-warn)"; else echo "  ⚠ warn: $1"; WARN=$((WARN+1)); fi; }
okk()  { echo "  ✓ $1"; }

say "== verify-public: $DIR =="

# 1. Secret-bearing filenames (real ones, not *.example/*.sample/*.template).
say "1. secret-bearing filenames"
NAMES=$(find "$DIR" -type f \( \
    -iname '*.pem' -o -iname '*.key' -o -iname '*.p12' -o -iname '*.pfx' \
    -o -iname 'id_rsa*' -o -iname 'id_ed25519*' -o -iname '*wireguard*' \
    -o -iname '*.env' -o -iname '*secret*' -o -iname '*credential*' \) \
    -not -path '*/.git/*' 2>/dev/null \
    | grep -ivE '\.(example|sample|template|md|markdown|rst|py|sh|ipynb)$' || true)
if [ -n "$NAMES" ]; then while IFS= read -r f; do fail "secret-shaped filename: $f"; done <<< "$NAMES"; else okk "none"; fi

# 2. Real token / private-key BODIES (high-confidence; require an actual body).
say "2. token / private-key bodies"
TOKENS=$(grep -arnE "$DIR" "${EXCL[@]}" \
    -e 'gh[pousr]_[A-Za-z0-9]{36,}' -e 'github_pat_[A-Za-z0-9_]{20,}' \
    -e 'glpat-[A-Za-z0-9_-]{20,}' -e 'gldt-[A-Za-z0-9_-]{20,}' \
    -e 'AKIA[0-9A-Z]{16}' -e 'AIza[0-9A-Za-z_-]{35}' \
    -e 'sk-[A-Za-z0-9]{20,}' -e 'sk-proj-[A-Za-z0-9_-]{20,}' \
    -e 'sk_(live|test)_[A-Za-z0-9]{16,}' -e 'npm_[A-Za-z0-9]{36}' \
    -e 'xox[baprs]-[A-Za-z0-9-]{10,}' \
    -e 'eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.' \
    -e '^-+BEGIN [A-Z ]*PRIVATE KEY-+' 2>/dev/null || true)
if [ -n "$TOKENS" ]; then while IFS= read -r l; do fail "token/key body: ${l:0:120}"; done <<< "$TOKENS"; else okk "none"; fi

# 3. Org-forbidden terms (brand/client/personal), from a gitignored denylist.
say "3. org denylist (.sanitize-denylist.txt)"
DENY="$DIR/.sanitize-denylist.txt"
if [ -f "$DENY" ]; then
  while IFS= read -r pat; do
    [ -z "$pat" ] && continue; case "$pat" in \#*) continue;; esac
    HITS=$(grep -rInE "$DIR" "${EXCL[@]}" -e "$pat" 2>/dev/null || true)
    [ -n "$HITS" ] && while IFS= read -r l; do fail "denylist '$pat': ${l:0:100}"; done <<< "$HITS"
  done < "$DENY"
  [ "$FAIL" -eq 0 ] && okk "no denylist hits"
else
  warn "no .sanitize-denylist.txt (org brand/term enforcement disabled)"
fi

# 4. Private RFC-1918 IPs with real octets (placeholder x.x form is ignored).
say "4. private IPs"
IPS=$(grep -rInE "$DIR" "${EXCL[@]}" \
    -e '\b10(\.[0-9]{1,3}){3}\b' \
    -e '\b172\.(1[6-9]|2[0-9]|3[01])(\.[0-9]{1,3}){2}\b' \
    -e '\b192\.168(\.[0-9]{1,3}){2}\b' \
    -e '\b(fc|fd)[0-9a-f]{2}(:[0-9a-f]{1,4}){3,}' 2>/dev/null \
    | grep -vE '([0-9]{1,3}\.){1,2}x\.x' || true)
if [ -n "$IPS" ]; then while IFS= read -r l; do warn "private IP: ${l:0:100}"; done <<< "$IPS"; else okk "none"; fi

# 5. gitleaks (if installed).
say "5. gitleaks"
if command -v gitleaks >/dev/null 2>&1; then
  if gitleaks detect --source "$DIR" --no-git --redact >/dev/null 2>&1; then okk "clean"; else fail "gitleaks reported findings"; fi
else warn "gitleaks not installed (skipped)"; fi

# 6. shellcheck (if installed).
say "6. shellcheck"
if command -v shellcheck >/dev/null 2>&1; then
  SH_COUNT=$(find "$DIR" -name '*.sh' -not -path '*/.git/*' 2>/dev/null | wc -l | tr -d ' ')
  if [ "$SH_COUNT" -eq 0 ]; then okk "no .sh files";
  elif find "$DIR" -name '*.sh' -not -path '*/.git/*' -print0 2>/dev/null | xargs -0 shellcheck -S warning >/dev/null 2>&1; then okk "clean ($SH_COUNT scripts)";
  else warn "shellcheck findings"; fi
else warn "shellcheck not installed (skipped)"; fi

# 7. docs build (if an mkdocs site is present).
say "7. docs build"
if [ -f "$DIR/mkdocs.yml" ] && command -v mkdocs >/dev/null 2>&1; then
  ( cd "$DIR" && mkdocs build --strict >/dev/null 2>&1 ) && okk "mkdocs --strict ok" || fail "mkdocs build failed"
else okk "no mkdocs site (skipped)"; fi

say ""
say "verify-public: FAIL=$FAIL WARN=$WARN"
if [ "$FAIL" -eq 0 ]; then
  say "PASS — no high-confidence secrets found. This is BEST-EFFORT: run 'gitleaks detect"
  say "       --source . --no-git --redact' and review the output before publishing."
  exit 0
else
  say "BLOCKED — resolve failures before publishing."
  exit 1
fi
