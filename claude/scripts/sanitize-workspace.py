#!/usr/bin/env python3
"""sanitize-workspace.py — copy a workspace tree to a destination, dropping
secret-bearing files and redacting sensitive content, so a private workspace can
be more safely published or shared.

BEST-EFFORT, NOT A GUARANTEE. This is a first-pass scrubber for *common* secret
formats and private IPs. It cannot catch every secret — custom/unknown token
formats, high-entropy blobs with no keyword, secrets inside binary files, and
clever encodings can all slip through. **Always run a dedicated scanner
(gitleaks) and review the output before publishing.** Treat a clean run here as
"no obvious secrets found", not "safe".

Two passes:
  1. Redact known secret / PII patterns (private IPv4/IPv6, common provider
     tokens, PEM private-key blocks, key=value secrets, WireGuard keys).
  2. With --strict (default), RE-SCAN the redacted output; if a file still
     matches a known signature, it is BLOCKED (not written). This catches
     redaction *regressions* — it cannot catch secret types pass 1 doesn't know.

Files whose NAME looks secret (.env, *.pem, *.key, id_rsa, *wireguard*, ...) are
dropped entirely. Symlinks are skipped (never followed out of the tree). Binary /
non-text files are copied as-is but reported as "unscanned — review manually".
A SANITIZATION_REPORT.md is written to the dest.

Usage:
  sanitize-workspace.py SRC DEST [--no-strict] [--extra-redact 'RE=>REPL' ...]
                                 [--quiet]
Exit codes: 0 ok · 2 usage/error
"""
from __future__ import annotations
import argparse
import re
import shutil
import sys
from pathlib import Path

# Files dropped entirely if their NAME matches (case-insensitive).
BLOCKED_NAME_PATTERNS = [
    r".*\.env(\..*)?$", r".*secret.*", r".*token.*", r".*password.*",
    r".*credential.*", r".*private.*key.*", r".*id_rsa.*", r".*id_ed25519.*",
    r".*\.pem$", r".*\.key$", r".*\.p12$", r".*\.pfx$",
    r".*wg.*\.conf$", r".*wireguard.*",
]
# ...but never drop an explicitly-published example/sample of the above.
NAME_ALLOW = [r".*\.example(\..*)?$", r".*\.sample$", r".*\.template$"]

BLOCKED_DIRS = {".git", "__pycache__", "node_modules", ".venv", "venv", ".mypy_cache"}

