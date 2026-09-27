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

Tests must **not** live under `templates/` or `hooks/` — `/sparkle:ignite` copies
those directories into consumer projects.

**Python** lives in `tests/python/` under pytest — the one dependency the suite
has, needed because the code under test is itself Python with real logic worth
unit testing, not a shell wrapper. It covers two sources: `templates/*.py`
(`claude_transcript_to_md.py`, ROADMAP Phase 13) and the `benchmark/` harness
(`harness.py`, `metrics.py`, `compare.py` — Phase 14), plus the bug-hunt repros
in `test_bughunt_*.py` described below. `run.sh` invokes it as a second step, gated
behind the same filter argument as the shell loop; the entry point stays
`bash tests/run.sh`. `tests/python/conftest.py` puts `templates/` on
`sys.path` so a module there can be imported without turning `templates/`
into a package (it ships verbatim into consumer projects and must stay
plain scripts). Install with `pip install pytest`; CI does the same.

## Platforms

The suite runs on POSIX and on Windows under Git Bash. **CI verifies POSIX
only** — `.github/workflows/tests.yml` runs on `ubuntu-latest` and nothing
else, so a Windows-only break is invisible until someone runs the suite there
by hand. That is not hypothetical: it is how 25 failures accumulated
unnoticed, split across a `jq` lookup, a `python3` lookup, and three genuine
Windows defects in shipped code (`ROADMAP.md` Phase 54).

The blind spot points **both ways**, and the second direction is the sharper one: a
POSIX-only break passes on Windows and is caught by CI, but only *after* the PR is
open. `scripts/rules-index.sh` shipped calling a sibling script as a bare path, which
is green under Git Bash and `Permission denied` on Linux.

Three portability rules come out of that, and the first two have a helper so you do not
have to remember the reasoning:

| Don't | Do | Why |
|---|---|---|
| Pin `PATH` to `"$stub:/usr/bin:/bin"` and assume the tools you need are there | Append `$(bin_dir_of jq)` — `tests/lib/assert.sh` | Git Bash's `/bin` and `/usr/bin` are one mount, and `jq` is not in it. Narrow the pin for the binary you are *stubbing*, resolve the rest |
| Name an interpreter `"python3"` | `sys.executable` | On Windows `python3` is the Microsoft Store alias — a **different** interpreter from the one running the suite, with different packages installed |
| Run a sibling script as `"$SCRIPT_DIR/thing.sh" arg` | `bash "$SCRIPT_DIR/thing.sh" arg` | **No script in this repo carries an exec bit** (`git ls-files -s scripts/` is all `100644`). Git Bash reports every file on an NTFS mount as executable, so a bare call runs locally and dies in CI. Applies to production scripts, not just tests |

The same trap in a third form: a fixture that mirrors a production expression
inline can agree with a bug and stay green. `tests/python/test_benchmark_metrics.py`
mirrored `str(cwd).replace("/", "-")` and pinned nothing. Call the production
helper for staging, and pin the rule itself against a literal in a separate
case.

Two things that already work and should stay that way: `mk_repo_spacey`
(`tests/lib/assert.sh`) covers the Windows spacey-path case, and `_init_repo`
sets `core.autocrlf false` so fixture output is not drowned in line-ending
warnings.

**Editing a `.sh` file from Python rewrites its line endings.** `Path.write_text`
translates `\n` to `os.linesep`, so a read/modify/write round trip turns a
shell script CRLF in the working tree. `.gitattributes` (`*.sh text eol=lf`)
keeps the committed blob correct, so this is invisible in a diff. Pass
`newline="\n"`, or use `sed`; `file <path>` tells you which ending a file has.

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

## `tests/bug-hunt/` — repros that are now regression tests

The opposite of the section above. A `KNOWN GAP` case pins behaviour that is
wrong so a future change is visible; a bug-hunt case asserted the **correct**
behaviour of a defect that still existed, so it was red on the day it was
written and became an ordinary regression test the moment the bug was fixed.

**Every gate is gone.** All 30 of Phase 54's defects shipped across PR1–PR5.
Phase 85's hunt (2026-09-26) brought `bug_gate` back for its unfixed repros, and
the last eight — BUG-39, 40, 41, 51, 52, 53, 54 and 55 — shipped in 9.1.7. So
every case here, and every `tests/python/test_bughunt_*` file, now runs
unconditionally in the ordinary suite:

```bash
bash tests/run.sh bug-hunt     # green, like any other directory
```

`SPARKLE_BUGHUNT` no longer gates anything — shell or Python — and `bug_gate`
has been deleted from `gate.sh` along with its last caller. Setting the variable
changes nothing. Phase 85's BUG-42 is still open, but it never had a repro test,
so nothing here waits on it. What remains in `gate.sh` is fixtures: the paths `run.sh` does
not export, plus the repo and hook helpers these cases need beyond
`tests/lib/assert.sh`.

Every case has a **control** beside it asserting the neighbouring correct
behaviour. A fix that turns a control red is too broad.

**This directory is now ready to dissolve.** It is a staging area, not a
permanent home: with no gates left, the cases belong in `tests/scripts/` and
`tests/hooks/` beside their siblings and `gate.sh`'s fixtures belong in
`tests/lib/assert.sh`. That move is tracked in `ROADMAP.md` Phase 54 and is
deliberately not bundled with the fixes — relocating its green cases is a
test-layout change, and doing it inside a fix PR would bury the fixes.

The two Python files keep their `test_bughunt_*` names and their per-bug
commentary; that history is why each case exists.

Findings, failure scenarios and fix instructions live in
`.untracked/bug-hunt-2026-08-28.md`; the queue entry is `ROADMAP.md` Phase 54.

### Phase 86 (2026-09-27): fixed in the same PR, tested beside their siblings

Phase 86's 27 defects were fixed in the PR that found them, so their cases went straight
into `tests/hooks/`, `tests/scripts/` and `tests/tools/` (each file's section headed
"bug hunt 2026-09-27"), plus `tests/python/test_bughunt_phase86.py` — not into this
directory. What this directory gained is `phase86-mutants.sh` and its table
`phase86-mutants.tsv`: a mutation check that reverts each fix, and applies a one-line
mutant to it, in a throwaway copy of the tree, and requires the guarding tests to go red.

```bash
bash tests/bug-hunt/phase86-mutants.sh <base-ref> [id-filter]
```

A mutant row whose `<old>` text no longer occurs is reported INVALID, never counted as
killed — so a refactor that moves the fixed line shows up here instead of silently
weakening the check.
