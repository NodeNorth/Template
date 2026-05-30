# agents/

Agent definitions for this project.

By default this project **inherits** all agents from `~/.claude/agents/` (orchestrator, code-editor, code-reviewer, security-reviewer, documentation-writer, data-reviewer, qa-test-runner, toolsmith, cloud-architect, website-designer, project-manager).

Only add a project-local `agents/<name>.md` here if you need to **override** the user-level definition for this project. Frontmatter rules:

```yaml
---
name: <agent-name>           # must match user-level name to override
description: <one-liner>
model: haiku | sonnet | opus
color: <color>
tools: <comma-separated tool list>
---
```

Keep overrides minimal — global agent improvements should be made at `~/.claude/agents/` instead.
