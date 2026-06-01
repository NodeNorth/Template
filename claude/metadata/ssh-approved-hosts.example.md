# SSH Approved Hosts (EXAMPLE)

> Copy to `ssh-approved-hosts.md` and fill in your real hosts. This file is the **allowlist**
> the `ssh-operator` agent checks before any remote command. A host that is not listed here
> (verified) must not be operated on. Keep this file out of any public repo if it contains real
> infrastructure — it is gitignored in the template's `.gitignore`.
>
> Never store passwords or keys here. Record only a secrets-manager key or reference; use
> Infisical runtime injection by default or a 1Password `op://` reference as the supported
> alternative.

## Schema

| Field | Meaning |
|---|---|
| Alias | `~/.ssh/config` Host alias |
| Address | hostname / IP (or `<placeholder>`) |
| Risk tier | Low / Medium / High / Critical (blast radius) |
| Auth | how you authenticate (e.g. `op://your-vault/SSH/<host>`) |
| Last verified | YYYY-MM-DD you confirmed fingerprint + reachability |
| Notes | hard rules, allowlist constraints, custody |

## Approved hosts

| Alias | Address | Risk tier | Auth | Last verified | Notes |
|---|---|---|---|---|---|
| example-prod-vm | `<prod-vm-ip>` | Critical | `op://your-vault/SSH/example-prod-vm` | YYYY-MM-DD | Production, client-facing. Firewall allowlist; software installs are stop-and-ask. |
| example-hypervisor | `<lan-hypervisor-ip>` | High | `op://your-vault/SSH/example-hypervisor` | YYYY-MM-DD | Hypervisor — blast radius covers all VMs/CTs. LAN-only. |
| example-dev-vm | `<lan-dev-vm-ip>` | Medium | `op://your-vault/SSH/example-dev-vm` | YYYY-MM-DD | Dev/test. Reversible changes only without approval. |

## Hard rules (example — adapt to your environment)

- Never widen a firewall rule narrower than `<admin-ip>/32` on the SSH port without approval.
- Removing the SSH server (`apt remove openssh-server`) is a lockout-risk, console-only action.
- All software installs on Critical/High hosts are stop-and-ask.
- Verify the host fingerprint from a trusted channel before first connection.
