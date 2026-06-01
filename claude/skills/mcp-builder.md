---
name: mcp-builder
description: Use when building, scaffolding, or debugging a Model Context Protocol (MCP) server or tool — defining tools/resources/prompts, wiring transport (stdio/HTTP/SSE), or integrating a new MCP into the ~/.claude or your-org stack. Not for using or configuring existing MCP servers, only for authoring them.
---

# MCP Builder

## When to Use

Invoke this skill when:

- Authoring a new MCP server (defining its tools, resources, or prompts).
- Scaffolding an MCP project (transport, server lifecycle, schema/validation).
- Debugging an MCP server you are building (handshake, tool registration, transport errors).

Do **NOT** invoke when:

- The user wants to *use* an existing MCP server (e.g. "search the qmd vault", "use the GitHub MCP") — that is normal tool use, not authoring.
- The user wants to *configure/connect* an already-built MCP in `settings.json` / `~/.claude.json` — that is config, route to `cloud-architect` / `secrets-manager` for scoped tokens.
- Reviewing a Node-RED flow, an n8n workflow, or any non-MCP integration.

## Prerequisite

Confirm this is genuinely MCP *authoring*. Check the official spec/SDK for the target language before scaffolding (`modelcontextprotocol.io`, Anthropic's public `skills` repo, and Context7 for up-to-date SDK docs). If Anthropic's official `mcp-builder` skill is installed and current, prefer following it over this summary.

## Procedure

1. **Clarify the contract** — what tools/resources/prompts the server exposes, their input/output schemas, and which transport (stdio for local CLI integration; HTTP/SSE for networked). Apply `superpowers:brainstorming` if the scope is fuzzy.
2. **Scaffold** — use the official SDK for the language. Define each tool with a strict JSON schema, clear descriptions (the model reads these to choose tools), and explicit error returns.
3. **Least privilege & secrets** — use your secrets manager's runtime injection — **Infisical `infisical run --env=<env> -- <cmd>` (recommended default)** or **1Password `op run -- <cmd>`** — never hardcode or commit secret values. Route credential setup to `secrets-manager`; scope file/network access to the minimum needed.
4. **Test locally** — verify the handshake, tool listing, and at least one tool round-trip with the MCP inspector or a direct client before wiring into any agent config.
5. **Wire in** — register in `~/.claude.json` / `.mcp.json` (or `settings.json` via `op run` for token injection). Standing model-callable access is security-sensitive → a `security-reviewer` pass before exposing anything that writes or touches production.
6. **Stop gate** — apply `superpowers:verification-before-completion`: show the server starting, tools listing, and a successful call before claiming it works.

## Output Format

```markdown
## MCP Server: <name>
- Transport: stdio | http | sse
- Tools: <name(schema)> …
- Resources / Prompts: …
- Secrets: <runtime-injected keys or op:// references, never values>
- Verification: <commands run + observed handshake/tool-call output>
- Wiring: <config file + entry>
- Follow-up / security review: <items>
```

## Wiring

- **Chains after:** `superpowers:brainstorming` (when scope is fuzzy)
- **Hands off to:** `secrets-manager` (scoped tokens), `cloud-architect` (transport/deploy), `security-reviewer` (before write/prod exposure)
- **Owned by:** `toolsmith` (build) — Claude-driven authoring

## Verification

- Positive trigger test: "help me build an MCP server that exposes a search tool" → this skill should fire.
- Misfire negative tests: "how do I use the qmd-your-org MCP" and "review my Node-RED flow" → must NOT fire.
- Build proof: server starts, `tools/list` returns the declared tools, one tool call returns the expected result.

<!-- Authored 2026-05-25 following superpowers:writing-skills principles; the Skill
tool was not enabled in that session — re-validate with superpowers:writing-skills
when available. -->
