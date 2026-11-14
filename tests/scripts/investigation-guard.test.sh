#!/usr/bin/env bash
# Tests for scripts/investigation-guard.sh — the presence gate on a fix loop's
# iteration record.
#
# The properties pinned hardest, because each is a way the gate could look like
# it works while enforcing nothing:
#   1. A missing `Fix Applied:` line FAILS. The whole check keys off that line;
#      if its absence passed, an agent could skip the record entirely by not
#      declaring anything, which is precisely the silent skip this exists to end.
#   2. `Fix Applied: no` must NOT carry the fields. An always-rendered block is
#      how "N/A" gets normalised, and it would also let a fix be logged as a
#      non-fix while carrying a record.
#   3. An evasion is a WHOLE-value match. "unknown ordering in the fixture map"
#      is a real root cause; rejecting it teaches padding, not investigating.
#   4. I7 holds independently of I2/I3. "Evidence first" is the principle most
#      easily satisfied on paper — a diagnosis with no reproduction behind it is
#      exactly the shape a plausible-sounding guess takes.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
IGUARD="${INVESTIGATION_GUARD:-$ROOT/scripts/investigation-guard.sh}"

run_guard() {
  OUTPUT=$(bash "$IGUARD" "$@" 2>&1)
  STATUS=$?
}

# mk <name> <content> — writes an iteration log, sets LOG to its path.
mk() {
  printf '%s\n' "$2" > "$TEST_TMP/$1"
  LOG="$TEST_TMP/$1"
}

PASSING_FIX=$'TDD FIX - p1 - Iteration 2\n\nFix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: parse_window() truncates on a 0-length span because the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span would also truncate if the cause were the loop bound; it does not\n'

# --- usage and error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2 — zero logs is not a pass"
  run_guard
  expect_exit 2
  expect_out "usage"

t "usage: a flag exits 2 — the gate has no override"
  run_guard --skip-investigation
  expect_exit 2
  expect_out "no override flags"

t "usage: a missing log exits 2 rather than being skipped"
  run_guard "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "log not found"

# --- I1 fix-declared --------------------------------------------------------

t "I1: a log with no 'Fix Applied' line fails"
  mk "i1-absent.md" $'TDD FIX - p1 - Iteration 1\nRun: FAIL (3 passed, 1 failed)\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I1 fix-declared"

t "I1: two 'Fix Applied' lines fail — the guard reads the first and would miss the second"
  mk "i1-dup.md" $'Fix Applied: no\nFix Applied: yes\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "expected exactly 1"

t "I1: a value other than yes/no fails"
  mk "i1-maybe.md" $'Fix Applied: partially\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "expected yes or no"

t "I1: a malformed log is reported once, not cascaded into I2/I3 as well"
  mk "i1-once.md" $'Fix Applied: partially\n'
  run_guard "$LOG"
  expect_no_out "I2 root-cause"
  expect_no_out "I3 falsifiable"

# --- I2 / I3 presence -------------------------------------------------------

t "a complete fix record passes"
  mk "good.md" "$PASSING_FIX"
  run_guard "$LOG"
  expect_exit 0
  expect_out "PASS"

t "I2: a fix with no Root Cause fails"
  mk "i2.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nFalsifying Observation: the 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I2 root-cause"

t "I3: a fix with no Falsifying Observation fails"
  mk "i3.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the guard clause tests > rather than >=\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I3 falsifiable"

t "I2: a present-but-blank Root Cause is the same finding as an absent one"
  mk "i2-blank.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause:\nFalsifying Observation: the 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I2 root-cause"

t "bold markdown labels are read — the log template writes them emphasised"
  mk "bold.md" $'**Fix Applied**: yes\n**Reproduction**: npx vitest run src/window.test.ts\n**Root Cause**: off-by-one in the window guard\n**Falsifying Observation**: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 0

# --- I4 not-evasive ---------------------------------------------------------

t "I4: 'N/A' as a root cause fails"
  mk "i4-na.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: N/A\nFalsifying Observation: the 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I4 not-evasive"

