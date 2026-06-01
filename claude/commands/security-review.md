---
description: Dispatch a security review of changes, config, or infra via the security-reviewer agent.
---

Run a security review on: **$ARGUMENTS** (changed files, config, auth flow, or infra change — default to the current `git diff` if none given).

1. Scope the target and gather the relevant diff/files/config.
2. Dispatch the **`security-reviewer`** agent: secrets exposure, permissions, auth, infra risk, data exposure, production safety.
3. Relay findings ranked by severity (Critical → Low) with concrete remediations.
4. For secret/credential lifecycle work (creation, rotation, runtime-injected keys, or `op://` references), route to `secrets-manager`.

Review only — make no changes. Never print secret values.
