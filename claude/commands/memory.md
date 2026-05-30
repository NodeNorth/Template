---
description: Query or review the persistent memory store and the your-org Obsidian vault.
---

Answer the memory/recall request: **$ARGUMENTS**

1. Search the **auto-memory** index at `~/.claude/projects/-Users-you-Projects/memory/MEMORY.md` and its linked topic/feedback files for relevant prior context.
2. Search the **Obsidian vault** via the `qmd-your-org` MCP tools (lexical + vector); retrieve matches with `get` / `multi_get` as needed.
3. Optionally run `~/.claude/scripts/vault-health.sh` for a read-only vault / index / git status check.
4. Summarize what's known, cite the source files/notes, and flag anything stale or conflicting.

Read-only recall. To *save* a session note use `/save-to-vault`; to capture session learnings use `/session-feedback`.