t "I4: 'see log' as a falsifying observation fails"
  mk "i4-see.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: off-by-one in the window guard\nFalsifying Observation: see log\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I4 not-evasive"

t "I4: a real cause ENDING in an evasion word passes — both anchors are load-bearing"
  mk "i4-tail.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the retry timeout is set to -1, which the config loader reads as none\nFalsifying Observation: setting it to 30 makes the failure disappear\n'
  run_guard "$LOG"
  expect_exit 0

t "I4: an evasion is a whole-value match, so a real cause starting with 'unknown' passes"
  mk "i4-real.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: unknown ordering in the fixture map lets the second insert win\nFalsifying Observation: sorting the fixture keys makes the failure disappear\n'
  run_guard "$LOG"
  expect_exit 0

# --- I7 reproduced ----------------------------------------------------------

t "I7: a fix with a root cause but no Reproduction fails — evidence first"
  mk "i7.md" $'Fix Applied: yes\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I7 reproduced"

t "I7: a present-but-blank Reproduction is the same finding as an absent one"
  mk "i7-blank.md" $'Fix Applied: yes\nReproduction:\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I7 reproduced"

t "I4: an evasive Reproduction fails — 'see log' is not a command"
  mk "i7-evasive.md" $'Fix Applied: yes\nReproduction: see log\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "names no command"

t "I7 is independent of I2/I3 — a record can satisfy those and still miss this"
  mk "i7-only.md" $'Fix Applied: yes\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_no_out "I2 root-cause"
  expect_no_out "I3 falsifiable"

# --- I5 omitted-when-no -----------------------------------------------------

t "a no-fix log with neither field passes — the final passing run"
  mk "i5-clean.md" $'TDD FIX - p1 - Iteration 3\nRun: PASS (4 passed, 0 failed)\nFix Applied: no\n'
  run_guard "$LOG"
  expect_exit 0

t "I5: a no-fix log carrying 'Root Cause: N/A' fails — omit the field, do not fill it"
  mk "i5-na.md" $'Fix Applied: no\nRoot Cause: N/A\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I5 omitted-when-no"

t "I5: a no-fix log carrying a real Root Cause fails too — a fix logged as a non-fix"
  mk "i5-real.md" $'Fix Applied: no\nFalsifying Observation: the 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I5 omitted-when-no"

t "I5: Reproduction is covered too — all four fields are omitted, not just the two"
  mk "i5-repro.md" $'Fix Applied: no\nReproduction: npx vitest run src/window.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "carries 'Reproduction:'"

# --- I6 eliminated-shape ----------------------------------------------------

t "I6: an eliminated hypothesis naming its observation passes"
  mk "i6-good.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\nHypotheses Eliminated:\n- the loop bound is off -> a 1-element span truncates too, and it does not\n- the fixture is stale -> regenerating it reproduces the failure\n'
  run_guard "$LOG"
  expect_exit 0

t "I6: a bare patch description with no eliminating observation fails"
  mk "i6-bad.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\nHypotheses Eliminated:\n- tried widening the buffer\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "I6 eliminated-shape"

t "I6: the unicode arrow the log template uses is accepted"
  mk "i6-uni.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\nHypotheses Eliminated:\n- the loop bound is off → a 1-element span truncates too, and it does not\n'
  run_guard "$LOG"
  expect_exit 0

t "I6: the list ends at a blank line — a later bullet is not judged as a hypothesis"
  mk "i6-scope.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\nHypotheses Eliminated:\n- the loop bound is off -> a 1-element span truncates too\n\nFiles Modified:\n- src/window.ts\n'
  run_guard "$LOG"
  expect_exit 0

t "I6: the list ends at the next label too"
  mk "i6-label.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nHypotheses Eliminated:\n- the loop bound is off -> a 1-element span truncates too\nRoot Cause: the guard clause tests > rather than >=\nFalsifying Observation: a 1-element span does not truncate\n'
  run_guard "$LOG"
  expect_exit 0

