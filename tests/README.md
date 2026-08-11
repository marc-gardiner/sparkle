# Tests

```bash
bash tests/run.sh              # everything
bash tests/run.sh commit-guard # only files whose path matches the filter
```

Exits non-zero if any case fails. `.github/workflows/tests.yml` runs the same
command — untested code and unrun tests fail the same way.

## The convention

This is the repo's first test directory, so the shape it sets is the shape
everything else inherits.

| | |
|---|---|
| **Where** | `tests/`, mirroring source paths — `scripts/commit-guard.sh` → `tests/scripts/commit-guard.test.sh` |
| **Naming** | `*.test.sh` for shell. The runner discovers by that suffix; nothing is registered by hand |
| **Runner** | `tests/run.sh` — plain bash |
| **Helpers** | `tests/lib/assert.sh`, sourced via `$ASSERT` (the runner exports it) |
| **Dependencies** | bash and git. Nothing else, ever |

**Why not bats-core, or pytest driving subprocesses.** The repo has no
`package.json`, no `pyproject.toml`, and no `Makefile`. Either choice would
make the test suite the first thing in Sparkle to need an install step, on a
plugin whose whole shipped surface is markdown plus a handful of scripts. The
thing under test is bash; the tests are bash; there is nothing to bootstrap.

Tests must **not** live under `templates/` or `hooks/` — `/sparkle:init` copies
those directories into consumer projects.

**Python** (`templates/*.py`, ROADMAP Phase 13) goes in `tests/python/` under pytest
when it is written. `run.sh` will invoke it as a second step; the entry point
stays `bash tests/run.sh`.

## Writing a test

```bash
. "$ASSERT"

t "C1: a modified tracked file fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "C1 clean-tree"
```

`t` names the case; every `expect_*` after it records a pass or failure against
that name. Assertions do not abort the file — a broken case reports and the
rest still run.

| Helper | |
|---|---|
| `mk_repo` | throwaway git repo with one baseline commit, printed path |
| `mk_empty_repo` | same, with no commits |
| `mk_repo_spacey` | same, at a path containing a space |
| `commit_files <repo> <path>...` | writes and commits the paths together |
| `write_file <repo> <path> [content]` | writes **without** committing |
| `run_guard <args>...` | runs the guard, sets `$STATUS` and `$OUTPUT` |
| `run_cmd <cmd> <args>...` | same, for any command |
| `expect_exit` / `expect_out` / `expect_no_out` | `expect_out` is substring, not regex |

Fixtures live under one per-run temp dir and are removed on exit, including
after a crash.

**Fixtures always commit on top of a baseline.** `git diff-tree` reports no
files for a root commit — it has no parent to diff against — so a fixture that
puts the files under test in the first commit measures nothing at all.

## Pinning behaviour that is wrong

Some cases assert current behaviour that is a known defect. Label them
`KNOWN GAP` or `CHARACTERIZATION` in the test name, say which roadmap item
flips them, and say why in a comment. They exist to make the change visible in
a diff when someone makes it — not to bless it.
