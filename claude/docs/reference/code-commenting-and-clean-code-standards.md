# Code Commenting & Clean Code Standards

> Canonical workspace standard for code comments, docstrings, and Clean Code practices.
> Referenced by the lean rule in `~/.claude/CLAUDE.md` ("Code Quality & Documentation
> Standard") and enforced by the `code-commenter` agent (`~/.claude/agents/code-commenter.md`).
> Kept as a single source of truth so the rules are not duplicated across files (anti-bloat).

**Audience:** Claude and every subagent that writes, edits, or reviews code in this workspace.
**Scope:** all languages. Where a language is not named below, apply the closest recognised
documentation standard for that ecosystem and match the surrounding project's conventions.

---

## 1. Guiding philosophy

Code is **read far more often than it is written** — optimise for the next human (or agent) who
must understand, maintain, review, test, hand over, and safely modify it. Two ideas drive everything
below:

1. **Self-documenting code first.** Clear names, small focused functions, obvious control flow, and
   early returns remove the *need* for most comments. Comments **complement** readable code; they do
   not excuse unreadable code. If you feel the urge to explain *what* a block does, first try to
   rewrite it so the explanation is unnecessary.
2. **Comments explain the *why*, not the *what*.** Document intent, trade-offs, non-obvious
   decisions, edge cases, units, invariants, and consequences — not the mechanics a competent reader
   can already see.

```python
# Bad — restates the code, adds nothing.
count += 1  # increment count

# Good — explains intent and the constraint behind it.
# Retry count is capped so a sensor outage cannot block the polling loop indefinitely.
count += 1
```

A flexible standard: **match comment density to complexity.** A three-line helper needs at most a
line; a state machine, a concurrency primitive, or a safety guard needs real explanation. When in
doubt, comment more — but never to paper over code that should be clearer.

---

## 2. Clean Code practices (Robert C. Martin)

Grounded in *Clean Code: A Handbook of Agile Software Craftsmanship*. These are principles, not
rigid laws — apply judgement and the surrounding codebase's conventions.

### 2.1 Meaningful names

- **Intention-revealing:** the name says why it exists, what it does, how it is used
  (`elapsed_days`, not `d`).
- **Pronounceable and searchable:** avoid cryptic abbreviations and single letters (except tight
  loop indices).
- **Avoid disinformation:** do not call something a `list` if it is a map; do not encode types into
  names (Hungarian notation).
- **One word per concept:** do not mix `fetch` / `get` / `retrieve` for the same idea.

### 2.2 Functions

- **Small, and do one thing.** A function should do one thing, do it well, and do only it.
- **One level of abstraction per function** — do not mix high-level policy and low-level byte-twiddling in the same body.
- **Few arguments.** Zero–two is ideal; three needs a reason; more usually wants a struct/object.
  Avoid boolean flag arguments that make the function do two things.
- **No hidden side effects.** A function named `check_password` must not also initialise a session.
- **Command/Query Separation.** A function either *does* something or *answers* something — not both.

### 2.3 Comments (good vs. bad)

**Good comments** earn their place:

- Legal/licence headers where required.
- Intent and rationale ("why this approach").
- Clarification of something you cannot make clearer in code (e.g. an external API quirk).
- **Warning of consequences** (slow, destructive, order-dependent).
- `TODO` / `FIXME` with context.
- Amplification of importance ("this trim is not redundant — the upstream feed pads with spaces").
- Public-API docstrings (see §4).

**Bad comments** to avoid or remove:

- Redundant comments that restate the code.
- Misleading or stale comments — **worse than none**; keep comments in sync with the code.
- Mandated/noise comments added only to satisfy a quota.
- **Commented-out code** — delete it; version control is the history.

### 2.4 Error handling

- Prefer **exceptions over return codes**; do not bury failures in magic return values.
- **Fail fast** and provide **context** in the error (what operation, what input, what was expected).
- Do not return or pass `null`/`None` where a caller will not expect it; prefer optionals,
  empty collections, or explicit errors.
- Keep error handling separate from happy-path logic so both stay readable.

### 2.5 General guidelines

- **DRY** — Don't Repeat Yourself; extract duplicated logic, not duplicated accidents.
- **KISS** — keep it simple; reduce complexity as much as the problem allows.
- **YAGNI** — don't build speculative features.
- **SRP** — a module/class/function has one reason to change.
- **Law of Demeter** — talk to immediate collaborators, not their internals.
- **Boy Scout Rule** — leave the code cleaner than you found it (small, in-scope improvements).
- **No magic values** — name constants; document units and valid ranges.

---

## 3. Comment-tag taxonomy

Use these tags consistently across all languages so they are greppable and reviewable. `SAFETY` and
`SECURITY` are **mandatory** where they apply.

| Tag | Use for |
|---|---|
| `TODO(docs)` | Documentation is missing and should be added. |
| `FIXME(docs)` | A comment/doc conflicts with the implementation — resolve before relying on it. |
| `NOTE` | Important implementation context a maintainer must know. |
| `WARNING` | A fragile assumption or operational risk. |
| `SAFETY` | Safety-critical behaviour or invariant. **Mandatory** for safety-critical logic. |
| `SECURITY` | Auth, authorization, secrets, encryption, permissions, input validation, network exposure. **Mandatory** for security-sensitive logic. |
| `PERF` | A performance-sensitive trade-off. |

**When is the mandatory tag triggered?** Use this operational test rather than intuition:

- **`SAFETY`** — if the *absence* of this logic could cause physical harm, data loss, or
  irreversible system state.
- **`SECURITY`** — if the *absence* of this check could allow unauthorized access, data exposure,
  or privilege escalation.
- When the classification is uncertain, **apply the tag anyway** and add a `FIXME(docs)` noting the
  classification is unconfirmed — over-tagging a borderline case is cheaper than missing a real one.

```python
# SECURITY: Credentials are injected at runtime by the secrets manager
# (e.g. `infisical run --` or 1Password `op run --`) — never hardcoded or baked into env files.
token = load_secret("API_TOKEN")  # resolved from the injected environment, not a literal
```

---

## 4. Language-specific docstring standards

Document **public** APIs (exported functions, classes, structs, modules, services, interfaces).
Do not over-document trivial getters/setters or obvious private helpers.

| Language | Standard | Document |
|---|---|---|
| Python | PEP 257 docstrings + PEP 8; Google/NumPy/reST style per project | purpose, args, returns, raises, async/IO/network/DB side effects, timeouts/retries |
| JavaScript | JSDoc | params, returns, throws, async/Promise behaviour, side effects |
| TypeScript | TSDoc | as JSDoc, leaning on the type system; document non-obvious generics |
| Go | GoDoc (comment starts with the identifier name) | exported funcs/types, goroutines, channels, context cancellation, error returns |
| C | Doxygen | purpose, pointer ownership, buffer sizes/bounds, ISRs, volatile, endianness, timing |
| C++ | Doxygen | classes, ownership (raw vs smart ptr), RAII, exceptions, thread-safety, templates |
| Java | Javadoc | public classes/methods, exceptions, thread-safety, transactions, retries/timeouts |
| Rust | Rustdoc (`///` items, `//!` modules) | `Result` error cases, `unsafe` invariants, lifetimes, feature flags, concurrency |
| C# | XML doc comments | public members, exceptions, async, DI assumptions, thread-safety |
| SQL | inline + migration comments | table/column meaning, units, constraints, index purpose, non-obvious joins, retention |
| Shell/Bash | header + inline | purpose, required env vars, privileges, destructive ops, external deps, rollback |
| YAML/TOML/JSON | inline where supported, else external doc | purpose, units, valid ranges, operational impact, security-sensitive settings |

```python
def read_sensor_value(sensor_id: str, timeout_s: float) -> float:
    """Read the latest value from a configured sensor.

    Args:
        sensor_id: Unique sensor identifier from the device registry.
        timeout_s: Maximum time to wait for a response, in seconds.

    Returns:
        The latest sensor value, in the sensor's configured engineering units.

    Raises:
        TimeoutError: If the sensor does not respond before ``timeout_s``.
    """
```

For any language not listed, apply its ecosystem's recognised standard (KDoc, DocC, PHPDoc, YARD,
etc.) and follow the project's existing convention.

