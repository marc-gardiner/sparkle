# Tests

```bash
bash tests/run.sh              # everything
bash tests/run.sh commit-guard # only files whose path matches the filter
bash tests/pr-checks.sh --filter commit-guard  # the same, in the Linux container (§ Platforms)
```

Exits non-zero if any case fails. `bash tests/pr-checks.sh` runs the same command before
every pull request, in a Linux container (§ Platforms) — untested code and unrun tests fail
the same way.

## The convention

| | |
|---|---|
| **Where** | `tests/`, mirroring source paths — `scripts/commit-guard.sh` → `tests/scripts/commit-guard.test.sh`. `tests/quality/` is the exception: checks that span many files (the gates an unmodified project runs, the benchmark fixture's quality topologies) |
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
(`claude_telemetry.py`) and the `benchmark/` harness
(`harness.py`, `metrics.py`, `compare.py`, `smoke.py` — Phase 14) and its `agent-evals/` scripts, plus the repros of defects a
bug hunt found, in the `test_benchmark_*` files named for the part of the harness each covers and
`test_claude_telemetry_transcript.py`, described below. `run.sh` invokes it as a second step, gated
behind the same filter argument as the shell loop; the entry point stays
`bash tests/run.sh`. `tests/python/conftest.py` puts `templates/` on
`sys.path` so a module there can be imported without turning `templates/`
into a package (it ships verbatim into consumer projects and must stay
plain scripts). Install with `pip install pytest`; the Linux check's image has it.

## Platforms

The suite runs on POSIX and on Windows under Git Bash. **Before every pull request,
`bash tests/pr-checks.sh` runs all of it on Linux and a subset of it on Windows**, on this
machine (since 2026-11-10, when the free plan's GitHub Actions minutes ran short):

- **Linux: the whole suite and shellcheck**, in a Docker container built from
  `tests/ci/Dockerfile`: Ubuntu 24.04 with bash, git, jq, Python with pytest and shellcheck,
  as a non-root user like `ubuntu-latest` (some tests check that an unreadable file is
  reported, and root can read anything). It runs on a clone of HEAD, so commit first.
  Docker Desktop must be running.
- **A few files, while working**: `--filter <pattern>` runs only `tests/run.sh <pattern>` in
  that container, on a clone of HEAD: no shellcheck, no Windows half. On a failure it prints the
  failing cases. Use it instead of a filtered run under Git Bash, where one slow file
  (`agent-registry-guard`) took 40 minutes; in the container it took under 2.5 minutes, building the image included (2026-11-12).
- **Windows: a subset**, under Git Bash: the harness itself (`tests/lib/`), every hook test
  file (a hook runs inside every session, so a Windows break there breaks every session), the
  files that cover a Windows path form, line endings or a heredoc, the files whose shipped code
  broke on Windows before, and pytest. The list, with the reason for each file, is
  `tests/ci/windows-subset.txt`. A line that names a file which no longer exists fails, so a
  rename cannot drop a file from it unseen. The files run side by side, up to half the machine's
  cores (2 to 4 at once), biggest first, so the half takes about as long as its slowest file:
  about 18 minutes in all (2026-11-14). `tests/scripts/commit-guard.test.sh` is left out, since
  it alone took 40 minutes there; the full Windows run covers it.
- **The whole suite on Windows** runs only when started by hand on GitHub,
  `gh workflow run tests-windows.yml -f full=true`, in four shards. Its first run (2026-11-08)
  passed in 17 to 28 minutes a shard, far faster than the 3 hours the suite takes under Git
  Bash on a developer's machine. Run it before a release that touches a script the subset does
  not cover.

`.github/workflows/tests.yml` and `tests-windows.yml` still exist, started by hand only
(`gh workflow run <file>`), for a run on GitHub's own runners.

So a Windows-only break in a file outside the subset is still invisible until
someone runs the full job or the suite by hand. That is not hypothetical: it is
how 25 failures accumulated unnoticed, split across a `jq` lookup, a `python3`
lookup, and three genuine Windows defects in shipped code (`ROADMAP.md` Phase
54). To run the subset locally, run `bash tests/run.sh <file>` for each line of
the workflow's list (`bash tests/run.sh python` is the pytest step).

The blind spot points **both ways**, and the second direction is the sharper one: a
POSIX-only break passes on Windows. On GitHub's runner it was caught only *after* the PR
was open; the Linux half of `tests/pr-checks.sh` now catches it before. `scripts/rules-index.sh` shipped calling a sibling script as a bare path, which
is green under Git Bash and `Permission denied` on Linux.

Three portability rules come out of that, and the first two have a helper so you do not
have to remember the reasoning:

| Don't | Do | Why |
|---|---|---|
| Pin `PATH` to `"$stub:/usr/bin:/bin"` and assume the tools you need are there | Append `$(bin_dir_of jq)` — `tests/lib/assert.sh` | Git Bash's `/bin` and `/usr/bin` are one mount, and `jq` is not in it. Narrow the pin for the binary you are *stubbing*, resolve the rest |
| Name an interpreter `"python3"` | `sys.executable` | On Windows `python3` is the Microsoft Store alias — a **different** interpreter from the one running the suite, with different packages installed |
| Run a sibling script as `"$SCRIPT_DIR/thing.sh" arg` | `bash "$SCRIPT_DIR/thing.sh" arg` | **Do not rely on the exec bit**: most scripts are committed `100644` and a few `100755` (`git ls-files -s scripts/`). Git Bash reports every file on an NTFS mount as executable, so a bare call runs locally and dies in CI. Applies to production scripts, not just tests |

The same trap in a third form: a fixture that mirrors a production expression
inline can agree with a bug and stay green. `tests/python/test_benchmark_metrics.py`
mirrored `str(cwd).replace("/", "-")` and pinned nothing. Call the production
helper for staging, and pin the rule itself against a literal in a separate
case.

Two things that already work and should stay that way: `mk_repo_spacey`
(`tests/lib/assert.sh`) covers the Windows spacey-path case, and `_init_repo`
sets `core.autocrlf false` so fixture output is not drowned in line-ending
warnings.

**macOS's bash 3.2 is not in CI either.** Some scripts are written for it (`scripts/commit-guard.sh`,
`scripts/reference-guard.sh`, `scripts/structure-scan.sh`, the hooks) and many use bash 4's
`declare -A`. `scripts/quality-lenses.sh` refuses below bash 4 (exit 2), so commit-guard's `lenses-delivered`
and `report-agrees` checks (whose `scripts/standards-report-check.sh` runs the loader) fail there instead of passing. Set `SPARKLE_OLD_BASH` to a bash older than 4 and the cases in
`tests/scripts/quality-lenses.test.sh` and `tests/scripts/commit-guard.test.sh` that need one run
it; unset, they print `skip`. Docker's `bash:3.2` image carries one at `/usr/local/bin/bash` (add
bash 5, git and jq with `apk add`, and run the suite with bash 5).

