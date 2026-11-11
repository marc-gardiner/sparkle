# Project profile

<!-- sparkle:profile 1 · format: templates/profile-template.md · checked by scripts/profile-check.sh -->

## Purpose
> Owner-given 2026-11-11 — no project doc holds this; edit it here.
- A fixture project: a one-function greeting CLI, used only to drive Sparkle's own build harness (`benchmark/`) end to end.
- It has no real users. It prints `Hello, <name>!` for an optional name argument, defaulting to `Hello, World!`.
- It must stay small: a change that grows it beyond one task that drops `spec` defeats its purpose (cheap, fast, repeatable runs).

## Personas
> Owner-given 2026-11-11 — no project doc holds this; edit it here.
- `harness` — the Sparkle benchmark harness (`benchmark/harness.py`), driving real `/sparkle:*` commands against this project non-interactively.
- `maintainer` — a Sparkle maintainer running `scripts/hello-world-check.sh` before a PR against the Sparkle repo.

## Principles
> Owner-given 2026-11-11 — no project doc holds this; edit it here.
- Keep it to one file plus one test file. Its value is being small and fast to build, not being realistic.
- TDD: a change to `hello.py` needs a failing test in `test_hello.py` first.

## Layout
| Path | Role | New files | Tests |
|---|---|---|---|
| ./ | everything: `hello.py` and its tests, no subdirectories | .py | `test_hello.py`, flat, beside `hello.py` |

## Testing
- pytest, plain `assert` statements; default discovery (`test_*.py`).
- One test function per behavior. Unit tests only: there is nothing to integration-test.

## Stack
- Python 3.9 or later. No framework, no third-party runtime dependency, no lockfile.

## Commands
### Test
```bash
pytest
```
### Full Suite
```bash
pytest
```
### Build
None: it is a script, there is no build step.
### Lint
None: no linter is configured; out of scope for a fixture this small.
### Type Check
None: no type checker is configured.

## Sources
| Question | State | Source | Checked |
|---|---|---|---|
| purpose | owner | given at ignite | 2026-11-11 |
| personas | owner | given at ignite | 2026-11-11 |
| principles | owner | given at ignite | 2026-11-11 |
| architecture | none | one module, `hello.py`; nothing to describe | 2026-11-11 |
| layout | value | git ls-files | 2026-11-11 |
| testing | value | test_hello.py | 2026-11-11 |
| stack | value | hello.py | 2026-11-11 |
| external-systems | none | confirmed at ignite | 2026-11-11 |
| commands | value | README.md | 2026-11-11 |
| known-failures | none | ran at ignite, none failing | 2026-11-11 |
