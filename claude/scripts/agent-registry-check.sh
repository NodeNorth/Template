#!/usr/bin/env bash
# agent-registry-check.sh — Drift detector for the ~/.claude agent system.
#
# Keeps the three sources of truth in sync (see ~/.claude/docs/agent-system-evolution.md
# §"Register Change"):
#   1. Agent profiles on disk:  ~/.claude/agents/*.md   (top level only)
#   2. The registry index:      ~/.claude/agents/registry.yaml   (agents: list)
#   3. The scorecards:          ~/.claude/metadata/agent_scorecards.md
#
# Subdirectories ~/.claude/agents/_proposals/ and _archive/ are intentionally NOT
# scanned (the *.md glob is top-level only): proposed/archived agents are not active
# and must not appear in the registry's `agents:` list.
#
# Flags five kinds of drift:
#   UNREGISTERED            — profile .md on disk with no registry entry.
#   MISSING-PROFILE         — registry entry with no profile .md on disk.
#   MISSING-SCORECARD       — registry entry with no scorecard table row.
#   MISSING-ANCHOR          — registry entry with no <a id="..."> anchor in the scorecards.
#   INVALID-INTEGRATES-WITH — integrates_with: [...] references a name not in the registry.
#
# Pure read-only. No network calls, no writes.
#
# Usage:
#   agent-registry-check.sh            # human-readable report
#   agent-registry-check.sh --quiet    # only print drift (silent if clean) — good for cron/hooks
#   agent-registry-check.sh -h | --help
#
# Exit codes:
#   0  no drift (or --quiet with nothing to report)
#   1  drift detected
#   2  bad usage / missing input files
#
# Owner: user. Registered in ~/.claude/scripts/README.md.

set -euo pipefail

AGENTS_DIR="${AGENTS_DIR:-$HOME/.claude/agents}"
REGISTRY="${AGENT_REGISTRY:-$HOME/.claude/agents/registry.yaml}"
SCORECARDS="${AGENT_SCORECARDS:-$HOME/.claude/metadata/agent_scorecards.md}"
QUIET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --quiet) QUIET=1 ;;
    -h|--help) sed -n '2,33p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "agent-registry-check.sh: unknown arg '$1'" >&2; exit 2 ;;
  esac
  shift
done

[ -d "$AGENTS_DIR" ] || { echo "agent-registry-check.sh: cannot read dir $AGENTS_DIR" >&2; exit 2; }
[ -r "$REGISTRY" ]   || { echo "agent-registry-check.sh: cannot read $REGISTRY" >&2; exit 2; }
[ -r "$SCORECARDS" ] || { echo "agent-registry-check.sh: cannot read $SCORECARDS" >&2; exit 2; }

# --- Profiles on disk: top-level *.md basenames (skips _proposals/, _archive/) ---
profiles_on_disk() {
  find "$AGENTS_DIR" -maxdepth 1 -type f -name '*.md' -exec basename {} .md \; | sort -u
}

# --- Registry agent names: parse the "agents:" block only ---------------------
# A name line looks like "  - name: orchestrator". The block ends at the next
# top-level key (e.g. proposed_agents:, archived_agents:). proposed/archived
# agents live under separate keys and are intentionally NOT cross-checked here.
registry_names() {
  awk '
    /^agents:/ { inblock=1; next }
    /^[a-z_]+:/ { if ($1 != "agents:") inblock=0 }
    inblock && $1=="-" && $2=="name:" { print $3 }
  ' "$REGISTRY" | sort -u
}

PROF_TMP="$(mktemp)"; REG_TMP="$(mktemp)"
trap 'rm -f "$PROF_TMP" "$REG_TMP"' EXIT
profiles_on_disk > "$PROF_TMP"
registry_names   > "$REG_TMP"

reg_count="$(wc -l < "$REG_TMP" | tr -d ' ')"

drift=0
unreg=""; missprof=""; missscore=""; missanchor=""; missinteg=""

# UNREGISTERED: profile on disk, not in registry.
while IFS= read -r name; do
  [ -z "$name" ] && continue
  unreg+="  - ${name} (agents/${name}.md exists, no registry entry)\n"; drift=1
done < <(comm -23 "$PROF_TMP" "$REG_TMP")

# MISSING-PROFILE: registry entry, no profile on disk.
while IFS= read -r name; do
  [ -z "$name" ] && continue
  missprof+="  - ${name} (registry entry, no agents/${name}.md)\n"; drift=1
done < <(comm -13 "$PROF_TMP" "$REG_TMP")

# Scorecard row + anchor for each registry name.
while IFS= read -r name; do
  [ -z "$name" ] && continue
  grep -qE "^\| ${name} \|" "$SCORECARDS" || { missscore+="  - ${name} (no scorecard table row)\n"; drift=1; }
  grep -qE "id=\"${name}\""  "$SCORECARDS" || { missanchor+="  - ${name} (no <a id> anchor)\n"; drift=1; }
done < "$REG_TMP"

# INVALID-INTEGRATES-WITH: integrates_with entry names an agent not in the registry.
# Parses only the `agents:` block (same awk block-guard as registry_names).
# Handles flow-style arrays: integrates_with: [a, b, c]
# Uses BSD-awk-compatible parsing (no 3-arg match): strips the surrounding
# "integrates_with: [" prefix and trailing "]" via sub/gsub, then splits on ", ".
while IFS='|' read -r owner_name ref_name; do
  grep -qxF "$ref_name" "$REG_TMP" || { missinteg+="  - ${owner_name} integrates_with: '${ref_name}' (not a registered agent)\n"; drift=1; }
done < <(awk '
  /^agents:/ { inblock=1; next }
  /^[a-z_]+:/ { if ($1 != "agents:") inblock=0 }
  inblock && $1=="-" && $2=="name:" { owner=$3 }
  inblock && /integrates_with:/ && /\[/ {
    line=$0
    sub(/^[^[]*\[/, "", line)   # drop everything up to and including "["
    sub(/\].*$/, "", line)      # drop "]" and anything after
    n = split(line, refs, /[, ]+/)
    for (i=1; i<=n; i++) {
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", refs[i])
      if (refs[i] != "") print owner "|" refs[i]
    }
  }
' "$REGISTRY")

if [ "$drift" -eq 0 ]; then
  [ "$QUIET" -eq 1 ] || echo "agent-registry-check: OK — ${reg_count} registered agents all have a profile, scorecard row, anchor, and valid integrates_with references."
  exit 0
fi

echo "agent-registry-check: DRIFT DETECTED"
[ -n "$unreg" ]      && { echo ""; echo "UNREGISTERED (profile on disk, no registry entry):"; printf "%b" "$unreg"; }
[ -n "$missprof" ]   && { echo ""; echo "MISSING-PROFILE (registry entry, no profile .md):"; printf "%b" "$missprof"; }
[ -n "$missscore" ]  && { echo ""; echo "MISSING-SCORECARD (registry entry, no scorecard row):"; printf "%b" "$missscore"; }
[ -n "$missanchor" ] && { echo ""; echo "MISSING-ANCHOR (registry entry, no <a id> anchor in scorecards):"; printf "%b" "$missanchor"; }
[ -n "$missinteg" ]  && { echo ""; echo "INVALID-INTEGRATES-WITH (integrates_with references an unregistered agent name):"; printf "%b" "$missinteg"; }
echo ""
echo "Resolve by updating registry.yaml, agent_scorecards.md, or the agents/ profiles so all three agree."
exit 1
