#!/usr/bin/env bash
# install.sh — install the Claude operating-system template into ~/.claude
#
# Copies the claude/ payload into your Claude Code home (default: ~/.claude),
# backing up any existing install first. Idempotent and non-destructive: it never
# deletes your existing files — it moves them to a timestamped backup, then copies.
#
# Usage:
#   ./install.sh                 # install to ~/.claude (default)
#   CLAUDE_HOME=/path ./install.sh   # install to a custom location (good for a dry test)
#   ./install.sh --dry-run       # show what would happen, change nothing
#
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO_DIR/claude"
DEST="${CLAUDE_HOME:-$HOME/.claude}"
DRY_RUN=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

say()  { printf '%s\n' "$*"; }
run()  { if [ "$DRY_RUN" -eq 1 ]; then say "  [dry-run] $*"; else eval "$*"; fi; }

[ -d "$SRC" ] || { say "ERROR: payload not found at $SRC"; exit 1; }

say "== Claude OS template installer =="
say "Source : $SRC"
say "Target : $DEST"
[ "$DRY_RUN" -eq 1 ] && say "Mode   : DRY RUN (no changes)"
say ""

# 1) Back up an existing install
if [ -e "$DEST" ]; then
  BACKUP="${DEST}.backup-$(date +%Y%m%d-%H%M%S)"
  say "Existing install found → backing up to: $BACKUP"
  run "cp -a \"$DEST\" \"$BACKUP\""
fi

# 2) Copy payload (merge; does not delete unrelated files already in DEST)
say "Copying payload into $DEST ..."
run "mkdir -p \"$DEST\""
run "cp -a \"$SRC/.\" \"$DEST/\""

# 3) Make scripts executable
say "Setting script permissions ..."
run "find \"$DEST/scripts\" -name '*.sh' -exec chmod +x {} +"

# 4) Seed config from examples if not present
for pair in "settings.example.json:settings.json" \
            "settings.local.example.json:settings.local.json"; do
  ex="${pair%%:*}"; real="${pair##*:}"
  if [ ! -e "$DEST/$real" ] && [ -e "$DEST/$ex" ]; then
    say "Seeding $real from $ex (review & customize it)"
    run "cp \"$DEST/$ex\" \"$DEST/$real\""
  fi
done

say ""
say "== Next steps =="
say "1. Review and customize: $DEST/settings.json and $DEST/settings.local.json"
say "2. Fill placeholders (your-org, your-domain.example, your-vault). See docs/CUSTOMIZE.md"
say "3. Run the one-time init: open Claude Code here and say:"
say "     \"Read and execute ~/.claude/INIT.md\""
say "4. Read docs/GETTING-STARTED.md"
say ""
[ "$DRY_RUN" -eq 1 ] && say "(dry run complete — nothing was changed)"