# --- multiple logs ----------------------------------------------------------

t "every log is checked, not just the first"
  mk "multi-ok.md" "$PASSING_FIX"; OK="$LOG"
  mk "multi-bad.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: off-by-one\n'
  run_guard "$OK" "$LOG"
  expect_exit 1
  expect_out "I3 falsifiable"

t "the failure names the offending log, so a 5-iteration loop is navigable"
  mk "multi-ok2.md" "$PASSING_FIX"; OK="$LOG"
  mk "loop-7-iter-4.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: off-by-one\n'
  run_guard "$OK" "$LOG"
  expect_out "loop-7-iter-4.md"

t "a clean multi-log loop passes and says how many it read"
  mk "m1.md" "$PASSING_FIX"; A="$LOG"
  mk "m2.md" $'Fix Applied: no\n'
  run_guard "$A" "$LOG"
  expect_exit 0

# --- I8 same-failure ---------------------------------------------------------

t "I8: the identical Reproduction failing again right after a claimed fix fails"
  mk "loop-3-iter-1.md" "$PASSING_FIX"; ONE="$LOG"
  mk "loop-3-iter-2.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: a different guess this time\nFalsifying Observation: checked the loop bound instead\n'
  run_guard "$ONE" "$LOG"
  expect_exit 1
  expect_out "I8 same-failure"
  expect_out "escalate, do not retry"

t "I8 names the second log — the one that proves the first fix did not hold"
  mk "loop-9-iter-1.md" "$PASSING_FIX"; ONE="$LOG"
  mk "loop-9-iter-2.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: still guessing\nFalsifying Observation: none that held\n'
  run_guard "$ONE" "$LOG"
  expect_out "loop-9-iter-2.md"

t "I8: a DIFFERENT failure on the next iteration is not a same-failure violation"
  mk "loop-4-iter-1.md" "$PASSING_FIX"; ONE="$LOG"
  mk "loop-4-iter-2.md" $'Fix Applied: yes\nReproduction: npx vitest run src/other.test.ts -t "a different case"\nRoot Cause: unrelated regression the first fix introduced\nFalsifying Observation: reverting the first fix alone clears this one\n'
  run_guard "$ONE" "$LOG"
  expect_exit 0
  expect_no_out "I8"

t "I8: a passing run right after a fix is not a violation — Reproduction is omitted on Fix Applied: no"
  mk "loop-5-iter-1.md" "$PASSING_FIX"; ONE="$LOG"
  mk "loop-5-iter-2.md" $'Fix Applied: no\n'
  run_guard "$ONE" "$LOG"
  expect_exit 0
  expect_no_out "I8"

t "I8: two logs from DIFFERENT loops with the same Reproduction do not cross-contaminate"
  mk "loop-1-iter-1.md" "$PASSING_FIX"; A="$LOG"
  mk "loop-2-iter-1.md" "$PASSING_FIX"; B="$LOG"
  run_guard "$A" "$B"
  expect_exit 0
  expect_no_out "I8"

t "I8: log order on the command line does not matter — grouped and sorted by iteration"
  mk "loop-6-iter-2.md" $'Fix Applied: yes\nReproduction: npx vitest run src/window.test.ts -t "0-length span"\nRoot Cause: still guessing\nFalsifying Observation: none that held\n'; TWO="$LOG"
  mk "loop-6-iter-1.md" "$PASSING_FIX"; ONE="$LOG"
  run_guard "$TWO" "$ONE"
  expect_exit 1
  expect_out "I8 same-failure"

t "I8: a log whose filename carries no -iter-<N>.md is not judged by I8 at all"
  mk "no-iteration-suffix.md" "$PASSING_FIX"
  run_guard "$LOG"
  expect_exit 0
  expect_no_out "I8"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-72: '**Fix Applied:** no' (bold closed after the colon) is a valid declaration"
  printf '**Fix Applied:** no\n' > "$TEST_TMP/b72a-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/b72a-iter-1.md"
  expect_exit 0

