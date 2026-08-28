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
| **Dependencies** | bash and git for the shell suite. `tests/python/` additionally needs `pytest` |

**Why not bats-core for the shell suite, or pytest driving subprocesses instead
of a plain runner.** The repo has no `package.json` and no `Makefile`. The
thing under test is bash; the tests are bash; there is nothing to bootstrap
for that half of the suite.

Tests must **not** live under `templates/` or `hooks/` — `/sparkle:init` copies
those directories into consumer projects.

**Python** (`templates/*.py`, ROADMAP Phase 13) lives in `tests/python/` under
pytest — the one dependency the suite has, needed because the code under test
(`claude_transcript_to_md.py`) is itself Python with real logic worth unit
testing, not a shell wrapper. `run.sh` invokes it as a second step, gated
behind the same filter argument as the shell loop; the entry point stays
`bash tests/run.sh`. `tests/python/conftest.py` puts `templates/` on
`sys.path` so a module there can be imported without turning `templates/`
into a package (it ships verbatim into consumer projects and must stay
plain scripts). Install with `pip install pytest`; CI does the same.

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

## `tests/bug-hunt/` — repros for defects that are not fixed yet

The opposite of the section above. A `KNOWN GAP` case pins behaviour that is
wrong so a future change is visible; a bug-hunt case asserts the **correct**
behaviour of a defect that still exists, so it is red today and becomes an
ordinary regression test the moment the bug is fixed.

Because they are red, the whole tree is gated behind one environment variable:

```bash
bash tests/run.sh                              # normal suite — green
SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt   # the repros — red
SPARKLE_BUGHUNT=1 bash tests/run.sh python     # the Python repros — red
```

Shell cases call `bug_gate <BUG-id>` as the first line of the case
(`tests/bug-hunt/gate.sh`, which also sources `$ASSERT` and adds the fixtures
these need); Python cases carry a module-level `pytest.mark.skipif`. `bug_gate`
records one passing assertion naming the skip, because `run.sh` fails a file
that runs no assertions at all.

Every case has a **control** beside it asserting the neighbouring correct
behaviour. A fix that turns a control red is too broad.

**Fixing one means deleting its gate.** Fix → watch the repro pass → delete that
case's `bug_gate` line → run the full suite. When the last gate is gone, delete
`gate.sh` and move the cases into `tests/scripts/` and `tests/hooks/` beside
their siblings; the directory is a staging area, not a permanent home.

Findings, failure scenarios and fix instructions live in
`.untracked/bug-hunt-2026-08-28.md`; the queue entry is `ROADMAP.md` Phase 54.
