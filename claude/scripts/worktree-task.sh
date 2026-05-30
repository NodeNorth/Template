#!/usr/bin/env bash
# worktree-task.sh — one task = one git worktree, the your-org way (ADR-0014).
#
# Formalizes the existing `_agent-worktrees/<repo>/<task>` convention
# (your-org-infrastructure/docs/ai/COOPERATIVE_TERMINAL_AGENTS.md) into a helper
# that creates an isolated worktree on its own branch and seeds the per-task files
# (TASK_PLAN / SESSION_LOG / CHANGE_SUMMARY) from templates. Each session works in
# its own worktree so concurrent sessions never edit the same checkout.
#
# Usage:
#   worktree-task.sh start <repo-path> <task-id> [short-name] [--base REF] [--worktrees-root DIR]
#   worktree-task.sh list  [repo-path]
#   worktree-task.sh clean <repo-path> <task-id> [short-name] [--force]
#   worktree-task.sh --help
#
# Convention: worktree at <root>/<repo>/<task-id>[-short] on branch agent/<task-id>[-short].
# Default root: ~/Projects/your-org/_agent-worktrees  (override with --worktrees-root)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/coord-common.sh
. "$SCRIPT_DIR/lib/coord-common.sh"
TEMPLATES="$HOME/.claude/templates/worktree-task"
DEFAULT_ROOT="$HOME/Projects/your-org/_agent-worktrees"

usage() { sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
die() { echo "worktree-task: $*" >&2; exit 2; }

_slug() {  # task-id + optional short -> slug
  local id="$1" short="${2:-}"
  if [ -n "$short" ]; then printf '%s-%s' "$id" "$short"; else printf '%s' "$id"; fi
}

_seed() {  # $1=worktree $2=repo $3=task $4=branch
  local wt="$1" repo="$2" task="$3" branch="$4" now; now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  local session; session="$(coord_self_session)"
  local t
  for t in TASK_PLAN SESSION_LOG CHANGE_SUMMARY; do
    [ -f "$TEMPLATES/$t.md" ] || continue
    [ -f "$wt/$t.md" ] && continue   # never clobber existing
    sed -e "s|{{TASK_ID}}|$task|g" -e "s|{{REPO}}|$repo|g" \
        -e "s|{{BRANCH}}|$branch|g" -e "s|{{WORKTREE}}|$wt|g" \
        -e "s|{{CREATED}}|$now|g" -e "s|{{SESSION}}|$session|g" \
        "$TEMPLATES/$t.md" > "$wt/$t.md"
  done
}

cmd_start() {
  local repo="${1:-}" task="${2:-}"; shift 2 2>/dev/null || die "start needs <repo-path> <task-id>"
  [ -n "$repo" ] && [ -n "$task" ] || die "start needs <repo-path> <task-id>"
  local short="" base="" root="$DEFAULT_ROOT"
  while [ $# -gt 0 ]; do case "$1" in
    --base) base="$2"; shift 2;; --worktrees-root) root="$2"; shift 2;;
    --*) die "unknown flag: $1";; *) short="$1"; shift;; esac; done
  [ -d "$repo/.git" ] || git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repo: $repo"
  local repo_name; repo_name="$(basename "$(cd "$repo" && pwd)")"
  local slug; slug="$(_slug "$task" "$short")"
  local branch="agent/$slug"
  local wt="$root/$repo_name/$slug"
  [ -e "$wt" ] && die "worktree already exists: $wt"
  mkdir -p "$root/$repo_name"
  echo "Creating worktree: $wt  (branch $branch)"
  if [ -n "$base" ]; then git -C "$repo" worktree add -b "$branch" "$wt" "$base";
  else git -C "$repo" worktree add -b "$branch" "$wt"; fi
  _seed "$wt" "$repo_name" "$task" "$branch"
  echo "Seeded task files. Open a session there, e.g.:"
  echo "    cd '$wt' && claude --permission-mode plan"
  echo "Claim the WP:  session-claim.sh claim $task --note '$repo_name $slug'"
}

cmd_list() {
  local repo="${1:-}"
  if [ -n "$repo" ]; then git -C "$repo" worktree list; return; fi
  local r
  for r in "$DEFAULT_ROOT"/*/; do :; done  # noop to keep set -u happy if empty
  echo "Worktrees under $DEFAULT_ROOT:"
  if [ -d "$DEFAULT_ROOT" ]; then find "$DEFAULT_ROOT" -maxdepth 2 -mindepth 2 -type d 2>/dev/null | sed 's/^/  /' || true; fi
  echo "(For git-tracked worktrees of a repo: worktree-task.sh list <repo-path>)"
}

cmd_clean() {
  local repo="${1:-}" task="${2:-}"; shift 2 2>/dev/null || die "clean needs <repo-path> <task-id>"
  [ -n "$repo" ] && [ -n "$task" ] || die "clean needs <repo-path> <task-id>"
  local short="" force=0 root="$DEFAULT_ROOT"
  while [ $# -gt 0 ]; do case "$1" in
    --force) force=1; shift;; --worktrees-root) root="$2"; shift 2;;
    --*) die "unknown flag: $1";; *) short="$1"; shift;; esac; done
  local repo_name; repo_name="$(basename "$(cd "$repo" && pwd)")"
  local slug; slug="$(_slug "$task" "$short")"; local wt="$root/$repo_name/$slug"
  [ -d "$wt" ] || die "no such worktree: $wt"
  if [ "$force" -eq 1 ]; then git -C "$repo" worktree remove --force "$wt";
  else git -C "$repo" worktree remove "$wt" || die "worktree not clean — commit/stash or pass --force"; fi
  echo "Removed worktree $wt (branch agent/$slug preserved)."
}

main() {
  local cmd="${1:-}"; shift 2>/dev/null || true
  case "$cmd" in
    start) cmd_start "$@";; list) cmd_list "$@";; clean) cmd_clean "$@";;
    -h|--help|help|"") usage;;
    *) die "unknown command: $cmd (try --help)";;
  esac
}
main "$@"