t "BUG-72: a full bold-after-colon record with a fix passes I1-I7"
  printf '**Fix Applied:** yes\n**Reproduction:** npm test -- auth\n**Root Cause:** token clock skew\n**Falsifying Observation:** passes with skew 0\n' > "$TEST_TMP/b72b-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/b72b-iter-1.md"
  expect_exit 0

t "BUG-72 control: '**Fix Applied:** maybe' is still rejected"
  printf '**Fix Applied:** maybe\n' > "$TEST_TMP/b72c-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/b72c-iter-1.md"
  expect_exit 1
  expect_out "Fix Applied: maybe"

t "BUG-72 control: '**Root Cause:** N/A' on an applied fix is still evasive"
  printf '**Fix Applied:** yes\n**Reproduction:** npm test\n**Root Cause:** N/A\n**Falsifying Observation:** x fails\n' > "$TEST_TMP/b72d-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/b72d-iter-1.md"
  expect_exit 1
  expect_out "I4"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-09, one read per log ------

t "ENH-09: a CRLF log parses exactly like an LF one"
  printf 'Fix Applied: yes\r\nReproduction: npm test\r\nRoot Cause: skew\r\nFalsifying Observation: passes at 0\r\n' > "$TEST_TMP/e09a-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/e09a-iter-1.md"
  expect_exit 0

t "ENH-09: only the FIRST value of a repeated label counts, as the sed|head pipeline did"
  printf 'Fix Applied: yes\nReproduction: npm test\nRoot Cause: N/A\nRoot Cause: the real one\nFalsifying Observation: x\n' > "$TEST_TMP/e09b-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/e09b-iter-1.md"
  expect_exit 1
  expect_out "I4 not-evasive"

t "ENH-09: a tab inside a hypothesis entry survives intact"
  printf 'Fix Applied: no\nHypotheses Eliminated:\n- a\tb\n' > "$TEST_TMP/e09c-iter-1.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/e09c-iter-1.md"
  expect_exit 1
  expect_out "$(printf "entry 'a\tb' names no eliminating observation")"

t "ENH-09: I8 still pairs iterations of the same loop across a log that fails I1"
  printf 'Fix Applied: yes\nReproduction: pytest -k x\nRoot Cause: c\nFalsifying Observation: o\n' > "$TEST_TMP/e09d-iter-1.md"
  printf 'Fix Applied: maybe\nReproduction: pytest -k x\n' > "$TEST_TMP/e09d-iter-2.md"
  run_cmd bash "$ROOT/scripts/investigation-guard.sh" "$TEST_TMP/e09d-iter-1.md" "$TEST_TMP/e09d-iter-2.md"
  expect_out "I1 fix-declared"
  expect_out "I8 same-failure: $TEST_TMP/e09d-iter-2.md"

# --- I9 ceiling (ROADMAP.md Phase 97) ---------------------------------------
#
# Each fix loop has a ceiling on applied fixes: per phase, 2 in Step 7 (integration,
# which opens with the affected-test run) and 2 in Step 8 (review). Until v16.3.4 a
# batch-<id> loop at build Step 6 had its own ceiling of 3; that loop and its agent are
# gone, and a red affected-test run now re-enters the TDD agent with a Step 7 Trigger
# (context/build-steps/step7-integration-verification.md Step 7.0). The workflow ledger
# used to carry these as loop budgets, counted from entries the orchestrator wrote
# about itself. The iteration logs are written per fix and already gated here, so
# the count comes from them.

# fixlog <file> <reproduction> [trigger] — one applied fix, distinct per call.
fixlog() {
  {
    [ -n "${3:-}" ] && printf 'Trigger: %s\n' "$3"
    printf 'Fix Applied: yes\nReproduction: %s\nRoot Cause: cause of %s\nFalsifying Observation: checked %s\n' "$2" "$2" "$2"
  } > "$TEST_TMP/$1"
}

