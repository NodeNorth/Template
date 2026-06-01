# Customize

The template ships brand-agnostic with placeholders and no secrets. This is how you make it
yours. None of this is required to *try* the system — but you'll want it set before doing real
work with GitHub, secrets, or infrastructure.

## Placeholder reference

Replace these with your real values (search-and-replace in `~/.claude`, or set the matching
environment variable where a script reads one):

| Placeholder | Meaning | Example real value |
|---|---|---|
| `your-org` | GitHub org / brand name | `acme` |
| `your-domain.example` | primary domain | `acme.com` |
| `your-vault` | 1Password vault name (only when using the supported `op://your-vault/...` alternative) | `Acme` |
| `<prod-vm-ip>` | production VM address | `203.0.113.10` |
| `<lan-hypervisor-ip>` | hypervisor LAN address | `10.x.x.x` |
| `<lan-dev-vm-ip>` | dev/test VM address | `10.x.x.x` |
| `<lan-net>.*` | LAN subnet | `10.0.0.x` |
| `<admin-ip>` | your admin/allowlist IP | `198.51.100.5` |
| `example-hypervisor` | hypervisor host alias | `pve` |
| `example-dev-vm` | dev VM alias | `dev01` |
| `example-prod-vm` | prod VM alias | `edge-vm` |

Quick scan for anything you've missed:

```bash
grep -rInE 'your-org|your-domain\.example|your-vault|<[a-z-]+-ip>|example-(hyper|dev|prod)' ~/.claude
```

## Environment variables

Several scripts read environment variables so you can avoid editing files. Set them in your
shell profile (`~/.zshrc`, `~/.bashrc`):

| Variable | Used by | Purpose |
|---|---|---|
| `ORG_OWNER` | GitHub board/snapshot scripts | your GitHub org |
| `VAULT_DIR` / `OBSIDIAN_VAULT` | vault/memory scripts | path to your notes vault |
| `CLAUDE_HOME` | `install.sh` | install target (default `~/.claude`) |
| `GEMINI_OP_REF` | `gemini-delegate.sh` | `op://` ref for the Gemini API key |
| `GOOGLE_CLOUD_PROJECT` | `gemini-delegate.sh` | GCP project (OAuth path) |
| `RECIPE_RUNNER_LIVE` | `recipe-runner.sh` | opt-in to live (non-dry-run) recipes |

Check a script's header for the exact variable and default before relying on it.

## Secrets (Infisical default; 1Password supported)

This system never stores secrets in files. Use your secrets manager's runtime injection —
**Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password
`op run -- <cmd>`** — never hardcode or commit secret values.

For Infisical: install the CLI, run `infisical login`, run `infisical init` to write
`.infisical.json`, then store keys with `infisical secrets set KEY=value`. Runtime injection
provides environment variables directly; no `.env` file is needed.

For the supported 1Password alternative: install and sign in to the
[1Password CLI](https://developer.1password.com/docs/cli/), create the required vault/items,
update the `op://your-vault/...` references, and verify with `~/.claude/scripts/op-check.sh`.

> Never paste a real secret into any file, prompt, or commit — not even an example.

## Configuration files

| File | What to do |
|---|---|
| `~/.claude/settings.json` | Set your model; keep the hooks. Copied from `settings.example.json`. |
| `~/.claude/settings.local.json` | Your per-machine permission allowlist. Gitignored. Add only trusted commands. |
| `~/.claude/PERSONALITY.md` | Adjust voice/tone to taste. |
| `~/.claude/metadata/ssh-approved-hosts.md` | Copy from `ssh-approved-hosts.example.md`; list your real hosts. Gitignored. Required before `ssh-operator` will operate a host. |
| `~/.claude/queue/recipes.yaml` | Copy from `recipes.example.yaml` only if you want the autonomous recipe runner. Security boundary — review every entry. |

## MCP servers

`settings.example.json` ships with `"mcpServers": {}`. Add your own MCP servers there (or via
`claude mcp add-json ...`), using runtime-injected keys or supported-alternative `op://` refs. See
`~/.claude/docs/runbooks/mcp-management.md` and `~/.claude/docs/mcp-registry.md`.

## Personality

`~/.claude/PERSONALITY.md` defines the assistant's voice. Edit the top paragraph to state the
single most important trait you want, then adjust formality, verbosity, and language defaults.

## Adapting agents to your stack

Agents are generic by default. To specialize one for your environment (e.g. give
`cloud-architect` your real infrastructure conventions, or `code-editor` your language/test
commands), edit its profile in `~/.claude/agents/`, or add **project-level overrides** in a
project's `AGENTS.md` / `CLAUDE.md` so the global template stays clean and reusable.

## Keeping it sanitized if you fork publicly

If you publish your customized version, re-run the sanitization check before pushing (see
[CONTRIBUTING.md](../CONTRIBUTING.md)). Better: keep real values in gitignored files and
environment variables, and leave the committed template generic.
