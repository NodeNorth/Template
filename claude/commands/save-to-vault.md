---
description: Save a dated session summary note to the your-org Obsidian vault (99_Logs/Claude/).
---

Summarize the current session as a dated vault note and commit it safely to the your-org Obsidian vault.

**Target location:** `~/Projects/your-org/Obsidian/99_Logs/Claude/`
(Distinct from the daily Codex job's `99_Logs/Codex/` — create `99_Logs/Claude/` if it does not exist.)

---

## Steps

**1. Inspect the vault tree**

Run `ls ~/Projects/your-org/Obsidian/99_Logs/` to confirm `Codex/` is there and `Claude/` may be absent. Create `99_Logs/Claude/` if needed (`mkdir -p`).

**2. Draft the note**

Filename: `YYYY-MM-DD-<slug>.md` using today's date and a short kebab-case slug (e.g., `2026-05-25-vault-tooling-setup.md`).

Frontmatter:
```yaml
---
date: YYYY-MM-DD
session: <one-line description>
tags: [claude, session-log]
---
```

Body sections:
- `## Goal` — what was attempted this session
- `## Decisions` — architecture, naming, tooling choices made
- `## Files Changed` — absolute paths of files created or modified
- `## Commands Run` — key commands executed
- `## Open Items` — unresolved questions or follow-ups
- `## Notes` — anything else worth preserving

Keep it factual and concise. Do not include in-session reasoning or temporary discussion.

**3. SECRET SCAN — mandatory before writing**

> **SAFETY: Do not skip this step. If the scan flags anything, abort immediately and report.**

Set `NOTE_CONTENT` to the exact, complete bytes that will be written (frontmatter + body). Scan THAT, then write the identical content unchanged — do not alter the content between scan and write.

Before writing the file, scan the draft note content for secret patterns using a QUIET match that never prints the matched value:

```bash
if printf '%s' "$NOTE_CONTENT" | grep -Eiq '(password|api[_-]?key|secret|token|private[_-]?key|-----BEGIN|\.pem|\.p12|id_rsa)'; then
  echo "SECRET SCAN: FLAGGED — aborting (value NOT printed)"
  exit 1
else
  echo "SECRET SCAN: clean"
fi
```

If the scan flags anything: **abort, report the pattern category only (never the value), and do not write the file.**

**3a. SLUG VALIDATION — mandatory before writing**

The filename slug must match `^[a-z0-9-]+$`. Reject and abort if it contains any other character (prevents path escape via `/`, `..`, or special characters).

**4. Write the note**

Write the new dated note to `~/Projects/your-org/Obsidian/99_Logs/Claude/YYYY-MM-DD-<slug>.md`.

- Only ADD a new file. Never rewrite, delete, or modify existing vault documents.
- Never touch files outside `99_Logs/Claude/`.

**5. Commit**

```bash
git -C ~/Projects/your-org/Obsidian add 99_Logs/Claude/YYYY-MM-DD-<slug>.md
```

Before committing, assert the staged set is exactly the new note:

```bash
git -C ~/Projects/your-org/Obsidian diff --cached --name-only
```

Confirm the output lists ONLY `99_Logs/Claude/YYYY-MM-DD-<slug>.md`. If anything else is staged, abort immediately and report — do not commit.

```bash
git -C ~/Projects/your-org/Obsidian commit -m "log(claude): session note YYYY-MM-DD <slug>"
```

> **NEVER `git push`.** The vault is Codex-maintained; push is Codex's responsibility.

**6. Confirm**

Report:
- Full path of the note written
- Output of `git -C ~/Projects/your-org/Obsidian log -1 --oneline`
- Secret scan result (clean / flagged)

---

**Rules (non-negotiable):**
- Secret scan must pass before writing.
- Add only; never mutate existing vault docs.
- Never `git push`.
- If the vault directory does not exist or is not a git repo, abort and report.
