# TOOL_REGISTRY — `<project-slug>`

Every tool, library, daemon, or service this project depends on.

**Secrets column:** record *where* the secret lives (e.g. `op://<vault>/<item>/token`),
never the actual secret value. Reference paths only — never actual secret values.

| Tool | Type | Purpose | Location | Owner | Config | Secrets | Status | Notes |
|---|---|---|---|---|---|---|---|---|
| `<name>` | `cli / lib / daemon / service` | `<purpose>` | `<host / path / URL>` | `<owner>` | `<config file or key>` | `<secret-store path>` or `none` | `active` / `planned` / `retired` | `<notes>` |
