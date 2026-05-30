# scripts/

Project-specific scripts. The orchestrator creates each on first need — do **not** bulk-create.

## Proposed (create-on-demand)

| Tool | Purpose | Location | Priority |
|---|---|---|---|
| `verify_workspace.py` | Run standard workspace checks | `scripts/testing/` | High |
| `check_secrets.py` | Detect likely secrets before commit | `scripts/validation/` | High |
| `validate_metadata.py` | Validate ingestion metadata | `scripts/validation/` | High |
| `ingest_file.py` | Move file through inbox → working → metadata | `scripts/ingest/` | High |
| `extract_text.py` | Extract text from txt / md / html / pdf / csv / json | `scripts/ingest/` | High |
| `check_duplicates.py` | Detect duplicate / similar files | `scripts/validation/` | Medium |
| `summarize_context.py` | Compress large docs before premium model use | `scripts/utilities/` | Medium |
| `changed_files_summary.py` | Summarize Git changes for agents | `scripts/utilities/` | Medium |
| `update_tool_registry.py` | Keep reusable tools discoverable | `scripts/utilities/` | Medium |
| `create_decision_record.py` | Generate ADR / decision note templates | `scripts/utilities/` | Medium |

## Conventions

- Use `set -euo pipefail` for bash; `argparse` for Python CLIs.
- Provide `-h` / `--help`.
- Be idempotent.
- No hardcoded secrets or machine-specific paths (use `$HOME`, env vars, args).
- After implementing, add an entry to `tools/registry.md` and `metadata/tool_registry.yaml`.
