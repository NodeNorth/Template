#!/usr/bin/env bash
# ssh-hosts-check.sh — Drift detector between ~/.ssh/config and the ssh-operator approved-hosts list.
#
# The ssh-operator agent (~/.claude/agents/ssh-operator.md) only connects to hosts listed in
# ~/.claude/metadata/ssh-approved-hosts.md, matching on BOTH alias AND hostname/IP (Rule 3).
# This script flags three kinds of drift so the approved list stays trustworthy:
#
#   1. UNTRACKED  — Host alias in ~/.ssh/config but NOT in the approved-hosts table.
#   2. STALE      — Alias in approved-hosts but NOT in ~/.ssh/config (config removed / renamed).
#   3. IP MISMATCH — Alias in both, but the HostName/IP differs between the two sources.
#
# Opt-out: an Active-Hosts row tagged with the token "no-ssh-config" is exempt from
# STALE detection — for DHCP / match-by-IP / transient hosts that intentionally have
# no stable ~/.ssh/config alias (e.g. example-dev-vm).
#
# Pure read-only. No network calls, no writes, no SSH connections.
#
# Usage:
#   ssh-hosts-check.sh                 # human-readable report
#   ssh-hosts-check.sh --quiet         # only print drift (silent if clean) — good for cron/hooks
#   ssh-hosts-check.sh -h | --help
#
# Exit codes:
#   0  no drift (or --quiet with nothing to report)
#   1  drift detected
#   2  bad usage / missing input files
#
# Owner: user. Registered in ~/.claude/scripts/README.md.

set -euo pipefail

SSH_CONFIG="${SSH_CONFIG:-$HOME/.ssh/config}"
APPROVED="${APPROVED_HOSTS:-$HOME/.claude/metadata/ssh-approved-hosts.md}"
QUIET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --quiet) QUIET=1 ;;
    -h|--help) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "ssh-hosts-check.sh: unknown arg '$1'" >&2; exit 2 ;;
  esac
  shift
done

[ -r "$SSH_CONFIG" ] || { echo "ssh-hosts-check.sh: cannot read $SSH_CONFIG" >&2; exit 2; }
[ -r "$APPROVED" ]   || { echo "ssh-hosts-check.sh: cannot read $APPROVED" >&2; exit 2; }

# --- Parse ~/.ssh/config: alias<TAB>hostname ----------------------------------
# Handles multiple "Host a b" aliases per block; ignores wildcard (*) entries.
ssh_pairs() {
  awk '
    tolower($1)=="host" {
      delete aliases; n=0
      for (i=2;i<=NF;i++) if ($i !~ /[*?]/) aliases[++n]=$i
      hostname=""
      next
    }
    tolower($1)=="hostname" { hostname=$2 }
    # Emit when HostName is parsed: this body runs on every non-Host line (Host
    # lines `next` past it), so it fires right after `hostname` is set. n=0 then
    # blocks re-emission until the next Host block. (Emission is HostName-driven,
    # NOT "at the next Host line" — do not add an END block or it double-emits.)
    {
      if (n>0 && hostname!="") {
        for (i=1;i<=n;i++) print aliases[i] "\t" hostname
        n=0  # avoid duplicate emission until next Host block
      }
    }
  ' "$SSH_CONFIG" | sort -u
}

# --- Parse approved-hosts table: alias<TAB>ip ---------------------------------
# Matches table rows of the form: | `alias` | `1.2.3.4` | ... (Active Hosts only)
approved_pairs() {
  awk '
    /^## Active Hosts/      { inblock=1; next }
    /^## /                  { inblock=0 }
    inblock && /^\| `/ {
      line=$0
      # Opt-out: rows tagged "no-ssh-config" intentionally have no ~/.ssh/config
      # entry (DHCP / match-by-IP / transient hosts with no stable alias). Skip
      # them so they are not reported as STALE drift.
      if (line ~ /no-ssh-config/) next
      # strip backticks to simplify field extraction
      gsub(/`/,"",line)
      n=split(line, f, "|")
      # f[2]=alias, f[3]=hostname/ip (leading empty f[1] before first pipe)
      alias=f[2]; ip=f[3]
      gsub(/^[ \t]+|[ \t]+$/,"",alias)
      gsub(/^[ \t]+|[ \t]+$/,"",ip)
      if (alias!="" && alias!="Alias") print alias "\t" ip
    }
  ' "$APPROVED" | sort -u
}

SSH_TMP="$(mktemp)"; APP_TMP="$(mktemp)"
trap 'rm -f "$SSH_TMP" "$APP_TMP"' EXIT
ssh_pairs > "$SSH_TMP"
approved_pairs > "$APP_TMP"

active_count="$(wc -l < "$APP_TMP" | tr -d ' ')"

drift=0
untracked=""; stale=""; mismatch=""

# Full outer join on alias (field 1, tab-delimited). Missing side -> "—".
# Output columns: alias <TAB> ssh-hostname <TAB> approved-ip
# Portable across BSD (macOS) and GNU join. Single pipeline = no per-alias grep
# that could trip `set -e`.
MISS="—"
while IFS=$'\t' read -r alias sshhost appip; do
  [ -z "$alias" ] && continue
  if [ "$sshhost" = "$MISS" ]; then
    stale+="  - ${alias} (${appip}) — approved, NOT in ~/.ssh/config\n"
    drift=1
  elif [ "$appip" = "$MISS" ]; then
    untracked+="  - ${alias} (${sshhost}) — in ~/.ssh/config, NOT approved\n"
    drift=1
  elif [ "$sshhost" != "$appip" ]; then
    mismatch+="  - ${alias}: approved=${appip}  ssh-config=${sshhost}\n"
    drift=1
  fi
done < <(join -t "$(printf '\t')" -a 1 -a 2 -e "$MISS" -o '0,1.2,2.2' "$SSH_TMP" "$APP_TMP")

if [ "$drift" -eq 0 ]; then
  [ "$QUIET" -eq 1 ] || echo "ssh-hosts-check: OK — ~/.ssh/config and approved-hosts are in sync (${active_count} active hosts)."
  exit 0
fi

echo "ssh-hosts-check: DRIFT DETECTED"
[ -n "$untracked" ] && { echo ""; echo "UNTRACKED (in ssh config, not approved — ssh-operator will REFUSE these):"; printf "%b" "$untracked"; }
[ -n "$stale" ]     && { echo ""; echo "STALE (approved, but no ssh-config entry):"; printf "%b" "$stale"; }
[ -n "$mismatch" ]  && { echo ""; echo "IP MISMATCH (alias resolves differently in each source — Rule 3 dual-match will fail):"; printf "%b" "$mismatch"; }
echo ""
echo "Resolve by updating ~/.claude/metadata/ssh-approved-hosts.md or ~/.ssh/config so both agree."
exit 1
