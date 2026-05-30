#!/usr/bin/env bash
# gh-board-snapshot.sh — READ-ONLY triage snapshot of a GitHub Projects board.
#
# Produces a Markdown report of board items + hygiene flags (missing fields,
# stale, stuck In Progress, closed-still-on-board, likely duplicates). With
# --scan-repos it also lists open issues that are NOT yet on the board (inbox
# candidates) and flags issues missing triage labels.
#
# This script NEVER mutates the board or any issue. It only calls read-only
# `gh project item-list / view` and `gh issue list`. Mutations are the job of
# the /board-maintenance command, behind an approval gate. See ADR-0008 and
# ~/.claude/docs/runbooks/github-projects-maintenance.md
#
# Usage:
#   gh-board-snapshot.sh [--owner your-org] [--project 9] [--scan-repos]
#                        [--repos "a,b,c"] [--stale-days 21] [--inprogress-days 14]
set -euo pipefail

OWNER="your-org"
PROJECT="9"
SCAN_REPOS=0
STALE_DAYS=21
INPROGRESS_DAYS=14
# Default linked repos for your-org Command Center (override with --repos).
REPOS="your-org-website,your-org-infrastructure,your-org-mission-control,your-org-internal-services,your-org-docs,your-org-project-management,your-org-finance,your-org-n8n-workflows"

while [ $# -gt 0 ]; do
  case "$1" in
    --owner)          OWNER="$2"; shift 2 ;;
    --project)        PROJECT="$2"; shift 2 ;;
    --scan-repos)     SCAN_REPOS=1; shift ;;
    --repos)          REPOS="$2"; shift 2 ;;
    --stale-days)     STALE_DAYS="$2"; shift 2 ;;
    --inprogress-days) INPROGRESS_DAYS="$2"; shift 2 ;;
    -h|--help)
      grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

if ! command -v gh >/dev/null 2>&1; then
  echo "ERROR: gh (GitHub CLI) not found on PATH." >&2; exit 3
fi
if ! gh auth status >/dev/null 2>&1; then
  echo "ERROR: gh is not authenticated (run: gh auth status)." >&2; exit 3
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/issues"

# --- Read-only fetches ---------------------------------------------------------
# Board items.
if ! gh project item-list "$PROJECT" --owner "$OWNER" --format json --limit 500 \
      >"$TMP/items.json" 2>"$TMP/items.err"; then
  echo "ERROR: failed to read project $PROJECT for owner $OWNER:" >&2
  cat "$TMP/items.err" >&2
  exit 4
fi

# Open issues per repo (only when scanning).
if [ "$SCAN_REPOS" -eq 1 ]; then
  IFS=',' read -ra REPO_ARR <<< "$REPOS"
  for repo in "${REPO_ARR[@]}"; do
    repo="$(echo "$repo" | tr -d '[:space:]')"
    [ -z "$repo" ] && continue
    if gh issue list -R "$OWNER/$repo" --state open \
        --json number,title,updatedAt,url,labels --limit 300 \
        >"$TMP/issues/$repo.json" 2>/dev/null; then :; else
      echo "[]" >"$TMP/issues/$repo.json"   # repo missing/no access → empty, keep going
    fi
  done
fi

# --- Report (Python: stdlib json/datetime only — no venv needed) ---------------
SCAN_REPOS="$SCAN_REPOS" STALE_DAYS="$STALE_DAYS" INPROGRESS_DAYS="$INPROGRESS_DAYS" \
OWNER="$OWNER" PROJECT="$PROJECT" TMP="$TMP" python3 <<'PY'
import json, os, glob, re
from datetime import datetime, timezone

TMP = os.environ["TMP"]
OWNER = os.environ["OWNER"]; PROJECT = os.environ["PROJECT"]
SCAN = os.environ["SCAN_REPOS"] == "1"
STALE = int(os.environ["STALE_DAYS"]); INPROG = int(os.environ["INPROGRESS_DAYS"])
now = datetime.now(timezone.utc)

def norm(s): return re.sub(r'[^a-z0-9]', '', str(s).lower())
def days_since(iso):
    if not iso: return None
    try:
        dt = datetime.fromisoformat(iso.replace("Z", "+00:00"))
        return (now - dt).days
    except Exception:
        return None

with open(os.path.join(TMP, "items.json")) as f:
    board = json.load(f)
items = board.get("items", []) if isinstance(board, dict) else (board or [])

def field(item, name):
    """Best-effort custom-field lookup: gh key naming varies across versions."""
    target = norm(name)
    for k, v in item.items():
        if norm(k) == target:
            if isinstance(v, dict):  # single-select sometimes nested
                return v.get("name") or v.get("title") or None
            return v
    return None

