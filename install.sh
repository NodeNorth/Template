#!/usr/bin/env bash
# install.sh — install the Claude operating-system template into ~/.claude
#
# DEFAULT IS SAFE: it creates only files that do NOT already exist and never
# overwrites your existing files. Any file that exists and differs is reported
# as a conflict and left untouched. Use --overwrite to replace existing files
# (a full timestamped backup of the target is taken first). Use --restore to
# roll back to a backup.
#
# Usage:
#   ./install.sh                 # SAFE: add missing files, list conflicts
#   ./install.sh --overwrite     # replace differing files (backs up target first)
#   ./install.sh --dry-run       # show what would happen, change nothing
#   ./install.sh --restore DIR   # restore a backup directory into the target
#   CLAUDE_HOME=/path ./install.sh   # install to a custom location (good for a dry test)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO_DIR/claude"
DEST="${CLAUDE_HOME:-$HOME/.claude}"
DRY_RUN=0; OVERWRITE=0; RESTORE_DIR=""

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --overwrite) OVERWRITE=1; shift ;;
    --restore) RESTORE_DIR="${2:-}"; [ -n "$RESTORE_DIR" ] || { echo "ERROR: --restore needs a backup dir"; exit 2; }; shift 2 ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "ERROR: unknown argument: $1 (try --help)"; exit 2 ;;
  esac
done

say() { printf '%s\n' "$*"; }
run() { if [ "$DRY_RUN" -eq 1 ]; then say "  [dry-run] $*"; else eval "$*"; fi; }

# --- restore mode ---
if [ -n "$RESTORE_DIR" ]; then
  [ -d "$RESTORE_DIR" ] || { say "ERROR: backup dir not found: $RESTORE_DIR"; exit 1; }
  say "== Restore =="
  say "From : $RESTORE_DIR"
  say "Into : $DEST"
  run "cp -a \"$RESTORE_DIR/.\" \"$DEST/\""
  say "Restore complete."
  exit 0
fi

[ -d "$SRC" ] || { say "ERROR: payload not found at $SRC"; exit 1; }

say "== Claude OS template installer =="
say "Source : $SRC"
say "Target : $DEST"
if [ "$OVERWRITE" -eq 1 ]; then say "Mode   : OVERWRITE (differing files replaced; backup taken first)";
else say "Mode   : SAFE (add missing only; conflicts listed, not changed)"; fi
[ "$DRY_RUN" -eq 1 ] && say "         DRY RUN — nothing will change"
say ""

# Overwrite mode backs up the whole target first.
if [ "$OVERWRITE" -eq 1 ] && [ -e "$DEST" ]; then
  BACKUP="${DEST}.backup-$(date +%Y%m%d-%H%M%S)"
  say "Backing up existing target → $BACKUP"
  run "cp -a \"$DEST\" \"$BACKUP\""
  say "  (roll back any time with: ./install.sh --restore \"$BACKUP\")"
  say ""
fi

run "mkdir -p \"$DEST\""

created=0; unchanged=0; overwritten=0; conflicts=0; CONFLICT_LIST=""
while IFS= read -r -d '' f; do
  rel="${f#"$SRC"/}"
  dst="$DEST/$rel"
  if [ ! -e "$dst" ]; then
    d="$(dirname "$dst")"
    run "mkdir -p \"$d\""
    run "cp -a \"$f\" \"$dst\""
    created=$((created+1))
  elif cmp -s "$f" "$dst"; then
    unchanged=$((unchanged+1))
  elif [ "$OVERWRITE" -eq 1 ]; then
    run "cp -a \"$f\" \"$dst\""
    overwritten=$((overwritten+1))
  else
    conflicts=$((conflicts+1))
    CONFLICT_LIST="${CONFLICT_LIST}  ! ${rel}"$'\n'
  fi
done < <(find "$SRC" -type f -print0)

say "Files: created=$created  unchanged=$unchanged  overwritten=$overwritten  conflicts=$conflicts"
if [ "$conflicts" -gt 0 ]; then
  say ""
  say "Conflicts (exist and differ — left UNCHANGED). Re-run with --overwrite to replace:"
  printf '%s' "$CONFLICT_LIST"
fi

# Make scripts executable
run "find \"$DEST/scripts\" -name '*.sh' -exec chmod +x {} + 2>/dev/null || true"
run "find \"$DEST/scripts\" -name '*.py' -exec chmod +x {} + 2>/dev/null || true"

# Seed config from examples if not present (never overwrites a real config).
for pair in "settings.example.json:settings.json" \
            "settings.local.example.json:settings.local.json"; do
  ex="${pair%%:*}"; real="${pair##*:}"
  if [ ! -e "$DEST/$real" ] && [ -e "$DEST/$ex" ]; then
    say "Seeding $real from $ex (safe profile — review & customize)"
    run "cp \"$DEST/$ex\" \"$DEST/$real\""
  fi
done

say ""
say "== Next steps =="
say "1. Review/customize $DEST/settings.json and $DEST/settings.local.json"
say "   (the seeded settings.local.json is the SAFE profile; for more autonomy on a"
say "    trusted machine, copy settings.local.poweruser.example.json instead)"
say "2. Fill placeholders (your-org, your-domain.example, your-vault) — see docs/CUSTOMIZE.md"
say "3. Run the one-time init: open Claude Code here and say:"
say "     \"Read and execute ~/.claude/INIT.md\""
say "4. Read docs/GETTING-STARTED.md"
say ""
if [ "$DRY_RUN" -eq 1 ]; then say "(dry run complete — nothing was changed)"; fi
exit 0