t "I9: a no-fix iteration (a passing run) does not count against the ceiling"
  fixlog tdd-n1-iter-1.md "npm test a" "Step 7 affected tests"
  fixlog tdd-n1-iter-2.md "npm test b" "Step 7 regression"
  printf 'Trigger: Step 7 regression\nFix Applied: no\n' > "$TEST_TMP/tdd-n1-iter-3.md"
  run_guard "$TEST_TMP"/tdd-n1-iter-*.md
  expect_exit 0

t "I9: two phases are counted apart"
  for p in pa pb; do
    fixlog "tdd-$p-iter-1.md" "npm test $p 1" "Step 7 regression"
    fixlog "tdd-$p-iter-2.md" "npm test $p 2" "Step 7 build"
  done
  run_guard "$TEST_TMP"/tdd-pa-iter-*.md "$TEST_TMP"/tdd-pb-iter-*.md
  expect_exit 0

t "I9: a red affected-test run's fix is a Step 7 fix — with one more Step 7 fix it is at the ceiling, and passes"
  fixlog tdd-af1-iter-1.md "npm test -- related src/a.ts" "Step 7 affected tests"
  fixlog tdd-af1-iter-2.md "npm run build" "Step 7 build"
  run_guard "$TEST_TMP"/tdd-af1-iter-*.md
  expect_exit 0

t "I9: an affected-test fix counts against Step 7's ceiling of 2 — a third Step 7 fix fails"
  fixlog tdd-af2-iter-1.md "npm test -- related src/a.ts" "Step 7 affected tests"
  fixlog tdd-af2-iter-2.md "npm test b" "Step 7 regression"
  fixlog tdd-af2-iter-3.md "npm run lint" "Step 7 lint"
  run_guard "$TEST_TMP"/tdd-af2-iter-*.md
  expect_exit 1
  expect_out "I9 ceiling: tdd-af2 (Step 7) applied 3 fixes, over its ceiling of 2"

t "I9: two affected-test fixes alone fill Step 7's ceiling — a third fails"
  for n in 1 2 3; do fixlog "tdd-af3-iter-$n.md" "npm test -- related src/a$n.ts" "Step 7 affected tests"; done
  run_guard "$TEST_TMP"/tdd-af3-iter-*.md
  expect_exit 1
  expect_out "tdd-af3 (Step 7)"

t "I9: two Step 7 fixes and two Step 8 fixes in one phase pass — separate loops"
  fixlog tdd-p1-iter-1.md "npm test a" "Step 7 regression"
  fixlog tdd-p1-iter-2.md "npm run build" "Step 7 build"
  fixlog tdd-p1-iter-3.md "npm test c" "Step 8 review finding"
  fixlog tdd-p1-iter-4.md "npm test d" "Step 8 review finding"
  run_guard "$TEST_TMP"/tdd-p1-iter-*.md
  expect_exit 0

t "I9: a third Step 7 fix in one phase fails — test, build and lint share one ceiling"
  fixlog tdd-p2-iter-1.md "npm test a" "Step 7 regression"
  fixlog tdd-p2-iter-2.md "npm run build" "Step 7 build"
  fixlog tdd-p2-iter-3.md "npm run lint" "Step 7 lint"
  run_guard "$TEST_TMP"/tdd-p2-iter-*.md
  expect_exit 1
  expect_out "I9 ceiling"
  expect_out "Step 7"

t "I9: a third Step 8 fix in one phase fails"
  fixlog tdd-p3-iter-1.md "npm test a" "Step 8 review finding"
  fixlog tdd-p3-iter-2.md "npm test b" "Step 8 review finding"
  fixlog tdd-p3-iter-3.md "npm test c" "Step 8 review finding"
  run_guard "$TEST_TMP"/tdd-p3-iter-*.md
  expect_exit 1
  expect_out "Step 8"

t "I9: a TDD fix log that names no Step 7 or Step 8 trigger fails — its ceiling cannot be told"
  fixlog tdd-p4-iter-1.md "npm test a"
  run_guard "$TEST_TMP/tdd-p4-iter-1.md"
  expect_exit 1
  expect_out "I9 ceiling"
  expect_out "Trigger"

