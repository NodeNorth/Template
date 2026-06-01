# Security Policy

This repository is a **public template**. The rules below apply to every fork,
instantiation, and derivative workspace.

---

## No-secrets policy

Never commit, log, or reference a literal secret in any file tracked by version control.
This includes (but is not limited to):

- API tokens, OAuth secrets, bearer credentials
- Passwords or passphrases of any kind
- SSH private keys or WireGuard configuration
- TLS/SSL certificates or private key material
- `.env` files or any key=value store that contains real values
- Private IP addresses, internal hostnames, or network topology details

**Correct pattern — reference only, never value:**

```text
# Good: op:// reference (resolved at runtime, never stored)
MY_TOKEN=op://<vault>/<item>/<field>

# Bad: literal value in any file
MY_TOKEN=ghp_abc123...
```

Store secrets in a dedicated secret manager (e.g. 1Password with `op://` placeholders,
HashiCorp Vault, AWS Secrets Manager). Inject them at runtime via `op run --` or an
equivalent wrapper. Never pass them as plain environment variables through CI logs.

---

## Safe vs. forbidden content

| Content type | Examples | Status |
|---|---|---|
| Owner / repo metadata | Org name, repo slug, public URLs | **OK** |
| Generic configuration | Placeholder IPs `0.0.0.0`, example domains `example.com` | **OK** |
| Template scaffolding | `<your-org>`, `<secret-store>`, `<host>` placeholders | **OK** |
| Workflow standards | Agent patterns, session discipline, process docs | **OK** |
| Sanitized examples | Redacted logs, anonymised data | **OK** |
| Client documents | Any file referencing a real client by name or detail | **FORBIDDEN** |
| Infrastructure credentials | Tokens, keys, passwords, certs | **FORBIDDEN** |
| Private hostnames / IPs | RFC-1918 addresses, internal DNS names | **FORBIDDEN** |
| NDA-covered material | Vendor contracts, confidential annexes | **FORBIDDEN** |
| Raw internal exports | Unredacted audit logs, inventory dumps | **FORBIDDEN** |

When in doubt, treat content as forbidden until you have run the sanitization tooling.

---

## Sanitization tooling

Two helper tools keep the repository clean before publishing. **Both are best-effort,
not a guarantee** — they catch *common* secret formats and private IPs, but cannot
catch everything (custom token formats, high-entropy blobs, secrets inside binary
files). **Always run a dedicated scanner (`gitleaks`) and review the output before
publishing.** Treat a clean run as "no obvious secrets found", not "safe".

**`claude/scripts/sanitize-workspace.py` — two-pass redactor**

Copies a source tree to a destination, dropping secret-bearing files (`.env`, `*.pem`,
`*.key`, `id_rsa`, `*wireguard*`, ...) and redacting common secrets in text files
(private IPv4/IPv6; GitHub / GitLab / AWS / Google / OpenAI / Stripe / Slack tokens;
JWTs; PEM private-key blocks; `key = value` secrets) to `<REDACTED>` markers. A default
`--strict` second pass re-scans the output and blocks any file that still matches a
known signature. Writes `SANITIZATION_REPORT.md`, including a "review manually" list of
unscanned binary files.

```bash
python3 claude/scripts/sanitize-workspace.py SRC DEST                      # redact SRC into DEST
python3 claude/scripts/sanitize-workspace.py SRC DEST --extra-redact 'AcmeCorp=><ORG>'
```

**`claude/scripts/verify-public.sh` — pre-publish verifier**

Scans a tree and **fails** on high-confidence leaks (real token/key bodies, secret-
bearing filenames, and any term in a gitignored `.sanitize-denylist.txt`) and **warns**
on private IPs and secret-shaped prose. Also runs `gitleaks` / `shellcheck` if installed.

```bash
bash claude/scripts/verify-public.sh .        # exits non-zero on a FAIL
```

To enforce your own **org / client / personal** forbidden terms, list them (one regex
per line) in a gitignored `.sanitize-denylist.txt` — see `.sanitize-denylist.example.txt`.

**CI scan**

The CI pipeline (`.github/workflows/template-ci.yml`) runs `verify-public.sh` **and
`gitleaks`** on every push and pull request; a failure blocks merge. `gitleaks` is the
authoritative scanner — keep it enabled. If you add new sensitive-pattern categories,
update `claude/scripts/verify-public.sh` and note the change in `CHANGELOG.md`.

---

## Reporting a vulnerability

If you discover a security issue in this template — including a case where a secret or
sensitive string slipped through into a published version — please **do not open a
public issue**.

Instead:

1. Open a **private security advisory** via the repository's Security tab
   (GitHub: *Security → Advisories → New draft advisory*).
2. Alternatively, email the maintainer directly. Contact details are in the repository
   profile or the `README.md`.

Please include: what you found, where (file path + line), and a suggested remediation
if you have one. You will receive an acknowledgement within 72 hours.
