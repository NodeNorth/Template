# WORKSPACE-STRUCTURE

The standard per-project workspace layout produced by `scripts/bootstrap-workspace.sh` from `templates/workspace-baseline/`.

Cross-references: [WORKFLOWS.md](WORKFLOWS.md) | [AGENTS.md](AGENTS.md) | [SCRIPTS.md](SCRIPTS.md) | GETTING-STARTED.md | CUSTOMIZE.md

---

## Bootstrapping a New Project

```bash
# Scaffold the baseline into a new project directory
bash ~/.claude/scripts/bootstrap-workspace.sh ~/Projects/your-org/my-project

# The script is idempotent — existing files are kept.
# Pass --force to overwrite existing files or scaffold into a dir with >50 existing files.
bash ~/.claude/scripts/bootstrap-workspace.sh ~/Projects/your-org/my-project --force
```

**Safety guards:**
- Refuses to run on `/`, `/home`, `/Users`, or `$HOME`.
- Refuses to scaffold into a directory with more than 50 existing files unless `--force` is passed.

After bootstrapping, edit `CLAUDE.md` to set the project-specific language, test command, lint command, build command, deploy gate, production touchpoints, and reversibility guarantees.

---

## Directory Layout

```
my-project/
├── CLAUDE.md                      # Project-specific overrides (language, test cmd, deploy gate)
├── AGENTS.md                      # Orchestrator-first rule + Claude/Codex/Gemini operating model
├── GEMINI.md                      # Gemini-specific instructions for this project
├── CHANGELOG.md                   # Meaningful changes; updated by documentation-writer
├── README.md                      # Project overview
│
├── _inbox/                        # UNTRUSTED — external drops, raw uploads, screenshots
│   ├── files/                     # Documents, PDFs, exports
│   ├── data/                      # Raw data files awaiting ingestion
│   ├── notes/                     # Unreviewed notes or paste-ins
│   └── screenshots/               # UI captures, reference images
│
├── _working/                      # AI working space — drafts, transcripts, intermediate artifacts
│   ├── extracted/                 # Content extracted from inbox items
│   ├── classifications/           # Classification results from data-reviewer
│   ├── summaries/                 # Summaries produced by executor or Gemini
│   ├── review/                    # Items awaiting orchestrator review
│   ├── codex-runs/                # Codex delegation transcripts (<timestamp>-<slug>.log)
│   ├── gemini-runs/               # Gemini delegation transcripts
│   └── experiments/               # Throwaway experiments, spikes
│
├── data/
│   ├── raw/                       # Gitignored — original source data, never modified
│   ├── processed/                 # Cleaned, transformed data ready for use
│   └── metadata/                  # Schemas, column dictionaries, data contracts
│
├── docs/
│   ├── decisions/                 # Architecture Decision Records (ADRs)
│   ├── runbooks/
│   │   ├── periodic-checks.md     # Daily/weekly/monthly check checklists
│   │   └── verification-checklist.md  # Pre-acceptance checklist for AI-generated work
│   ├── project-notes/             # Working notes, meeting notes, context
│   └── references/                # External references, specs, standards
│
├── metadata/
│   ├── review_queue.yaml          # Items pending orchestrator review or human approval
│   ├── tool_registry.yaml         # Project-level tool index (YAML)
│   └── verification_log.md        # Periodic check output (appended by workspace-check.sh)
│
├── agents/
│   ├── README.md                  # Explains inheritance model and override rules
│   └── registry.yaml              # Project-level agent registry (inherits user-level)
│
├── scripts/
│   ├── ingest/                    # Project-specific ingestion scripts
│   ├── validation/                # Schema validators, integrity checkers
│   ├── testing/                   # Test runners, fixtures
│   └── utilities/                 # Project-specific utility scripts
│
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── regression/
│   └── fixtures/
│
└── tools/
    ├── registry.md                # Human-readable tool index (Markdown)
    ├── reusable/                  # Promoted reusable scripts and helpers
    └── prototypes/                # Experimental tools not yet promoted
```

---

## Trust and Ingestion Model

