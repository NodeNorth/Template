---
name: <skill-name>
description: Use when <tight, observable trigger condition that SHOULD auto-fire>. Not for <the near-miss this must stay silent on>.
---

<!--
SKILL-AUTHORING TEMPLATE.
Copy this file to ~/.claude/skills/<skill-name>.md (flat file — matches the
goal-loop / orchestrator / session-feedback convention; plugin skills use a
<name>/SKILL.md folder instead).

Before authoring, confirm via ~/.claude/docs/agent-system-evolution.md
("Artifact-Type Rule"): a SKILL is justified only if (1) it is WRONG to skip
when its condition is met (must auto-interrupt) AND (2) its trigger is tight
enough not to misfire. If you would CHOOSE when to apply it → make it a command
instead. Author with the superpowers:writing-skills skill.
Delete this comment block in the real skill.
-->

# <Skill Name>

## When to Use

Invoke this skill when:

- <condition 1 — concrete and observable>
- <condition 2>

Do **NOT** invoke when:

- <the near-miss case this must stay silent on — the #1 misfire to prevent>
- <a second near-miss if relevant>

## Prerequisite

<State any condition that must hold before running — e.g. "Write the stop
condition first." Delete this section if there is none.>

## Procedure

1. <Step — reference existing skills/commands instead of restating them, e.g.
   "Apply superpowers:brainstorming first; do not reimplement intent-exploration.">
2. <Step>
3. <Stop gate — apply superpowers:verification-before-completion before claiming done.>

## Output Format

```markdown
<the structured output this skill always produces>
```

## Wiring

- **Chains after:** <upstream skill / command, or "—">
- **Hands off to:** <downstream skill / command / agent, or "—">
- **Owned by:** <operating agent, or "Claude-driven, no agent">

## Verification

- Positive trigger test: <a prompt that SHOULD fire this skill>
- Misfire negative test: <a near-miss prompt that must NOT fire it>
- <Any output check specific to this skill>
