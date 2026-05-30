---
name: session-feedback
description: Run at the end of every session. Reviews the full conversation and saves structured feedback to memory — corrections, preferences, decisions, context, mistakes, and improvements for future sessions.
---

Review the entire conversation from this session and extract all durable, reusable information.

**Extract:**
- Every correction the user made
- Every preference the user stated
- Any instruction the user repeated
- Decisions made (architecture, tooling, naming conventions)
- Project-specific context that should persist
- Commands used and files changed
- Mistakes or misunderstandings to avoid
- Things that should be added to CLAUDE.md
- Things that should become reusable skills, hooks, or scripts

**Then write and save:**

1. Write a structured `session-feedback-YYYY-MM-DD[-slug].md` to `$HOME/.claude/projects/-Users-you-Projects/memory/` using today's date. Use this frontmatter:
   ```
   ---
   name: session-feedback-YYYY-MM-DD[-slug]
   description: [one-line summary of what happened this session]
   metadata:
     type: feedback
   ---
   ```

2. Use this body structure:
   ```
   # Session Feedback — YYYY-MM-DD

   ## Corrections Made
   ## User Preferences
   ## Repeated Instructions
   ## Decisions Made
   ## Project Context to Remember
   ## Commands Used / Files Changed
   ## Mistakes to Avoid
   ## Things to Add to CLAUDE.md
   ## Things to Make into Skills / Hooks / Templates
   ## Suggested Improvements for Future Sessions
   ## Updated Working Rules
   ## Uncertain / Needs Verification
   ```

3. Update any stale `user`, `project`, or `reference` memory files if new information contradicts or extends them.

4. Add a pointer to the new feedback file in `$HOME/.claude/projects/-Users-you-Projects/memory/MEMORY.md`.

## Session Verdict

Before writing the feedback file, record an overall verdict for the session using `task-verdict.sh`:

```
~/.claude/scripts/task-verdict.sh log --task "<slug>" --verdict E|I|F --cost <N> --note "<one-line summary>"
```

Use the same slug as the feedback filename. Estimate cost from `token-check.sh --scope today` if unknown. Include the logged line in the feedback file under a `## Session Verdict` heading.

**Rules:**
- Do not include temporary discussion or in-session reasoning.
- Only save durable, reusable facts.
- Flag uncertain items with `(unverified)` rather than stating them as facts.
- Do not duplicate information already captured accurately in existing memory files.
