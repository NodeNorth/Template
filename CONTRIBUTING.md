# Contributing

Thanks for improving this template. It is a **sanitized, brand-agnostic operating system** for
Claude Code — keep it that way.

## Golden rules

1. **No secrets, ever.** No API tokens, passwords, private keys, `.env` values, or
   certificates — not in files, not in examples. Use your secrets manager's runtime injection —
   **Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password
   `op run -- <cmd>`** — never hardcode or commit secret values.
2. **No personal or brand data.** No real names, emails, domains, org names, client names, IPs,
   hostnames, or fingerprints. Use the placeholders: `your-org`, `your-domain.example`,
   `your-vault`, `<prod-vm-ip>`, `example-hypervisor`, etc.
3. **Keep it generic.** Features should be useful to anyone, not tied to one project or stack.
4. **Document what you add.** New agent/script/command/skill → update the relevant registry
   and the docs index. New behavior → note it in `CHANGELOG.md`.

## Before opening a PR

Run the pre-publish verification (must return **PASS**):

```bash
bash claude/scripts/verify-public.sh .                 # secrets / tokens / keys / IP scan
bash -n claude/scripts/*.sh                            # scripts must parse
bash claude/scripts/block-dangerous-bash.fixtures.sh   # safety hook fixtures must pass
```

`verify-public.sh` fails on real secret/token/private-key leaks and warns on private IPs.
To also block your own **org / client / personal** names, list them (one regex per line) in
a **gitignored** `.sanitize-denylist.txt` at the repo root — keeping the forbidden-term list
itself out of the public repo. See `.sanitize-denylist.example.txt`. To redact a whole tree
before sharing, use `claude/scripts/sanitize-workspace.py SRC DEST`.

(Approved exceptions: the repo owner's name in `LICENSE` / remote URLs, and placeholder IPs
in angle brackets like `<host-ip>`.)

## Style

- Markdown: short sections, tables for comparisons, fenced code for commands.
- Shell: `set -euo pipefail`, prefer `$HOME`/env-vars over hardcoded paths, keep changes
  reviewable.
- Agents/commands/skills follow the existing frontmatter conventions.

## Adding an agent

Follow the doctrine in `claude/docs/agent-system-evolution.md` (the 4-of-10 criteria gate),
register it in `claude/agents/registry.yaml`, and add a scorecard skeleton row. Prefer a
script or command over a new agent when the work is deterministic or narrow.
