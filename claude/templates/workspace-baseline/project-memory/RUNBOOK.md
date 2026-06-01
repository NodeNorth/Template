# RUNBOOK — `<project-slug>`

Operational procedures for this project. Keep commands concrete and tested.
A backup is not valid until a restore has been tested end-to-end.

---

## Infrastructure reference

```
Primary host:    <host>
Secrets:         <secret-store>   # e.g. Infisical key or op://<vault>/<item>
Source of truth: <source-of-truth>
Docs portal:     <docs-portal>
```

---

## Start

```bash
# How to start the service or application.
# Replace <host> and adjust for your stack.
```

---

## Stop

```bash
# How to stop cleanly (prefer graceful shutdown over kill).
```

---

## Restart

```bash
# How to restart (prefer reload over full restart where supported).
```

---

## Logs

```bash
# Where the logs live and how to tail them.
```

---

## Backup

```bash
# What to back up, where it goes, and what the retention policy is.
# Destination: <storage-location>
# Retention: <policy>
```

---

## Restore

```bash
# How to restore from the last good backup.
# Verify the restore completes without error before declaring it valid.
```

---

## Troubleshooting

| Symptom | Likely cause | First check (read-only) | Fix |
|---|---|---|---|
| `<observable symptom>` | `<hypothesis>` | `<safe diagnostic command>` | `<remediation action>` |
