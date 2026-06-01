# PROJECT_MEMORY — `<project-slug>`

Long-lived project context loaded at session start. Keep this file current; it is the
single source of truth an agent uses to orient itself without re-reading the entire
repository.

---

## Current Objective

`<What this project is trying to achieve in the current milestone.>`

---

## Current State

`<Where the project is right now: deployed components, branch under work, last
verified-good commit, last successful pipeline.>`

---

## Infrastructure

Fill in the slots that apply; remove slots that do not.

```
Primary host:    <host>          # e.g. a VM, a cloud instance, a local machine
Secondary host:  <host>          # optional
Guests / VMs:    <list>
Storage:         <description>   # e.g. local SSD, object bucket, network share
Network:         <description>   # bridges, subnets, exposed ports
```

Replace `<host>` with a generic label (e.g. `app-server-01`) — do not record private
IP addresses or RFC-1918 ranges in this file.

---

## Source of Truth (`<source-of-truth>`)

```
Project URL:      <url>                   # e.g. https://github.com/<org>/<repo>
Default branch:   main
CI runner:        <runner-label>
Protected branches / tags: <list>
```

---

## Docs Portal (`<docs-portal>`)

```
Local serve:    <command>    # e.g. mkdocs serve -a 0.0.0.0:8000
Portal entry:   <url>/<project-slug>/
```

---

## Key Decisions

Pointers to `DECISIONS.md` rows — do not duplicate the table here.

- `<YYYY-MM-DD>` — `<one-line summary>` (see DECISIONS.md)

---

## Known Issues

Pointers to `OPEN_POINTS.md` rows.

- `OP-001` — `<one-line summary>`

---

## Next Actions

Top 3 next moves with owner.

1. `<action>` — owner: `<name>`
2. `<action>` — owner: `<name>`
3. `<action>` — owner: `<name>`