def content(item):
    c = item.get("content") or {}
    return {
        "number": c.get("number"),
        "title": c.get("title") or item.get("title") or "(untitled)",
        "repo": c.get("repository") or "",
        "url": c.get("url") or "",
        "type": c.get("type") or "DraftIssue",
        "state": c.get("state") or "",
    }

out = []
def p(s=""): out.append(s)

p(f"# Board Snapshot — Project #{PROJECT} ({OWNER})")
p(f"_Generated {now.isoformat(timespec='seconds')} · READ-ONLY · stale>{STALE}d · stuck-in-progress>{INPROG}d_")
p("")
p(f"**Board items:** {len(items)}")
p("")

REQUIRED = ["Area", "Priority", "Work Type"]
seen_titles = {}
dup_flags, missing_flags, stuck_flags, closed_on_board = [], [], [], []

for it in items:
    c = content(it)
    label = f"{c['repo']}#{c['number']}" if c["number"] else c["title"][:50]
    # missing required fields
    miss = [r for r in REQUIRED if not field(it, r)]
    if miss:
        missing_flags.append(f"- `{label}` — {c['title'][:70]} → missing **{', '.join(miss)}**")
    # stuck in progress
    st = field(it, "Status")
    if st and norm(st) == norm("In Progress"):
        d = days_since(field(it, "Updated") or c.get("updatedAt"))
        if d is not None and d > INPROG:
            stuck_flags.append(f"- `{label}` — In Progress {d}d → check status / mark Blocked")
    # closed issue still on board
    if c["state"] and norm(c["state"]) == "closed":
        closed_on_board.append(f"- `{label}` — closed but still on board → archive/remove")
    # duplicate titles
    nt = norm(c["title"])
    if nt and nt in seen_titles:
        dup_flags.append(f"- `{label}` duplicates `{seen_titles[nt]}` — {c['title'][:60]}")
    else:
        seen_titles[nt] = label

def section(title, rows, empty="- none"):
    p(f"## {title}")
    p("\n".join(rows) if rows else empty)
    p("")

if items:
    section("Missing required fields (Area / Priority / Work Type)", missing_flags)
    section("Stuck In Progress", stuck_flags)
    section("Closed but still on board", closed_on_board)
    section("Likely duplicate titles (board)", dup_flags)
else:
    p("> Board is empty — no items to triage. Run with `--scan-repos` to find open issues to add.")
    p("")

# --- Repo scan: open issues not yet on the board -------------------------------
if SCAN:
    board_urls = {content(it)["url"] for it in items if content(it)["url"]}
    inbox, untriaged, stale_issues, dup_issues = [], [], [], []
    seen = {}
    files = sorted(glob.glob(os.path.join(TMP, "issues", "*.json")))
    total_open = 0
    for fp in files:
        repo = os.path.splitext(os.path.basename(fp))[0]
        try:
            issues = json.load(open(fp))
        except Exception:
            issues = []
        for iss in issues:
            total_open += 1
            num = iss.get("number"); title = iss.get("title", "")
            url = iss.get("url", ""); label = f"{repo}#{num}"
            labels = {l.get("name", "") for l in (iss.get("labels") or [])}
            on_board = url in board_urls
            if not on_board:
                inbox.append(f"- `{label}` — {title[:70]}")
            has_type = any(l.startswith("type:") for l in labels)
            has_area = any(l.startswith("area:") for l in labels)
            has_prio = any(l.startswith("priority:") for l in labels)
            missing = [n for n, ok in (("type", has_type), ("area", has_area), ("priority", has_prio)) if not ok]
            if missing:
                untriaged.append(f"- `{label}` → missing label(s): **{', '.join(missing)}**")
            d = days_since(iss.get("updatedAt"))
            if d is not None and d > STALE:
                stale_issues.append(f"- `{label}` — no update {d}d → {title[:55]}")
            nt = norm(title)
            if nt and nt in seen:
                dup_issues.append(f"- `{label}` ~ `{seen[nt]}` — {title[:55]}")
            else:
                seen[nt] = label

    p("---")
    p(f"## Repo scan — {total_open} open issue(s) across {len(files)} repo(s)")
    p("")
    section("Inbox candidates (open issues NOT on the board)", inbox)
    section("Untriaged (missing type:/area:/priority: label)", untriaged)
    section(f"Stale open issues (no update >{STALE}d)", stale_issues)
    section("Likely duplicate titles (cross-repo)", dup_issues)

p("---")
p("_Read-only snapshot. Propose mutations via `/board-maintenance` (approval-gated). See ADR-0008._")
print("\n".join(out))
PY