# Content redactions (applied in order to every text file).
REDACTIONS: list[tuple[re.Pattern, str]] = [
    # --- private IPs (IPv4 RFC-1918 + IPv6 ULA fc00::/7) ---
    (re.compile(r"\b10(?:\.\d{1,3}){3}\b"), "10.x.x.x"),
    (re.compile(r"\b172\.(?:1[6-9]|2\d|3[0-1])(?:\.\d{1,3}){2}\b"), "172.16.x.x"),
    (re.compile(r"\b192\.168(?:\.\d{1,3}){2}\b"), "192.168.x.x"),
    (re.compile(r"(?i)\b(?:fc|fd)[0-9a-f]{2}(?::[0-9a-f]{0,4}){2,7}"), "fd00::<REDACTED>"),
    # --- key = value secrets: quoted value (may contain spaces), then unquoted ---
    (re.compile(r"(?i)(token|api[_-]?key|secret|password|passwd|private[_-]?key)\s*[:=]\s*(['\"])[^'\"]{4,}\2"), r"\1=<REDACTED>"),
    (re.compile(r"(?i)(token|api[_-]?key|secret|password|passwd|private[_-]?key)\s*[:=]\s*[^\s'\"]{6,}"), r"\1=<REDACTED>"),
    # --- provider token formats ---
    (re.compile(r"\bglpat-[A-Za-z0-9_\-]{20,}\b"), "glpat-<REDACTED>"),
    (re.compile(r"\bgldt-[A-Za-z0-9_\-]{20,}\b"), "gldt-<REDACTED>"),
    (re.compile(r"\bgithub_pat_[A-Za-z0-9_]{20,}\b"), "github_pat_<REDACTED>"),
    (re.compile(r"\bgh[pousr]_[A-Za-z0-9_]{30,}\b"), "ghx_<REDACTED>"),
    (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "AKIA<REDACTED>"),
    (re.compile(r"\bAIza[0-9A-Za-z_\-]{35}\b"), "AIza<REDACTED>"),
    (re.compile(r"\bsk-(?:proj-)?[A-Za-z0-9_\-]{20,}\b"), "sk-<REDACTED>"),
    (re.compile(r"\bsk_(?:live|test)_[A-Za-z0-9]{16,}\b"), "sk_<REDACTED>"),
    (re.compile(r"\bnpm_[A-Za-z0-9]{36}\b"), "npm_<REDACTED>"),
    (re.compile(r"\bSG\.[A-Za-z0-9_\-]{16,}\.[A-Za-z0-9_\-]{16,}\b"), "SG.<REDACTED>"),
    (re.compile(r"\bxox[baprs]-[A-Za-z0-9-]{10,}\b"), "xox-<REDACTED>"),
    (re.compile(r"\beyJ[A-Za-z0-9_\-]{8,}\.eyJ[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}\b"), "<REDACTED_JWT>"),
    # --- private key blocks + WireGuard ---
    (re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----", re.DOTALL), "<REDACTED_PRIVATE_KEY_BLOCK>"),
    (re.compile(r"(?i)(PrivateKey|PresharedKey)\s*=\s*[A-Za-z0-9+/=]{20,}"), r"\1 = <REDACTED>"),
]

# Strict re-scan: residual high-confidence signatures (catches redaction
# REGRESSIONS, not unknown secret types). Negative lookbehind keeps prose like
# "do not commit a token" from matching the keyword rule.
STRICT_RESIDUAL = re.compile(
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----"
    r"|(?:\bpassword|\bpasswd|\bapi[_-]?key|(?<![\-_a-zA-Z])token|(?<![\-_a-zA-Z])secret)\s*[:=]\s*['\"]?[A-Za-z0-9/+=._\-]{8,}"
    r"|\bglpat-[A-Za-z0-9_\-]{16,}|\bgldt-[A-Za-z0-9_\-]{16,}|\bgithub_pat_[A-Za-z0-9_]{20,}"
    r"|\bgh[pousr]_[A-Za-z0-9_]{20,}|\bAKIA[0-9A-Z]{16}|\bAIza[0-9A-Za-z_\-]{35}"
    r"|\bsk-(?:proj-)?[A-Za-z0-9_\-]{20,}|\bsk_(?:live|test)_[A-Za-z0-9]{16,}|\bnpm_[A-Za-z0-9]{36}"
    r"|\beyJ[A-Za-z0-9_\-]{8,}\.eyJ[A-Za-z0-9_\-]{8,}\.",
    re.IGNORECASE,
)

TEXT_SUFFIXES = {
    ".md", ".txt", ".py", ".sh", ".bash", ".zsh", ".yml", ".yaml", ".json",
    ".toml", ".cfg", ".ini", ".conf", ".example", ".sample", ".template",
    ".js", ".ts", ".html", ".css", ".xml", ".env", ".gitignore", "",
}


def _matches_any(name: str, patterns) -> bool:
    return any(re.match(p, name, re.IGNORECASE) for p in patterns)


def is_text(path: Path) -> bool:
    if path.suffix.lower() in TEXT_SUFFIXES:
        return True
    try:
        path.read_text(encoding="utf-8")
        return True
    except (UnicodeDecodeError, OSError):
        return False


def redact(text: str, extra: list[tuple[re.Pattern, str]]) -> str:
    for pat, repl in REDACTIONS:
        text = pat.sub(repl, text)
    for pat, repl in extra:
        text = pat.sub(repl, text)
    return text


def main() -> int:
    ap = argparse.ArgumentParser(description="Best-effort workspace sanitizer for publication.")
    ap.add_argument("src")
    ap.add_argument("dest")
    ap.add_argument("--no-strict", action="store_true", help="disable the residual re-scan (NOT recommended)")
    ap.add_argument("--extra-redact", action="append", default=[], metavar="RE=>REPL",
                    help="extra 'regex=>replacement' rule (repeatable) for org/infra strings")
    ap.add_argument("--quiet", action="store_true")
    args = ap.parse_args()

    src, dest = Path(args.src).expanduser().resolve(), Path(args.dest).expanduser().resolve()
    if not src.is_dir():
        print(f"sanitize-workspace: src not a directory: {src}", file=sys.stderr)
        return 2
    if dest == src or src in dest.parents:
        print("sanitize-workspace: dest must be outside src", file=sys.stderr)
        return 2

    extra: list[tuple[re.Pattern, str]] = []
    for rule in args.extra_redact:
        if "=>" not in rule:
            print(f"sanitize-workspace: bad --extra-redact (need RE=>REPL): {rule}", file=sys.stderr)
            return 2
        rx, repl = rule.split("=>", 1)
        try:
            extra.append((re.compile(rx), repl))
        except re.error as e:
            print(f"sanitize-workspace: invalid --extra-redact regex {rx!r}: {e}", file=sys.stderr)
            return 2

    dest.mkdir(parents=True, exist_ok=True)  # ensure dest exists even for an empty tree
    copied, redacted, blocked_name, blocked_strict, binary, symlinks = [], [], [], [], [], []

    for p in sorted(src.rglob("*")):
        if any(part in BLOCKED_DIRS for part in p.relative_to(src).parts):
            continue
        if p.is_symlink():            # never follow a symlink out of the tree
            symlinks.append(str(p.relative_to(src)))
            continue
        if not p.is_file():
            continue
        rel = p.relative_to(src)
        name = p.name
        if _matches_any(name, BLOCKED_NAME_PATTERNS) and not _matches_any(name, NAME_ALLOW):
            blocked_name.append(str(rel))
            continue
        out = dest / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        if is_text(p):
            original = p.read_text(encoding="utf-8", errors="replace")
            cleaned = redact(original, extra)
            if not args.no_strict and STRICT_RESIDUAL.search(cleaned):
                blocked_strict.append(str(rel))
                continue
            out.write_text(cleaned, encoding="utf-8")
            (redacted if cleaned != original else copied).append(str(rel))
        else:
            shutil.copy2(p, out)
            binary.append(str(rel))

    report = dest / "SANITIZATION_REPORT.md"
    lines = [
        "# Sanitization Report", "",
        "> Best-effort scrubber. **Not a guarantee.** Run gitleaks and review the",
        "> 'binary / unscanned' list below before publishing.", "",
        f"- Source: `{src}`", f"- Destination: `{dest}`",
        f"- Strict re-scan: {'OFF' if args.no_strict else 'ON'}", "",
        "| Category | Count |", "|---|---:|",
        f"| Copied unchanged | {len(copied)} |",
        f"| Redacted | {len(redacted)} |",
        f"| Blocked by filename | {len(blocked_name)} |",
        f"| Blocked by strict re-scan | {len(blocked_strict)} |",
        f"| Symlinks skipped | {len(symlinks)} |",
        f"| Binary/unscanned (review manually) | {len(binary)} |", "",
    ]
    for title, items in [("Blocked by filename", blocked_name),
                         ("Blocked by strict re-scan", blocked_strict),
                         ("Symlinks skipped", symlinks),
                         ("Redacted", redacted),
                         ("Binary / unscanned — REVIEW MANUALLY", binary)]:
        if items:
            lines.append(f"## {title}")
            lines += [f"- `{i}`" for i in items] + [""]
    report.write_text("\n".join(lines), encoding="utf-8")

    if not args.quiet:
        print(f"sanitized {src} -> {dest}")
        print(f"  copied={len(copied)} redacted={len(redacted)} blocked_name={len(blocked_name)} "
              f"blocked_strict={len(blocked_strict)} symlinks={len(symlinks)} binary={len(binary)}")
        print(f"  report: {report}")
        print("  NOTE: best-effort only — run `gitleaks detect` and review the binary/unscanned "
              "list before publishing.")
        if blocked_strict:
            print("  WARNING: files blocked by strict re-scan still contained secret-like "
                  "content AFTER redaction — review them in the source.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
