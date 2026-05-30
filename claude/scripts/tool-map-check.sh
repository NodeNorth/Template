#!/usr/bin/env bash
# tool-map-check.sh — Drift detector for the cross-artifact tool index.
#
# Confirms that every command, script, and configured MCP server appears in the
# unified map (docs/tool-and-skill-map.md). Mirrors agent-registry-check.sh.
# It does NOT check skills (plugin-managed) or agents (covered by
# agent-registry-check.sh + registry.yaml).
#
# Usage:  tool-map-check.sh [--quiet] [-h|--help]
#
# Env overrides:
#   CLAUDE_DIR   Base dir (default: ~/.claude)
#   MAP_FILE     Map path  (default: $CLAUDE_DIR/docs/tool-and-skill-map.md)
#
# Flags (per artifact):
#   UNDOCUMENTED — exists on disk / in config but not referenced in the map.
#
# Exit codes:  0 in sync · 1 drift found · 2 bad usage / missing inputs
# Read-only.

set -euo pipefail

CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
MAP_FILE="${MAP_FILE:-$CLAUDE_DIR/docs/tool-and-skill-map.md}"
CMD_DIR="$CLAUDE_DIR/commands"
SCRIPTS_DIR="$CLAUDE_DIR/scripts"
CLAUDE_JSON="${CLAUDE_JSON:-$HOME/.claude.json}"
QUIET=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) sed -n '2,21p' "$0"; exit 0 ;;
    --quiet)   QUIET=1; shift ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

[[ -f "$MAP_FILE" ]] || { printf 'ERROR: map not found: %s\n' "$MAP_FILE" >&2; exit 2; }

MAP_TEXT="$(cat "$MAP_FILE")"
DRIFT=0
say() { [[ "$QUIET" == "1" ]] || printf '%s\n' "$*"; }

say "# Tool-Map Drift Check"
say ""
say "Map: $MAP_FILE"

# ── commands: each /name must appear in the map ───────────────────────────────
say ""
say "## Commands"
if [[ -d "$CMD_DIR" ]]; then
  for f in "$CMD_DIR"/*.md; do
    [[ -e "$f" ]] || continue
    name="$(basename "$f" .md)"
    if printf '%s' "$MAP_TEXT" | grep -qF "/$name"; then
      :
    else
      say "  UNDOCUMENTED: /$name"
      DRIFT=1
    fi
  done
fi
[[ "$DRIFT" == "0" ]] && say "  (all commands documented)"

# ── scripts: each filename must appear in the map ─────────────────────────────
say ""
say "## Scripts"
SCRIPT_DRIFT=0
if [[ -d "$SCRIPTS_DIR" ]]; then
  for f in "$SCRIPTS_DIR"/*.sh "$SCRIPTS_DIR"/*.py; do
    [[ -e "$f" ]] || continue
    name="$(basename "$f")"
    if printf '%s' "$MAP_TEXT" | grep -qF "$name"; then
      :
    else
      say "  UNDOCUMENTED: $name"
      DRIFT=1; SCRIPT_DRIFT=1
    fi
  done
fi
[[ "$SCRIPT_DRIFT" == "0" ]] && say "  (all scripts documented)"

# ── MCP servers: each configured name must appear in the map ──────────────────
say ""
say "## MCP servers"
MCP_DRIFT=0
if [[ -f "$CLAUDE_JSON" ]] && command -v python3 >/dev/null 2>&1; then
  NAMES="$(python3 -c '
import json, os, sys
data = json.load(open(os.path.expanduser(sys.argv[1])))
seen = []
def add(servers):
    for n in (servers or {}):
        if n not in seen: seen.append(n)
add(data.get("mcpServers"))
for _p, pc in (data.get("projects") or {}).items(): add(pc.get("mcpServers"))
print("\n".join(seen))
' "$CLAUDE_JSON")"
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    if printf '%s' "$MAP_TEXT" | grep -qF "$name"; then
      :
    else
      say "  UNDOCUMENTED: $name"
      DRIFT=1; MCP_DRIFT=1
    fi
  done <<<"$NAMES"
  [[ "$MCP_DRIFT" == "0" ]] && say "  (all configured MCP servers documented)"
else
  say "  (skipped — no config or python3)"
fi

# ── summary ───────────────────────────────────────────────────────────────────
say ""
say "## Summary"
if [[ "$DRIFT" == "0" ]]; then
  say "In sync — every command, script, and MCP server is referenced in the map."
else
  say "Drift found — add the UNDOCUMENTED items above to $MAP_FILE."
fi

exit "$DRIFT"
