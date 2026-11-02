#!/usr/bin/env bash
# Tests for tests/run.sh — the runner.
#
# assert.test.sh proves a single test FILE can go red. This proves the RUNNER
# turns that into a non-zero exit, which is the only thing CI actually reads.
# Everything else in this repo is downstream of that one property.
#
# The cases that matter most are the silent ones: a file that crashes, or runs
# nothing at all, must fail the run rather than contribute zero and disappear.
# A green suite that stopped running is indistinguishable from a green suite.
#
# Each case builds a fixture tests/ tree and points the runner at it with
# SPARKLE_TESTS_DIR.

# shellcheck source=./assert.sh
. "$ASSERT"

RUNNER="$(cd "$(dirname "$ASSERT")/.." && pwd)/run.sh"

# fixture_dir — a fresh directory to hold fixture test files.
fixture_dir() {
  mktemp -d "$TEST_TMP/fixture.XXXXXX"
}

# fixture <dir> <name> <body> — writes a test file into the fixture tree.
fixture() {
  printf '. "$ASSERT"\n%s\n' "$3" > "$1/$2.test.sh"
}

# Fail-fast off unless RUNNER_FF=1, whatever this file's own run was given.
run_runner() {
  local dir="$1"; shift
  local ff=(-u SPARKLE_FAIL_FAST)
  [ "${RUNNER_FF:-}" = 1 ] && ff=(SPARKLE_FAIL_FAST=1)
  run_cmd env "${ff[@]}" SPARKLE_TESTS_DIR="$dir" bash "$RUNNER" "$@"
}

t "a passing file exits 0"
  d=$(fixture_dir)
  fixture "$d" a 't "ok case"
                 STATUS=0; expect_exit 0'
  run_runner "$d"
  expect_exit 0
  expect_out "all 1 passed"

t "a failing assertion exits 1"
  d=$(fixture_dir)
  fixture "$d" a 't "bad case"
                  STATUS=1; expect_exit 0'
  run_runner "$d"
  expect_exit 1
  expect_out "1 failed"

t "failures and passes are totalled across files"
  d=$(fixture_dir)
  fixture "$d" a 't "one"
                  STATUS=0; expect_exit 0'
  fixture "$d" b 't "two"
                  STATUS=0; expect_exit 0
                  t "three"
                  STATUS=1; expect_exit 0'
  run_runner "$d"
  expect_exit 1
  expect_out "1 failed, 2 passed (2 files)"

# REGRESSION. A test file that sources the helpers and then hits a syntax error
# still fires the EXIT trap, so it used to report "0 passed, 0 failed" and the
# runner printed "all 0 passed" and exited 0 — a broken test file was silently
# skipped and CI stayed green. This is the failure mode the whole suite exists
# to prevent, sitting in the harness itself.
t "REGRESSION: a file with a syntax error fails the run"
  d=$(fixture_dir)
  printf '. "$ASSERT"\nt "x"\nif [ ; then\n' > "$d/broken.test.sh"
  run_runner "$d"
  expect_exit 1
  expect_out "FAIL"

t "a file that dies partway through fails the run, not just the cases it missed"
  d=$(fixture_dir)
  fixture "$d" a 't "ran before the crash"
                  STATUS=0; expect_exit 0
                  exit 3
                  t "never reached"
                  STATUS=0; expect_exit 0'
  run_runner "$d"
  expect_exit 1
  expect_out "aborted mid-run"

t "a file that runs no assertions fails the run"
  d=$(fixture_dir)
  fixture "$d" a '# sources the helpers and does nothing else'
  run_runner "$d"
  expect_exit 1
  expect_out "no assertions"

t "a file killed before it can report fails the run"
  d=$(fixture_dir)
  fixture "$d" a 'kill -9 $$'
  run_runner "$d"
  expect_exit 1
  expect_out "FAIL"

t "the failing file is named in the summary"
  d=$(fixture_dir)
  fixture "$d" ok_one 't "fine"
                       STATUS=0; expect_exit 0'
  fixture "$d" bad_one 't "not fine"
                        STATUS=1; expect_exit 0'
  run_runner "$d"
  expect_out "bad_one.test.sh"

t "a filter that matches nothing fails rather than reporting success"
  d=$(fixture_dir)
  fixture "$d" a 't "ok"
                  STATUS=0; expect_exit 0'
  run_runner "$d" no-such-name
  expect_exit 1
  expect_out "no test files matched"

t "a filter selects a subset"
  d=$(fixture_dir)
  fixture "$d" alpha 't "a"
                      STATUS=0; expect_exit 0'
  fixture "$d" beta  't "b"
                      STATUS=1; expect_exit 0'
  run_runner "$d" alpha
  expect_exit 0
  expect_out "(1 files)"

# A test file reading stdin used to swallow the runner's own file list, so
# every file after it silently never ran — the same class of disappearance as
# the crash case above.
t "a file that reads stdin does not consume the remaining file list"
  d=$(fixture_dir)
  fixture "$d" a_reads_stdin 'cat >/dev/null
                              t "read stdin"
                              STATUS=0; expect_exit 0'
  fixture "$d" b_after 't "still runs"
                        STATUS=0; expect_exit 0'
  run_runner "$d"
  expect_exit 0
  expect_out "(2 files)"

t "test files are run in a stable, sorted order"
  d=$(fixture_dir)
  fixture "$d" 2_second 't "s"
                         STATUS=0; expect_exit 0'
  fixture "$d" 1_first  't "f"
                         STATUS=0; expect_exit 0'
  run_cmd env -u SPARKLE_FAIL_FAST SPARKLE_TESTS_DIR="$d" bash "$RUNNER"
  first_listed=$(printf '%s' "$OUTPUT" | grep -o '[12]_[a-z]*\.test\.sh' | head -1)
  run_cmd test "$first_listed" = "1_first.test.sh"
  expect_exit 0

# --- SPARKLE_FAIL_FAST (tests/mutants.sh) -----------------------------------

t "fail-fast: the runner stops at the first failing file"
  d=$(fixture_dir)
  fixture "$d" a_bad   't "red"
                        STATUS=1; expect_exit 0'
  fixture "$d" b_after 't "would run"
                        STATUS=0; expect_exit 0'
  RUNNER_FF=1 run_runner "$d"
  expect_exit 1
  expect_no_out "b_after.test.sh"

t "fail-fast: a stopped file is counted as a failure, not called a crash"
  expect_out "1 failed, 0 passed (1 files)"
  expect_no_out "aborted mid-run"
  expect_no_out "without reporting"

t "fail-fast: files before the first failure all run"
  d=$(fixture_dir)
  fixture "$d" a_ok  't "green"
                      STATUS=0; expect_exit 0'
  fixture "$d" b_bad 't "red"
                      STATUS=1; expect_exit 0'
  fixture "$d" c_after 't "would run"
                        STATUS=0; expect_exit 0'
  RUNNER_FF=1 run_runner "$d"
  expect_out "1 failed, 1 passed (2 files)"

t "fail-fast off: every file still runs after a failure"
  run_runner "$d"
  expect_out "1 failed, 2 passed (3 files)"