**Editing a `.sh` file from Python rewrites its line endings.** `Path.write_text`
translates `\n` to `os.linesep`, so a read/modify/write round trip turns a
shell script CRLF in the working tree. `.gitattributes` (`*.sh text eol=lf`)
keeps the committed blob correct, so this is invisible in a diff. Pass
`newline="\n"`, or use `sed`; `file <path>` tells you which ending a file has.

## shellcheck

`tests/pr-checks.sh` runs `shellcheck -S warning` over every tracked `.sh` file, in its Linux
container: errors and warnings fail it, style notes do not. To run it alone:

```bash
git ls-files -z '*.sh' | xargs -0 shellcheck -S warning
```

Fix a finding, or mark that one line with `# shellcheck disable=SCxxxx  # <reason>`. A
directive covers the next command only (on a line of `;`-joined commands, only the first),
and goes in front of a whole `case` or function, never a single case branch.
`tests/.shellcheckrc` turns off SC2034 ("appears unused") in `tests/` only, because the
`STATUS` and `OUTPUT` a test sets are read by `tests/lib/assert.sh`, which shellcheck checks
separately. On Windows, `scoop install shellcheck`. CI uses the copy preinstalled on
`ubuntu-latest` (0.9.0 on 2026-11-03), and a newer local copy may find more.

## Writing a test

