# Contributing

Thanks for improving this template. It is a **sanitized, brand-agnostic operating system** for
Claude Code — keep it that way.

## Golden rules

1. **No secrets, ever.** No API tokens, passwords, private keys, `.env` values, or
   certificates — not in files, not in examples. Reference credentials only via 1Password
   `op://your-vault/...` placeholders.
2. **No personal or brand data.** No real names, emails, domains, org names, client names, IPs,
   hostnames, or fingerprints. Use the placeholders: `your-org`, `your-domain.example`,
   `your-vault`, `<prod-vm-ip>`, `example-hypervisor`, etc.
3. **Keep it generic.** Features should be useful to anyone, not tied to one project or stack.
4. **Document what you add.** New agent/script/command/skill → update the relevant registry
   and the docs index. New behavior → note it in `CHANGELOG.md`.

## Before opening a PR

Run the sanitization check (must return **zero** hits):

```bash
grep -rInE 'NodeNorth|Marimedx|Verk|eythor|[0-9]{1,3}(\.[0-9]{1,3}){3}|op://(?!your-vault)' . \
  --exclude-dir=.git || echo "clean"
bash -n claude/scripts/*.sh         # scripts must parse
bash claude/scripts/block-dangerous-bash.fixtures.sh   # safety hook fixtures must pass
```

(Approved exceptions: the literal repo name in remote URLs, and placeholder IPs in angle
brackets like `<prod-vm-ip>`.)

## Style

- Markdown: short sections, tables for comparisons, fenced code for commands.
- Shell: `set -euo pipefail`, prefer `$HOME`/env-vars over hardcoded paths, keep changes
  reviewable.
- Agents/commands/skills follow the existing frontmatter conventions.

## Adding an agent

Follow the doctrine in `claude/docs/agent-system-evolution.md` (the 4-of-10 criteria gate),
register it in `claude/agents/registry.yaml`, and add a scorecard skeleton row. Prefer a
script or command over a new agent when the work is deterministic or narrow.