t "I9: a CI repair loop may apply three fixes (one per attempt, three attempts per PR)"
  fixlog tdd-ci-repair-x-iter-1.md "npm test a" "CI repair tests"
  fixlog tdd-ci-repair-x-iter-2.md "npm test b" "CI repair tests"
  fixlog tdd-ci-repair-x-iter-3.md "npm test c" "CI repair lint"
  run_guard "$TEST_TMP"/tdd-ci-repair-x-iter-*.md
  expect_exit 0

t "I9: a fourth CI repair fix fails, over its ceiling of 3, and says to go to a human"
  fixlog tdd-ci-repair-x-iter-4.md "npm test d" "CI repair tests"
  run_guard "$TEST_TMP"/tdd-ci-repair-x-iter-*.md
  expect_exit 1
  expect_out "I9 ceiling: tdd-ci-repair-x (CI repair) applied 4 fixes, over its ceiling of 3 — escalate to a human"

t "I9: CI repair fixes and Step 7 fixes of one slug are counted apart"
  fixlog tdd-mix-iter-1.md "npm test a" "Step 7 regression"
  fixlog tdd-mix-iter-2.md "npm test b" "Step 7 regression"
  fixlog tdd-mix-iter-3.md "npm test c" "CI repair tests"
  run_guard "$TEST_TMP"/tdd-mix-iter-*.md
  expect_exit 0

t "I9: a bold Trigger label reads the same"
  printf '**Trigger:** Step 7 regression\n**Fix Applied:** yes\n**Reproduction:** npm test\n**Root Cause:** skew\n**Falsifying Observation:** passes at 0\n' > "$TEST_TMP/tdd-p5-iter-1.md"
  run_guard "$TEST_TMP/tdd-p5-iter-1.md"
  expect_exit 0

t "I9: a log not named tdd- has no ceiling here"
  for n in 1 2 3 4 5; do fixlog "adhoc-iter-$n.md" "make t$n"; done
  run_guard "$TEST_TMP"/adhoc-iter-*.md
  expect_exit 0

t "I9: a batch- log left by a build from before v16.3.4 has no ceiling now; I1-I8 still read it"
  for n in 1 2 3 4; do fixlog "batch-old-iter-$n.md" "pytest -k t$n"; done
  run_guard "$TEST_TMP"/batch-old-iter-*.md
  expect_exit 0
  expect_no_out "I9"
  printf 'Fix Applied: yes\nReproduction: pytest -k t5\n' > "$TEST_TMP/batch-old-iter-5.md"
  run_guard "$TEST_TMP"/batch-old-iter-*.md
  expect_exit 1
  expect_out "I2 root-cause"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-11  investigation-guard.sh:185
#
# The I8 sort key is built with `printf '%05d' "$n"`, and bash's printf reads a
# zero-padded argument as octal -- so iteration 08 and 09 are rejected as
# "invalid octal number", collapse to 0, and sort BEFORE every earlier
# iteration. I8 then names the wrong log as the offender, which is the one
# thing the operator acts on: it says escalate at iteration 7 when iteration 8
# is what re-broke.
# ---------------------------------------------------------------------------

write_iter_log() { # write_iter_log <path> <repro>
  printf 'Fix Applied: yes\nRoot Cause: a stale cache entry\nFalsifying Observation: the cache key differs\nReproduction: %s\n' \
    "$2" > "$1"
}

t "BUG-11: I8 names the later iteration, not the earlier one, and logs no printf error"
  mkdir -p "$TEST_TMP/iter"
  write_iter_log "$TEST_TMP/iter/loop-iter-07.md" "pytest -k alpha"
  write_iter_log "$TEST_TMP/iter/loop-iter-08.md" "pytest -k alpha"
  run_cmd bash "$INVESTIGATION_GUARD" \
    "$TEST_TMP/iter/loop-iter-07.md" "$TEST_TMP/iter/loop-iter-08.md"
  expect_exit 1
  expect_out "loop-iter-08.md reproduces the identical failure"
  expect_no_out "invalid octal number"