```bash
. "$ASSERT"

t "clean-tree: a modified tracked file fails"
  repo=$(mk_repo)
  commit_files "$repo" README.md
  write_file "$repo" README.md "modified after the commit"
  run_guard "$repo"
  expect_exit 1
  expect_out "clean-tree"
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
| `set_origin_head <repo> <branch>` | points `origin/HEAD` at the local `<branch>`, where the scripts read the metadata branch's name |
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

## Bug-hunt cases — repros that are now regression tests

The opposite of the section above. A `KNOWN GAP` case pins behaviour that is
wrong so a future change is visible; a bug-hunt case asserted the **correct**
behaviour of a defect that still existed, so it was red on the day it was
written and became an ordinary regression test the moment the bug was fixed.

Every hunt's defects are fixed, and every case runs in the ordinary suite,
beside its siblings in `tests/hooks/`, `tests/scripts/` and `tests/tools/`.
Search a test file for `BUG-` to find them. Each keeps its BUG-id, the comment
saying what was wrong, and a **control** beside it asserting the neighbouring
correct behaviour. A fix that turns a control red is too broad.

The 2026-08-28 and 2026-09-26 hunts' cases started in a `tests/bug-hunt/`
staging folder, red and skipped unless `SPARKLE_BUGHUNT=1` was set, until their
fixes shipped. ROADMAP.md Phase 54 moved them out: each target file's section
is headed "Bug-hunt regression cases", and the folder's fixtures went into
`tests/lib/assert.sh` (`mk_repo [dir-infix]`) or the test file that needed them.
The 2026-11-07 hunt's cases staged there the same way and moved out with their
fixes in 19.23.0, each under a "bug hunt 2026-11-07" heading in its file.
`SPARKLE_BUGHUNT` gates nothing.

The Python files for those hunts' defects are named for what each covers
(`test_benchmark_compare_quality_gate.py`, `test_benchmark_compare_renames.py`,
`test_benchmark_harness_halts.py`, `test_benchmark_run_accounting.py`,
`test_benchmark_smoke_teardown.py`, `test_claude_telemetry_transcript.py`). They keep their per-bug
commentary; that history is why each case exists.

### Phase 86 (2026-09-27): fixed in the same PR, tested beside their siblings

Phase 86's 27 defects were fixed in the PR that found them, so their cases went straight
into `tests/hooks/`, `tests/scripts/` and `tests/tools/` (each file's section headed
"bug hunt 2026-09-27"), plus `tests/python/test_benchmark_run_accounting.py` — never into a
staging folder. Every fix was also proven by breaking it: its breaks are now spread
over each script's own table in `tests/mutants/`, and the rows that put a fixed file back as it
was are in `tests/mutants/reverted-fixes.tsv` (below), run with `--base 7696000^1`, the commit
before the fixes.

## `tests/mutants.sh` — break each check, prove its test goes red

A test only counts if it fails when the code it guards is broken. `tests/mutants.sh`
checks that for a table of breaks, each in a throwaway copy of the tree at HEAD:

```bash
bash tests/mutants.sh <table> [--jobs N] [--base <ref>] [--timeout SECS] [id-filter]
```

**When.** A new check, or a fix to a check, lands: add rows for it to a table in
`tests/mutants/` and run that table. `scout-misses.tsv` and `reverted-fixes.tsv` are the
examples to copy; `test-harness.tsv` breaks fail-fast and this tool itself. Run a change
to either through it. Name a table for the script or behaviour its rows break, never for the batch,
bug hunt or plan that wrote them; rows for one script go in that script's own table. Commit first — the copies are of HEAD, and the tool warns when the
tree is dirty.

**A row** is TAB-separated, LF line endings (`.gitattributes` enforces that for `.tsv`):

```
<id>  <file>  <old text>  <new text>  <filter>  [only:<os>]
```

- Rows sharing an id are one break, applied together.
- `<old>` is replaced at its first occurrence. If it is not in the file the break is
  `INVALID`, never killed — a refactor that moves the line shows up here instead of
  quietly weakening the proof.
- Give `<old>` enough of its line to occur once in the file, so a copy added above it
  later cannot move the break somewhere else. Where one line cannot do that (two lines
  read the same), the row relies on the first occurrence: say so in a `#` line above it.
  Two rows of one break with the same `<old>` change its first two occurrences, in turn.
  The tool does not refuse a repeated `<old>`, because those rows are real breaks.
- `<new>` may be `<EMPTY>` (delete `<old>`; an empty field cannot be written between two
  TABs) or `<REVERT>` (put back the whole file as it was at `--base`).
- `<filter>` is a `tests/run.sh` filter, or `py:<test file> <pytest -k expression>`.
- `only:linux` (or `windows`, `macos`) marks a break that can only be proven on that OS.
  On 2026-11-01 a break removing `{ sub(/\r$/, "") }` survived a CRLF test under Git Bash,
  because Git Bash's gawk strips the CR as it reads; the line only matters on Linux.
  Elsewhere such a row is reported `skipped`, by name, rather than as a permanent
  survivor. **A table proven on one OS has not been proven on the other**: the tool
  prints which OS it ran on.

**Verdicts.** Only the first is proof.

| Verdict | Meaning |
|---|---|
| `killed` | `tests/run.sh` reached its own summary and reported a failed case. The first FAIL line is printed as the evidence. |
| `SURVIVED` | The tests passed with the break in place. |
| `NO VERDICT` | The run died without its summary line, matched no test file, or failed only through a crash the runner reported for a test file. A file killed from outside — for memory, say — looks exactly like that, so it is not proof. |
| `TIMEOUT` | Over `--timeout` (default 1200s). A break can cause an endless loop; read it and decide. It fails the run. |
| `INVALID` | An `<old>` text, or a `<REVERT>` file, was not found. |
| `skipped` | `only:<os>` names another OS. |

The tool exits 0 only when the unbroken copy passes every filter first (the baseline;
against a red baseline a kill proves nothing) and every break run is killed. A table
or id filter that selects no break is refused — running nothing proves nothing.

**How it runs.** `--jobs` workers (default 4) each get their own copy and their own
`TMPDIR`, and reuse that copy between breaks, restoring it from a private git index and
checking it is back to pristine. Results print in table order whatever order the
workers finish in, so two runs can be compared with `diff`. Do not raise the default:
two runs at once were once stopped by Claude Code for low memory, cause never found. No
new break starts while free memory is under 1 GB (a judgment call, not a measurement);
the tool waits, says so on stderr, and reports the lowest free memory it saw.

Breaks run with `SPARKLE_FAIL_FAST=1`: `tests/lib/assert.sh` stops a file at its first
failed case and `tests/run.sh` stops at the first failing file (`-x` for pytest). The
baseline runs without it. A break that survives still costs its whole test file, so
fail-fast only speeds up the kills. Nothing else sets the variable; unset, both files
behave exactly as before.
