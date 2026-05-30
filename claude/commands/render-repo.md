---
description: Flatten a GitHub repo to a single LLM-pasteable HTML (rendergit) into the vault, optionally summarizing into wiki/.
---

Flatten and review a GitHub repository: **$ARGUMENTS**

Uses `rendergit` (installed via `uv tool install`, pinned to commit `14d7a58`). The HTML export is a regenerable artifact (gitignored); durable knowledge goes into `wiki/`.

## Steps

**1. Validate input**
- `$ARGUMENTS` must be a GitHub URL `https://github.com/<owner>/<repo>`. Abort if it does not match.
- Derive a lowercase kebab slug `<owner>-<repo>` and today's date.

**2. Flatten**
```bash
export PATH="$HOME/.local/bin:$PATH"
rendergit "<repo-url>" \
  -o "$HOME/Projects/your-org/Obsidian/06_Research/repo-exports/<owner>-<repo>-YYYY-MM-DD.html" \
  --no-open
```
- For very large repos add `--max-bytes <N>` to cap which files get rendered (larger files are listed but skipped).

**3. Review**
- The HTML has a human view plus an **LLM View** — a CXML block in `<textarea id="llm-text">` for pasting into Claude/Codex.
- To review: open the HTML and copy the LLM View, or read the file directly and analyze the CXML section.

**4. (Optional) Summarize into the wiki**
- If the repo is worth remembering, write a summary note under `wiki/` (e.g. `wiki/tools/<repo>.md`).
- Use AI-first conventions: a recency marker (`as of YYYY-MM`), the source URL verbatim, a confidence note, and `[[wikilinks]]` to related notes.
- **SECRET SCAN** the exact note content before writing (same quiet pattern as `/save-to-vault`). Add-only — never mutate existing notes.

**5. Commit (only the wiki summary, if created)**
- HTML exports are gitignored — **do not commit them**.
- Stage only the new wiki note, assert the staged set is exactly that file, then:
```bash
git -C ~/Projects/your-org/Obsidian commit -m "docs(wiki): repo summary <repo>"
```
- **NEVER `git push`.**

## Rules (non-negotiable)
- HTML exports are regenerable and gitignored; the `wiki/` summary is the durable artifact.
- Add-only to the vault; never mutate existing notes; secret scan before any vault write; never push.
- `rendergit` is pinned to commit `14d7a58` (BSD0, author-unmaintained) — re-pin deliberately when updating.