t "BUG-11 control: unpadded iteration numbers name the later log correctly"
  mkdir -p "$TEST_TMP/iter2"
  write_iter_log "$TEST_TMP/iter2/loop-iter-7.md" "pytest -k alpha"
  write_iter_log "$TEST_TMP/iter2/loop-iter-8.md" "pytest -k alpha"
  run_cmd bash "$INVESTIGATION_GUARD" \
    "$TEST_TMP/iter2/loop-iter-7.md" "$TEST_TMP/iter2/loop-iter-8.md"
  expect_out "loop-iter-8.md reproduces the identical failure"

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the gate as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it.

IVG="$IGUARD"

# ---------------------------------------------------------------------------
# BUG-115  scripts/investigation-guard.sh:157 (EVASIVE_RE)
#
# I4 matches a placeholder only as the WHOLE value, `^(n/?a|none|unknown|tbd|...)$`.
# The same placeholder with a trailing full stop -- `Root Cause: N/A.`,
# `Falsifying Observation: TBD.` -- is not matched, so a fix with no recorded
# cause passes I2-I4. Trailing punctuation (and surrounding `**`/backticks)
# should be stripped before the whole-value test.
# ---------------------------------------------------------------------------

# ivlog <name> <root-cause> -- a Step 7 fix log with every field filled except as given.
ivlog() {
  local f="$TEST_TMP/$1"
  printf 'Trigger: Step 7 affected tests\nFix Applied: yes\nReproduction: bash tests/run.sh greet\nRoot Cause: %s\nFalsifying Observation: the fixture path was absolute in the failing run\nFix: made it relative\n' "$2" > "$f"
  printf '%s' "$f"
}

t "BUG-115: 'Root Cause: N/A.' fails I4"
  run_cmd bash "$IVG" "$(ivlog tdd-p1-iter-1.md 'N/A.')"
  expect_exit 1
  expect_out "I4"

t "BUG-115: 'Root Cause: TBD.' fails I4"
  run_cmd bash "$IVG" "$(ivlog tdd-p2-iter-1.md 'TBD.')"
  expect_exit 1
  expect_out "I4"

t "BUG-115 control: 'Root Cause: N/A' fails I4"
  run_cmd bash "$IVG" "$(ivlog tdd-p3-iter-1.md 'N/A')"
  expect_exit 1
  expect_out "I4"

t "BUG-115 control: a real root cause that ends in a full stop passes"
  run_cmd bash "$IVG" "$(ivlog tdd-p4-iter-1.md 'the fixture resolved paths against the wrong cwd.')"
  expect_exit 0

# --- the failure log: scripts/sparkle-findings.sh reads what a failing run records ----------

t "a failing run appends its rule ids to the check-failure log, under the branch's task slug"
  R=$(mk_repo); git -C "$R" checkout -q -b fix/demo
  mkdir -p "$R/.sparkle/.test-logs"; printf 'TDD FIX - p1 - Iteration 1\nRun: FAIL\n' > "$R/.sparkle/.test-logs/loop-iter-1.md"
  run_guard "$R/.sparkle/.test-logs/loop-iter-1.md"
  expect_exit 1
  run_cmd cat "$R/.git/sparkle-check-failures.log"
  expect_out "investigation-guard	demo	I1"

t "a passing run writes no check-failure log"
  R=$(mk_repo); git -C "$R" checkout -q -b fix/demo
  mkdir -p "$R/.sparkle/.test-logs"; printf '%s' "$PASSING_FIX" > "$R/.sparkle/.test-logs/loop-iter-1.md"
  run_guard "$R/.sparkle/.test-logs/loop-iter-1.md"
  expect_exit 0
  [ ! -e "$R/.git/sparkle-check-failures.log" ] && _ok || _no "log" "a pass wrote sparkle-check-failures.log"
