#!/usr/bin/env bash
# Tests for the test harness itself.
#
# Every other assertion in this repo is worth exactly as much as the harness's
# ability to report a failure. A suite that cannot go red passes forever and
# looks identical to one that works — which is the same failure mode as tests
# that are never run, and the reason CI runs this runner rather than trusting
# that someone did.
#
# Each case writes a throwaway test file, runs it in a child bash the way the
# runner does, and checks the exit code and the counts it reports back.

# shellcheck source=./assert.sh
. "$ASSERT"

# run_child <body> — writes a test file, runs it, sets STATUS/OUTPUT and the
# CHILD_PASS/CHILD_FAIL counts it reported. The child runs with fail-fast off
# unless CHILD_FF=1, whatever this file's own run was given — tests/mutants.sh
# runs this file with it on.
run_child() {
  local f="$TEST_TMP/child.$RANDOM.test.sh"
  local rf="$TEST_TMP/child-result.$RANDOM"
  {
    printf '. "$ASSERT"\n'
    printf '%s\n' "$1"
  } > "$f"
  local ff=(-u SPARKLE_FAIL_FAST)
  [ "${CHILD_FF:-}" = 1 ] && ff=(SPARKLE_FAIL_FAST=1)
  OUTPUT=$(env "${ff[@]}" ASSERT="$ASSERT" RESULT_FILE="$rf" bash "$f" 2>&1)
  STATUS=$?
  CHILD_PASS=""; CHILD_FAIL=""; CHILD_RC=""
  [ -s "$rf" ] && read -r CHILD_PASS CHILD_FAIL CHILD_RC < "$rf"
}

t "a failing expectation exits non-zero"
  run_child 't "deliberate failure"
             STATUS=1
             expect_exit 0'
  expect_exit 1

t "a failing expectation is counted and named"
  expect_out "deliberate failure"
  expect_out "FAIL"
  run_cmd test "$CHILD_FAIL" = "1"
  expect_exit 0

t "a passing expectation exits zero"
  run_child 't "deliberate pass"
             STATUS=0
             expect_exit 0'
  expect_exit 0
  expect_out "ok"

t "counts are reported back to the runner"
  run_child 't "one"
             STATUS=0; expect_exit 0
             t "two"
             STATUS=1; expect_exit 1
             t "three"
             STATUS=0; expect_exit 1'
  run_cmd test "$CHILD_PASS $CHILD_FAIL" = "2 1"
  expect_exit 0

t "one failure does not stop the rest of the file"
  run_child 't "first fails"
             STATUS=9; expect_exit 0
             t "second still runs"
             STATUS=0; expect_exit 0'
  expect_out "second still runs"

t "expect_out is a substring match, not a regex"
  run_child 'OUTPUT="prod=1 test=0"
             t "metacharacters are literal"
             expect_out "prod=1 test=0"
             t "a regex that would match is not treated as one"
             expect_out "prod=. test=."'
  expect_exit 1
  run_cmd test "$CHILD_PASS $CHILD_FAIL" = "1 1"
  expect_exit 0

t "expect_no_out fails when the string IS present"
  run_child 'OUTPUT="VERDICT: PASS"
             t "should fail"
             expect_no_out "VERDICT"'
  expect_exit 1

t "a file that crashes before reporting produces no counts"
  # The runner turns this into a failure rather than a silent skip; here we
  # only prove the child reports nothing, which is the condition it keys on.
  run_child 't "dies first"
             exec kill -9 $$'
  run_cmd test -z "$CHILD_PASS"
  expect_exit 0

t "the dying exit status is reported alongside the counts"
  # What lets the runner tell a crash from a clean file: the trap captures $?
  # as its first statement, before any cleanup can overwrite it.
  run_child 't "one"
             STATUS=0; expect_exit 0
             exit 7'
  run_cmd test "$CHILD_PASS $CHILD_FAIL $CHILD_RC" = "1 0 7"
  expect_exit 0

t "a clean file reports a zero dying status"
  run_child 't "one"
             STATUS=0; expect_exit 0'
  run_cmd test "$CHILD_RC" = "0"
  expect_exit 0

# --- SPARKLE_FAIL_FAST (tests/mutants.sh) -----------------------------------

t "fail-fast: a file stops at its first failure"
  CHILD_FF=1 run_child 't "first fails"
                        STATUS=9; expect_exit 0
                        t "never reached"
                        STATUS=0; expect_exit 0'
  expect_exit 1
  expect_out "first fails"
  expect_no_out "never reached"

t "fail-fast: the stopped file still reports its counts, as a clean stop, not a crash"
  run_cmd test "$CHILD_PASS $CHILD_FAIL $CHILD_RC" = "0 1 0"
  expect_exit 0

t "fail-fast: the failure's output block is still printed before it stops"
  CHILD_FF=1 run_child 't "with output"
                        OUTPUT="the evidence"; STATUS=9; expect_exit 0'
  expect_out "--- output ---"
  expect_out "the evidence"

t "fail-fast: passes before the failure are counted"
  CHILD_FF=1 run_child 't "one"
                        STATUS=0; expect_exit 0
                        t "two"
                        STATUS=1; expect_exit 0
                        t "three"
                        STATUS=0; expect_exit 0'
  run_cmd test "$CHILD_PASS $CHILD_FAIL $CHILD_RC" = "1 1 0"
  expect_exit 0

t "fail-fast off: every case still runs after a failure"
  run_child 't "one"
             STATUS=1; expect_exit 0
             t "two"
             STATUS=0; expect_exit 0'
  expect_out "two"
  run_cmd test "$CHILD_PASS $CHILD_FAIL" = "1 1"
  expect_exit 0

t "fixtures are cleaned up when a test file exits"
  run_child 'printf "%s" "$TEST_TMP" > '"$TEST_TMP"'/leaked-path
             t "noop"
             STATUS=0; expect_exit 0'
  leaked=$(cat "$TEST_TMP/leaked-path")
  run_cmd test ! -d "$leaked"
  expect_exit 0


# CR-540: when the baseline commit cannot be made, `git commit -q` still prints its status on
# stdout, and $(mk_repo) took that text for the start of the repo's path. Here the repo's own
# exclude file (from git's template dir) hides .baseline, so `git add -A` stages nothing and the
# commit has nothing to record.
t "mk_repo fails with an empty path when the baseline commit cannot be made"
  mkdir -p "$TEST_TMP/no-baseline-template/info"
  printf '.baseline\n' > "$TEST_TMP/no-baseline-template/info/exclude"
  got=$(GIT_TEMPLATE_DIR="$TEST_TMP/no-baseline-template" mk_repo 2>/dev/null); rc=$?
  [ "$rc" -ne 0 ] && [ -z "$got" ] && _ok || _no "mk_repo exited $rc and printed: $got"

t "mk_repo_spacey fails with an empty path when the baseline commit cannot be made"
  got=$(GIT_TEMPLATE_DIR="$TEST_TMP/no-baseline-template" mk_repo_spacey 2>/dev/null); rc=$?
  [ "$rc" -ne 0 ] && [ -z "$got" ] && _ok || _no "mk_repo_spacey exited $rc and printed: $got"

t "mk_repo still prints only the path of a repo that has its baseline commit"
  got=$(mk_repo); rc=$?
  [ "$rc" -eq 0 ] && [ -d "$got/.git" ] && [ "$(git -C "$got" rev-list --count HEAD)" = 1 ] && _ok || _no "rc=$rc path=$got"
