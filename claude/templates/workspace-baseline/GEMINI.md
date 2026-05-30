# GEMINI.md (project)

This project follows the user-level Gemini operating rules in `~/.claude/GEMINI.md`. Add project-specific scope below.

## Allowed Workspace Scope

- _Folders Gemini may inspect_: TBD
- _Folders Gemini may edit_: TBD (default: none — Gemini reviews, the orchestrator decides)

## Disallowed

- Do not expose secrets, tokens, `.env` values.
- Do not modify production systems.
- Do not delete or overwrite files unless explicitly allowed by the orchestrator's brief.
