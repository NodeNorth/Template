# Verification Checklist

Before accepting agent-generated work (Claude, Codex, or Gemini):

## General

- [ ] Goal is restated correctly.
- [ ] Assumptions are documented.
- [ ] Files changed match what was intended.
- [ ] `git diff` reviewed.
- [ ] No secrets or credentials exposed.
- [ ] Changelog updated if relevant.

## Documentation

- [ ] Markdown renders correctly.
- [ ] Links are valid.
- [ ] Headings are structured.
- [ ] New docs are linked from an index or README.

## Code

- [ ] Code runs or compiles.
- [ ] Unit tests pass.
- [ ] Lint / type checks pass.
- [ ] Error handling is included.
- [ ] Logging is appropriate.

## Data

- [ ] Raw source preserved.
- [ ] Metadata created.
- [ ] Schema validated.
- [ ] Duplicates checked.
- [ ] Sensitive data classified.

## Reusable Tools

- [ ] Tool has clear purpose.
- [ ] Tool has usage example.
- [ ] Tool has test method.
- [ ] Tool is added to `tools/registry.md` and `metadata/tool_registry.yaml`.
- [ ] Tool does not hardcode secrets or machine-specific paths.

## Codex / Gemini Delegations

- [ ] Transcript saved under `_working/<tool>-runs/`.
- [ ] Diff reviewed.
- [ ] Verification commands from the brief executed and passing.
- [ ] No secrets visible in the transcript.
