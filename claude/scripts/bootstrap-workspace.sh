#!/usr/bin/env bash
# bootstrap-workspace.sh — Scaffolds the workspace baseline into a target project directory.
#
# Usage:
#   bootstrap-workspace.sh TARGET_DIR [--force]
#
# Behaviour:
#   - Copies ~/.claude/templates/workspace-baseline/* into TARGET_DIR.
#   - Idempotent: existing files are kept (use --force to overwrite).
#   - Creates all directories from the template.
#   - Prints a summary of created vs. skipped files.
#
# Safety:
#   - Refuses to run on /, /home, /Users, $HOME directly.
#   - Refuses to run on a directory containing > 50 files unless --force.

set -euo pipefail

TEMPLATE="$HOME/.claude/templates/workspace-baseline"
TARGET=""
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --force) FORCE=1; shift ;;
    -h|--help)
      sed -n '2,15p' "$0"
      exit 0
      ;;
    *)
      if [[ -z "$TARGET" ]]; then TARGET="$1"; else echo "Unknown arg: $1" >&2; exit 2; fi
      shift
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "ERROR: TARGET_DIR is required" >&2
  echo "Usage: bootstrap-workspace.sh TARGET_DIR [--force]" >&2
  exit 2
fi

# Resolve absolute path.
TARGET="$(cd "$(dirname "$TARGET")" 2>/dev/null && pwd)/$(basename "$TARGET")" || {
  mkdir -p "$TARGET"
  TARGET="$(cd "$TARGET" && pwd)"
}

# Safety checks.
case "$TARGET" in
  /|/home|/Users|"$HOME")
    echo "ERROR: refusing to bootstrap into a top-level directory: $TARGET" >&2
    exit 4
    ;;
esac

if [[ ! -d "$TEMPLATE" ]]; then
  echo "ERROR: template not found: $TEMPLATE" >&2
  exit 5
fi

mkdir -p "$TARGET"

# Refuse on large existing projects unless --force.
if [[ $FORCE -eq 0 ]]; then
  EXISTING_FILES="$(find "$TARGET" -type f 2>/dev/null | wc -l | tr -d ' ')"
  if [[ "$EXISTING_FILES" -gt 50 ]]; then
    echo "ERROR: target has $EXISTING_FILES files. Use --force to bootstrap anyway." >&2
    exit 6
  fi
fi

echo "Bootstrapping workspace baseline:"
echo "  template: $TEMPLATE"
echo "  target:   $TARGET"
echo "  force:    $FORCE"
echo

CREATED=0
SKIPPED=0

# Copy template tree, preserving structure. Use cp -n by default (no-clobber) unless --force.
while IFS= read -r -d '' src; do
  rel="${src#$TEMPLATE/}"
  dst="$TARGET/$rel"
  if [[ -d "$src" ]]; then
    mkdir -p "$dst"
    continue
  fi
  if [[ -e "$dst" && $FORCE -eq 0 ]]; then
    echo "  skip   $rel"
    SKIPPED=$((SKIPPED+1))
  else
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
    echo "  create $rel"
    CREATED=$((CREATED+1))
  fi
done < <(find "$TEMPLATE" -mindepth 1 -print0)

echo
echo "Done. Created: $CREATED  Skipped: $SKIPPED"
echo "Next: review $TARGET/AGENTS.md and commit the scaffold to Git."
