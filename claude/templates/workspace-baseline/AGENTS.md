# Project Agent Instructions

This project inherits the user-level workflow at `~/.claude/AGENTS.md`. See that file for the full Claude · Codex · Gemini operating model, clarification rules, verification rules, and reusable-tool rules.

## Project-Specific Notes

Add anything specific to this project below (it overrides the user-level defaults only where it conflicts):

- _e.g._ "All code is Python 3.11. Run `pytest -q` for verification."
- _e.g._ "Production deploys are gated on a `git tag` push."
- _e.g._ "This project uses Infisical runtime injection for all secrets."

## Project Layout

This workspace was scaffolded from `~/.claude/templates/workspace-baseline/`. Key directories:

| Path | Purpose |
|---|---|
| `_inbox/` | Newly-received files, data, notes, screenshots — **untrusted** until classified |
| `_working/` | Working drafts: extracted text, summaries, classifications, review, experiments, Codex/Gemini run transcripts |
| `docs/` | Approved documentation — decisions, runbooks, references, project notes |
| `data/` | `raw/` (preserved sources), `processed/` (approved structured data), `metadata/` |
| `scripts/` | Project-specific scripts — ingest, validation, testing, utilities |
| `tools/` | `reusable/` (stable tools), `prototypes/` (experimental), `registry.md` (catalogue) |
| `tests/` | Unit / integration / regression / fixtures |
| `metadata/` | Ingestion log, review queue, document index, tool registry, verification log |

## Orchestrator-First

For any multi-step or non-trivial task, call the `orchestrator` agent (`~/.claude/agents/orchestrator.md`) before editing files.

## Agent Evolution

This project inherits the user-level **Agent Evolution Rule** (see `~/.claude/AGENTS.md` → "Agent Evolution Rule"). Canonical doctrine — decision rule, 4-of-10 gate, lifecycle, templates: [`~/.claude/docs/agent-system-evolution.md`](../../docs/agent-system-evolution.md).

Project-specific agents go in `<project>/agents/`. Project-specific registry override skeleton: `<project>/agents/registry.yaml`. Project-specific scorecards: `<project>/metadata/agent_scorecards.md`.
