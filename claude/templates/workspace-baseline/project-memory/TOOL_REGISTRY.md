# TOOL_REGISTRY — `<project-slug>`

Every tool, library, daemon, or service this project depends on.

**Secrets column:** record *where* the secret lives (e.g. an Infisical key or supported-alternative
`op://<vault>/<item>/token` reference), never the actual secret value.

| Tool | Type | Purpose | Location | Owner | Config | Secrets | Status | Notes |
|---|---|---|---|---|---|---|---|---|
| `<name>` | `cli / lib / daemon / service` | `<purpose>` | `<host / path / URL>` | `<owner>` | `<config file or key>` | `<secret-store path>` or `none` | `active` / `planned` / `retired` | `<notes>` |