The workspace enforces a staged trust model. Raw external content is never treated as approved truth.

```
_inbox/  →  _working/extracted/  →  _working/classifications/  →  reviewed/approved
(UNTRUSTED)     (extracted)             (classified by               (committed,
                                         data-reviewer)               trusted)
```

### Stages

| Stage | Location | Trust level | Who acts |
|-------|----------|-------------|---------|
| Drop | `_inbox/` | Untrusted | External source or user |
| Extract | `_working/extracted/` | Untrusted | `executor` or `data-reviewer` |
| Classify | `_working/classifications/` | Under review | `data-reviewer` |
| Review | `_working/review/` | Pending approval | Orchestrator |
| Approved | `docs/`, `data/processed/`, committed files | Trusted | Committed to git |

### Rules

- `_inbox/` and `_working/` are **gitignored** — their contents never land in version control.
- `data/raw/` is also gitignored — original source data is preserved untouched.
- Only content that has been classified, reviewed, verified, and explicitly committed is trusted.
- The `metadata/review_queue.yaml` tracks items awaiting approval. The orchestrator adds entries when classification is uncertain or human approval is needed.

---

## What Goes in Git vs. Gitignored

| Path | Git status | Reason |
|------|-----------|--------|
| `_inbox/**` | Gitignored | Untrusted external content |
| `_working/**` | Gitignored | AI transcripts, working drafts |
| `data/raw/**` | Gitignored | Original source data, never modified |
| `docs/`, `scripts/`, `tests/`, `tools/` | Tracked | Reviewed and approved outputs |
| `metadata/review_queue.yaml` | Tracked | Orchestrator coordination state |
| `CHANGELOG.md`, `README.md`, `AGENTS.md` | Tracked | Project-level docs |
| `.env`, `*.pem`, `*.key`, `.env.*` | Gitignored | Secrets — never committed |
| `.env.example` | Tracked | May only contain secret keys or supported-alternative `op://` references, never real values |

---

## Key Files

### `CLAUDE.md` (project)

Fill in after bootstrapping:

```markdown
## Project-Specific Defaults
- Language / runtime: Python 3.12
- Test command: pytest tests/
- Lint command: ruff check .
- Build command: docker build .
- Deploy gate: explicit approval required

## Project-Specific Safety
- Secrets store: Infisical (`infisical run --env=<env> -- <cmd>`) recommended default; 1Password (`op run -- <cmd>`) supported alternative
- Production touchpoints: <list>
- Reversibility guarantees: <list>
```

### `metadata/review_queue.yaml`

The orchestrator adds items here when classification is uncertain or approval is needed:

```yaml
review_queue:
  - id: abc-123
    source_path: _inbox/data/export-2026-05.csv
    reason: Contains PII — needs classification before processing
    recommended_action: review
    added_at: 2026-05-29T10:00:00Z
```

### `metadata/tool_registry.yaml`

Register project-specific tools here so `tool-map-check.sh` and the orchestrator can find them:

```yaml
tools:
  - name: validate_schema.py
    location: scripts/validation/
    purpose: Validate incoming data against the project schema
    inputs: [data file path]
    outputs: [validation report]
    verification: run on known-good and known-bad fixtures
    status: active
```

### `tools/registry.md`

Human-readable counterpart to `tool_registry.yaml`. Keep both in sync. The orchestrator checks both during periodic workspace reviews.

---

## Periodic Checks

The orchestrator runs workspace health checks on a cadence using `~/.claude/scripts/workspace-check.sh`. Results append to `metadata/verification_log.md`.

```bash
# Daily (session-start) check
bash ~/.claude/scripts/workspace-check.sh --scope daily --cwd ~/Projects/your-org/my-project

# Weekly (judgment-based, interactive)
bash ~/.claude/scripts/workspace-check.sh --scope weekly --cwd ~/Projects/your-org/my-project
```

The check checklists are in `docs/runbooks/periodic-checks.md` and cover: git status, documentation freshness, open review-queue items, test/build health, reusable-tool gaps, and agent performance.