---

## 5. Domain rules

### 5.1 Industrial automation / embedded / IoT / PLC / SCADA

Safety- and process-critical code must make the physical reality explicit. Comment:

- signal purpose, source, and actuator destination;
- **units, scaling, normal operating range, alarm thresholds**;
- interlock, fail-safe, manual-override, watchdog, timeout, and retry behaviour;
- communication protocol and framing;
- commissioning assumptions and FAT/SAT verification relevance;
- handover notes.

```text
SAFETY: If tank temperature is unavailable for more than 30 s, heating output is disabled to
prevent uncontrolled heating during sensor failure. Do not relax this timeout without a FAT re-test.
```

(Directly relevant to regulated / safety-critical code — e.g. medical, industrial, or automotive —
where audit reviewers must be able to see the safety reasoning inline.)

### 5.2 Security

Document security-relevant **behaviour**, never security **values**.

- Document: authentication assumptions, authorization boundaries, input validation, network
  exposure, encryption assumptions, secret-loading method, permission model.
- **Never** put actual secrets, keys, tokens, passwords, certificates, confidential customer data,
  or sensitive internal network detail into comments. Reference secrets only by their manager
  handle/path (an Infisical key name or a 1Password `op://` reference), never a literal value.

### 5.3 Tests

Prefer a descriptive test **name** over a long comment. Add a comment only for non-obvious intent
(e.g. a regression's history), mock/hardware-simulation assumptions, or safety/security relevance.

```python
def test_heater_is_disabled_when_temperature_sensor_times_out():
    # Regression: a sensor timeout previously left the heating output enabled.
    ...
```

---

## 6. Editing discipline

When improving comments/docs in existing code:

- **Do not change runtime behaviour, logic, formatting, or names** unless explicitly requested —
  documentation passes are comment-only and produce small, reviewable diffs.
- Make the **smallest useful** improvement; do not refactor opportunistically beyond the Boy Scout
  Rule's narrow scope.
- Correct or remove misleading comments; flag a documentation-vs-implementation mismatch as
  `FIXME(docs)` and surface it rather than silently "fixing" behaviour you are unsure about.
- Preserve project conventions; do not introduce a competing comment style.

---

## 7. Anti-patterns (do not do)

- Comments that restate obvious code.
- Stale comments left behind after a code change.
- Commented-out code blocks.
- Secrets, tokens, internal IPs, or client-confidential detail in comments.
- Over-documenting trivial code to hit a density target.

---

## Sources

- [Summary of "Clean Code" by Robert C. Martin (wojteklu gist)](https://gist.github.com/wojteklu/73c6914cc446146b8b533c0988cf8d29)
- [Clean Code: A Handbook of Agile Software Craftsmanship — O'Reilly](https://www.oreilly.com/library/view/clean-code-a/9780136083238/)
- PEP 257 (Python docstrings), JSDoc/TSDoc, GoDoc, Doxygen, Javadoc, Rustdoc — language ecosystem standards.
