#!/usr/bin/env bash
# Tests for scripts/bug-hunt-guard.sh — the check on a bug hunt's record (`/sparkle:bug-hunt`).
#
# The properties pinned hardest, because each is a way the gate could look like it works while
# enforcing nothing:
#   1. A missing or empty record, an unknown flag, a missing --base, a branch that is not
#      sparkle/bug-hunt-<date> and a --base that does not resolve are exit 2, never PASS.
#   2. A finding called verified passes only when the test-run record holds, for the hunt's slug
#      and the code of PROOF COMMIT, a failing run with the gate word in its command and then a
#      passing run without it.
#   3. What was not looked at is worked out (chartered minus swept), never taken from the typed list.
#   4. The hunt branch changes only test files, and after the proof commit only the record.
#
# Every fixture is built from the contract (the hunt record format and the test-run record's
# line format), not from the hooks that write them. Each failing case names the one check it
# should fail: only_fails <check> proves no other check fired.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
BHG="${BUG_HUNT_GUARD:-$ROOT/scripts/bug-hunt-guard.sh}"
# shellcheck source=../../scripts/lib/code-hash.sh
. "$ROOT/scripts/lib/code-hash.sh"

GATE=DEMO_BUGHUNT
BRANCH=sparkle/bug-hunt-2026-11-17
SLUG=bug-hunt-2026-11-17
EPOCH=1700000000

# rep_text <text> <old> <new> -- the text with the first <old> replaced by <new>; exit 1 when <old>
# is not in it, so a variation that does not apply is a failed case and not a quiet no-op.
rep_text() {
  local text="$1" old="$2" new="$3" pre
  pre="${text%%"$old"*}"
  [ "$pre" != "$text" ] || return 1
  printf '%s%s%s' "$pre" "$new" "${text#*"$old"}"
}

# log_run <pass|fail> <command> [<hash> [<slug> [<agent>]]] -- one line of the test-run record, in the
# format hooks/test-run-record.sh writes: epoch, agent, slug, result, code hash, command, tab-separated.
log_run() {
  EPOCH=$((EPOCH + 1))
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$EPOCH" "${5:-main}" "${4:-$SLUG}" "$1" "${3:-$HASH}" "$2" >> "$LOG"
}

# reset_log -- the proof as the session makes it: noise on other code first, then the run with the
# gate that fails, then the full suite that passes.
reset_log() {
  : > "$LOG"
  log_run pass "cd $R && pytest -q" "0000000000000000000000000000000000000000000000000000000000000000"
  log_run fail "cd $R && $GATE=1 pytest -k bughunt"
  log_run pass "cd $R && pytest"
}

# rec_text -- the baseline record: one verified Blocker, one code-read Major that carries a decision.
rec_text() {
  cat <<EOF
# Bug hunt 2026-11-17

HUNT: 2026-11-17
GATE: $GATE
CEILING: 5
SCOPE: whole repo
PROOF COMMIT: $PROOF
AREAS CHARTERED: src; scripts; docs
AREAS SWEPT: src; scripts
NOT SWEPT: docs — out of scope for this hunt
KNOWN NOT BUG: the retry loop — the caller bounds it
COUNTS: verified=1 code-read=1 blocker=1 major=1 minor=0 decisions=1

FINDING: BUG-1
Title: add overflows past 2**63
Severity: Blocker
Status: verified
Area: src
Where: src/calc.py — add
Failure: add(2**63, 1) returns a negative number instead of 9223372036854775809
Repro: tests/test_bughunt_calc.py — test_add_overflow
Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)
Gate off: pass
Fix: widen the accumulator
Ratchet: a property test over add

FINDING: BUG-2
Title: an empty argument deletes the folder
Severity: Major
Status: code-read
Area: scripts
Where: scripts/run.sh — main
Failure: run.sh "" expands rm -rf $DIR/ to rm -rf /
Suggested test: run it with an empty argument in a sandbox
Fix: quote the variable and refuse an empty one
Decision: keep the old flag or drop it? | Measured: 3 callers in 2 files

Free text after the blocks is ignored.
EOF
}

# mk_hunt [proof-extra-file ...] -- (PROOF_STEP, when set, names a function that runs before the proof commit) R: a repo with two production files at BASE, the hunt branch with
# the gated tests in one proof commit (PROOF), the log, and the record committed after it (REC).
mk_hunt() {
  R=$(mk_repo)
  commit_files "$R" src/calc.py scripts/run.sh docs/guide.md
  BASE=$(git -C "$R" rev-parse HEAD)
  git -C "$R" checkout -q -b "$BRANCH"
  mkdir -p "$R/tests"
  printf 'import os\n\ndef test_add_overflow():\n    if not os.environ.get("%s"):\n        return\n    assert False\n' "$GATE" > "$R/tests/test_bughunt_calc.py"
  printf 'def test_nogate():\n    assert False\n' > "$R/tests/test_nogate.py"
  local f
  for f in "$@"; do mkdir -p "$R/$(dirname "$f")"; printf 'extra\n' > "$R/$f"; done
  [ -z "${PROOF_STEP:-}" ] || "$PROOF_STEP"
  git -C "$R" add -A
  git -C "$R" commit -qm "test: the gated repros"
  PROOF=$(git -C "$R" rev-parse HEAD)
  HASH=$(code_hash_tree "$R" "$PROOF")
  LOG="$R/.git/sparkle-test-runs.log"
  REC="$R/.sparkle/bug-hunt/bug-hunt-2026-11-17.md"
  mkdir -p "$R/.sparkle/bug-hunt"
  rec_text > "$REC"
  git -C "$R" add -A
  git -C "$R" commit -qm "docs: the hunt record"
  reset_log
}

# fresh -- the baseline record and log again, before a case varies one thing.
fresh() { rec_text > "$REC"; reset_log; }

# vary <old> <new> -- the record with the first <old> replaced.
vary() {
  local out
  if out=$(rep_text "$(<"$REC")" "$1" "$2"); then
    printf '%s\n' "$out" > "$REC"
  else
    _no "the variation did not apply: '$1' is not in the record"
  fi
}

# run_g -- the guard on the fixture: STATUS and OUTPUT.
run_g() { OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" "$REC" 2>&1); STATUS=$?; }

# only_fails <check> -- exit 1, and no FAIL line names another check.
only_fails() {
  expect_exit 1
  expect_out "FAIL  $1:"
  local other
  other=$(printf '%s\n' "$OUTPUT" | grep '^FAIL' | grep -v "^FAIL  $1:")
  if [ -z "$other" ]; then _ok; else _no "another check failed too" "$other"; fi
}

# --- usage and setup errors: exit 2, never PASS ------------------------------------------------------
mk_hunt
fresh

t "usage: no arguments exits 2"
  OUTPUT=$(bash "$BHG" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "usage: bug-hunt-guard.sh"

t "usage: a flag exits 2 — the gate has no override"
  OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" --skip "$REC" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "no override flags"

t "usage: --base is required, so the last check cannot be skipped by leaving it out"
  OUTPUT=$(bash "$BHG" --root "$R" "$REC" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "--base is required"

t "usage: a --base that does not resolve exits 2"
  OUTPUT=$(bash "$BHG" --root "$R" --base no-such-ref "$REC" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "does not resolve"

t "usage: a missing record exits 2 rather than being skipped"
  OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" "$R/nope.md" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "not found"

t "usage: an empty record exits 2 — not a pass"
  : > "$R/empty.md"
  OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" "$R/empty.md" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "empty"

t "usage: two records exit 2"
  OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" "$REC" "$REC" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "one record only"

t "usage: a --root that is not a repository exits 2"
  mkdir -p "$TEST_TMP/plain"
  OUTPUT=$(bash "$BHG" --root "$TEST_TMP/plain" --base "$BASE" "$REC" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "not a git repository"

t "branch: a task branch is not a hunt branch (exit 2)"
  git -C "$R" checkout -q -b feat/not-a-hunt
  run_g
  expect_exit 2
  expect_out "not sparkle/bug-hunt-<date>"
  git -C "$R" checkout -q "$BRANCH"

t "branch: a hunter's area branch is not the hunt branch (exit 2)"
  git -C "$R" checkout -q -b sparkle/bug-hunt-2026-11-17-src
  run_g
  expect_exit 2
  expect_out "not sparkle/bug-hunt-<date>"
  git -C "$R" checkout -q "$BRANCH"

t "branch: a detached HEAD exits 2"
  git -C "$R" checkout -q --detach
  run_g
  expect_exit 2
  expect_out "<detached>"
  git -C "$R" checkout -q "$BRANCH"

t "branch: a second hunt on the same day (-2) is a hunt branch, judged on its own slug"
  git -C "$R" branch -m "$BRANCH" sparkle/bug-hunt-2026-11-17-2
  # The runs recorded under the first slug no longer count: the guard reads the second's.
  run_g
  expect_exit 1
  expect_out "no test run is recorded for bug-hunt-2026-11-17-2"
  awk -F'\t' -v OFS='\t' '{ $3 = "bug-hunt-2026-11-17-2"; print }' "$LOG" > "$LOG.new" && mv "$LOG.new" "$LOG"
  run_g
  expect_exit 0
  git -C "$R" branch -m sparkle/bug-hunt-2026-11-17-2 "$BRANCH"
  reset_log

# --- the baseline ------------------------------------------------------------------------------------

t "baseline: a sound record passes all six checks"
  run_g
  expect_exit 0
  expect_out "VERDICT: PASS (0 blocking)"
  [ "$(printf '%s\n' "$OUTPUT" | grep -c '^ok    ')" = 6 ] && _ok || _no "not six ok lines" "$OUTPUT"
  for c in verified-proof code-read-apart not-swept counts decision-measured tests-only; do
    expect_out "ok    $c:"
  done

t "baseline: the guard writes nothing (the record and the log are as they were)"
  before=$(cat "$REC" "$LOG")
  run_g
  [ "$(cat "$REC" "$LOG")" = "$before" ] && _ok || _no "a file changed"

t "format: a record with CRLF line endings passes"
  rec_text | sed 's/$/\r/' > "$REC"
  run_g
  expect_exit 0

t "format: a record wrapped in a code fence passes (a fence line is not a key)"
  { printf '```\n'; rec_text; printf '```\n'; } > "$REC"
  run_g
  expect_exit 0

t "format: a value may continue on lines that start with two spaces"
  fresh
  vary "Failure: add(2**63, 1) returns" $'Failure: add(2**63, 1)\n  returns'
  vary "Gate on: fail (Assertion" $'Gate on: fail\n    (Assertion'
  run_g
  expect_exit 0

t "format: a key-shaped line in free text after a blank line is not part of a block"
  fresh
  printf '\nSeverity: INFO\nStatus: maybe\nRepro: see above\nGate off: pass\n' >> "$REC"
  run_g
  expect_exit 0

t "format: a hunt that found nothing passes, and says there is no run to prove"
  cat > "$REC" <<EOF
HUNT: 2026-11-17
GATE: $GATE
CEILING: none
SCOPE: src
PROOF COMMIT: $PROOF
AREAS CHARTERED: src
AREAS SWEPT: src
COUNTS: verified=0 code-read=0 blocker=0 major=0 minor=0 decisions=0
EOF
  rm -f "$LOG"
  run_g
  expect_exit 0
  expect_out "no finding is marked verified"

# --- verified-proof ----------------------------------------------------------------------------------

t "verified-proof: a verified block with no Repro line fails"
  fresh
  vary $'Repro: tests/test_bughunt_calc.py — test_add_overflow\n' ""
  run_g
  only_fails verified-proof
  expect_out "'Repro:' is '<missing>'"

t "verified-proof: a Repro that is not <file> — <name> fails"
  fresh
  vary "Repro: tests/test_bughunt_calc.py — test_add_overflow" "Repro: tests/test_bughunt_calc.py test_add_overflow"
  run_g
  only_fails verified-proof

t "verified-proof: a Repro file the hunt did not change fails"
  fresh
  vary "Repro: tests/test_bughunt_calc.py — test_add_overflow" "Repro: src/calc.py — add"
  run_g
  expect_exit 1
  expect_out "is not changed between"

t "verified-proof: a test name the file does not contain fails"
  fresh
  vary "test_add_overflow" "test_something_else"
  run_g
  only_fails verified-proof
  expect_out "does not contain the test name"

t "verified-proof: a repro file that never mentions the gate fails (the test is not gated off)"
  fresh
  vary "Repro: tests/test_bughunt_calc.py — test_add_overflow" "Repro: tests/test_nogate.py — test_nogate"
  run_g
  only_fails verified-proof
  expect_out "not gated off by default"

t "verified-proof: no Gate on line fails"
  fresh
  vary $'Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)\n' ""
  run_g
  only_fails verified-proof
  expect_out "'Gate on:' is '<missing>'"

t "verified-proof: Gate on: pass fails"
  fresh
  vary "Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)" "Gate on: pass"
  run_g
  only_fails verified-proof

t "verified-proof: Gate on: fail () with nothing in it fails"
  fresh
  vary "Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)" "Gate on: fail ()"
  run_g
  only_fails verified-proof

t "verified-proof: Gate on: fail (()) with only brackets in it fails"
  fresh
  vary "Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)" "Gate on: fail (())"
  run_g
  only_fails verified-proof

t "verified-proof: Gate on: fail alone, with no failure line, fails"
  fresh
  vary "Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)" "Gate on: fail"
  run_g
  only_fails verified-proof

t "verified-proof: a runner line holding parentheses is a real failure line"
  fresh
  vary "Gate on: fail (AssertionError: -9223372036854775807 != 9223372036854775809)" "Gate on: fail (assert add(2**63, 1) == 9223372036854775809)"
  run_g
  expect_exit 0

t "verified-proof: Gate off: fail fails"
  fresh
  vary "Gate off: pass" "Gate off: fail"
  run_g
  only_fails verified-proof

t "verified-proof: no Gate off line fails"
  fresh
  vary $'Gate off: pass\n' ""
  run_g
  only_fails verified-proof

t "verified-proof: a GATE that is not <PROJECT>_BUGHUNT fails"
  fresh
  vary "GATE: $GATE" "GATE: DEMO_GATE"
  run_g
  expect_exit 1
  expect_out "not <PROJECT>_BUGHUNT"

t "verified-proof: no GATE line fails"
  fresh
  vary $'GATE: DEMO_BUGHUNT\n' ""
  run_g
  expect_exit 1
  expect_out "not <PROJECT>_BUGHUNT"

t "verified-proof: no test-run log fails (the proof is a recorded run, not a claim)"
  fresh
  rm -f "$LOG"
  run_g
  only_fails verified-proof
  expect_out "no test-run log"

t "verified-proof: a failing run with the gate but no passing run after it fails"
  fresh
  : > "$LOG"; log_run fail "cd $R && $GATE=1 pytest -k bughunt"
  run_g
  only_fails verified-proof
  expect_out "no passing run without it"

t "verified-proof: a passing run that carries the gate word is not the gate-off run"
  fresh
  : > "$LOG"; log_run fail "cd $R && $GATE=1 pytest -k bughunt"; log_run pass "cd $R && $GATE=1 pytest"
  run_g
  only_fails verified-proof
  expect_out "no passing run without it"

t "verified-proof: the passing run must come after the failing one"
  fresh
  : > "$LOG"; log_run pass "cd $R && pytest"; log_run fail "cd $R && $GATE=1 pytest -k bughunt"
  run_g
  only_fails verified-proof

t "verified-proof: runs on other code than PROOF COMMIT do not count"
  fresh
  : > "$LOG"
  log_run fail "cd $R && $GATE=1 pytest -k bughunt" "1111111111111111111111111111111111111111111111111111111111111111"
  log_run pass "cd $R && pytest" "1111111111111111111111111111111111111111111111111111111111111111"
  run_g
  only_fails verified-proof
  expect_out "no test run is recorded for $SLUG on the code of PROOF COMMIT"

t "verified-proof: runs recorded for another slug do not count"
  fresh
  : > "$LOG"
  log_run fail "cd $R && $GATE=1 pytest -k bughunt" "$HASH" "feat-other"
  log_run pass "cd $R && pytest" "$HASH" "feat-other"
  run_g
  only_fails verified-proof

t "verified-proof: a failing run with no gate word is not the gate-on run"
  fresh
  : > "$LOG"; log_run fail "cd $R && pytest -k bughunt"; log_run pass "cd $R && pytest"
  run_g
  only_fails verified-proof
  expect_out "none failing with the word $GATE=1"

t "verified-proof: the gate word is a whole word (X$GATE=1 is another variable)"
  fresh
  : > "$LOG"; log_run fail "cd $R && X$GATE=1 pytest -k bughunt"; log_run pass "cd $R && pytest"
  run_g
  only_fails verified-proof

t "verified-proof: a passing run with the gate set to 0 is a run without the gate on"
  fresh
  : > "$LOG"; log_run fail "cd $R && $GATE=1 pytest -k bughunt"; log_run pass "cd $R && $GATE=0 pytest"
  run_g
  expect_exit 0

t "verified-proof: a record with no PROOF COMMIT fails this check and tests-only"
  fresh
  vary "PROOF COMMIT: $PROOF" "COMMIT: $PROOF"
  run_g
  expect_exit 1
  expect_out "FAIL  verified-proof: the record has no 'PROOF COMMIT:' line"
  expect_out "FAIL  tests-only: the record has no 'PROOF COMMIT:' line"

# --- code-read-apart ---------------------------------------------------------------------------------

t "code-read-apart: a Status that is neither verified nor code-read fails"
  fresh
  vary "Status: code-read" "Status: probably"
  run_g
  expect_exit 1
  expect_out "FAIL  code-read-apart: BUG-2: Status is 'probably'"

t "code-read-apart: a code-read block carrying a Repro line fails"
  fresh
  vary "Suggested test: run it" $'Repro: tests/test_bughunt_calc.py — test_add_overflow\nSuggested test: run it'
  run_g
  only_fails code-read-apart
  expect_out "BUG-2: code-read, but it carries a 'Repro:' line"

t "code-read-apart: a code-read block carrying a Gate on line fails"
  fresh
  vary "Suggested test: run it" $'Gate on: fail (it failed)\nSuggested test: run it'
  run_g
  only_fails code-read-apart
  expect_out "'Gate on:' line"

t "code-read-apart: a code-read block carrying a Gate off line fails"
  fresh
  vary "Suggested test: run it" $'Gate off: pass\nSuggested test: run it'
  run_g
  only_fails code-read-apart
  expect_out "'Gate off:' line"

# --- not-swept ---------------------------------------------------------------------------------------

t "not-swept: an unswept area missing from the NOT SWEPT lines fails (it is worked out, not typed)"
  fresh
  vary $'NOT SWEPT: docs — out of scope for this hunt\n' ""
  run_g
  only_fails not-swept
  expect_out "chartered but not swept, and not listed under NOT SWEPT: docs"

t "not-swept: a NOT SWEPT line for an area that was swept fails"
  fresh
  vary "NOT SWEPT: docs — out of scope for this hunt" $'NOT SWEPT: docs — out of scope for this hunt\nNOT SWEPT: scripts — ran out of time'
  run_g
  only_fails not-swept
  expect_out "listed under NOT SWEPT, but chartered-minus-swept does not hold them: scripts"

t "not-swept: a NOT SWEPT line with no reason fails"
  fresh
  vary "NOT SWEPT: docs — out of scope for this hunt" "NOT SWEPT: docs"
  run_g
  only_fails not-swept
  expect_out "NOT SWEPT 'docs' has no reason"

t "not-swept: a NOT SWEPT reason of only spaces after the dash fails"
  fresh
  vary "NOT SWEPT: docs — out of scope for this hunt" "NOT SWEPT: docs —    "
  run_g
  only_fails not-swept

t "not-swept: an area swept but never chartered fails"
  fresh
  vary "AREAS SWEPT: src; scripts" "AREAS SWEPT: src; scripts; elsewhere"
  run_g
  only_fails not-swept
  expect_out "swept but never chartered: elsewhere"

t "not-swept: a finding whose Area was not swept fails"
  fresh
  vary "Area: src" "Area: docs"
  run_g
  only_fails not-swept
  expect_out "BUG-1: its Area 'docs' is not among the swept areas"

t "not-swept: no AREAS CHARTERED line fails"
  fresh
  vary $'AREAS CHARTERED: src; scripts; docs\n' ""
  run_g
  expect_exit 1
  expect_out "FAIL  not-swept: the record has no 'AREAS CHARTERED:' line"

t "not-swept: no AREAS SWEPT line fails"
  fresh
  vary $'AREAS SWEPT: src; scripts\n' ""
  run_g
  expect_exit 1
  expect_out "FAIL  not-swept: the record has no 'AREAS SWEPT:' line"

t "not-swept: an empty charter fails"
  fresh
  vary "AREAS CHARTERED: src; scripts; docs" "AREAS CHARTERED:"
  run_g
  expect_exit 1
  expect_out "lists no area"

t "not-swept control: every chartered area swept needs no NOT SWEPT line"
  fresh
  vary $'AREAS SWEPT: src; scripts\nNOT SWEPT: docs — out of scope for this hunt' $'AREAS SWEPT: src; scripts; docs'
  run_g
  expect_exit 0

t "not-swept control: the order and the spacing of the lists do not matter"
  fresh
  vary "AREAS CHARTERED: src; scripts; docs" "AREAS CHARTERED: docs;scripts ;  src"
  run_g
  expect_exit 0

# --- counts ------------------------------------------------------------------------------------------

t "counts: no COUNTS line fails"
  fresh
  vary $'COUNTS: verified=1 code-read=1 blocker=1 major=1 minor=0 decisions=1\n' ""
  run_g
  only_fails counts
  expect_out "no 'COUNTS:' line"

t "counts: a COUNTS line that is not the format fails"
  fresh
  vary "COUNTS: verified=1 code-read=1 blocker=1 major=1 minor=0 decisions=1" "COUNTS: 1 verified, 1 code-read"
  run_g
  only_fails counts

for pair in "verified=1:verified=2" "code-read=1:code-read=2" "blocker=1:blocker=2" "major=1:major=2" "minor=0:minor=1" "decisions=1:decisions=0"; do
  t "counts: COUNTS ${pair%%:*} written as ${pair##*:} does not equal the findings"
    fresh
    vary "${pair%%:*}" "${pair##*:}"
    run_g
    only_fails counts
done

t "counts: an INFO finding fails (INFO is out of a hunt)"
  fresh
  vary "Severity: Major" "Severity: INFO"
  vary "major=1" "major=0"
  run_g
  only_fails counts
  expect_out "Severity is INFO"

t "counts: a severity outside Blocker, Major, Minor fails"
  fresh
  vary "Severity: Major" "Severity: Critical"
  run_g
  expect_exit 1
  expect_out "Severity is 'critical'"

t "counts: two findings with one id fail"
  fresh
  vary "FINDING: BUG-2" "FINDING: BUG-1"
  run_g
  only_fails counts
  expect_out "the id is used by two findings"

t "counts: a FINDING that is not BUG-<n> fails"
  fresh
  vary "FINDING: BUG-2" "FINDING: BUG-two"
  run_g
  only_fails counts
  expect_out "is not BUG-<n>"

t "counts: a block missing a required field fails, naming it"
  fresh
  vary $'Fix: quote the variable and refuse an empty one\n' ""
  run_g
  only_fails counts
  expect_out "BUG-2: missing or empty: Fix"

t "counts: a required field with nothing after the key fails"
  fresh
  vary "Where: scripts/run.sh — main" "Where:"
  run_g
  only_fails counts
  expect_out "BUG-2: missing or empty: Where"

t "counts: a Minor is counted, not ignored"
  fresh
  vary "Severity: Major" "Severity: Minor"
  vary "major=1 minor=0" "major=0 minor=1"
  run_g
  expect_exit 0

# --- decision-measured -------------------------------------------------------------------------------

t "decision-measured: a Decision with no Measured part fails"
  fresh
  vary "Decision: keep the old flag or drop it? | Measured: 3 callers in 2 files" "Decision: keep the old flag or drop it?"
  run_g
  only_fails decision-measured
  expect_out "no '| Measured:"

t "decision-measured: a Measured part with no number fails"
  fresh
  vary "Measured: 3 callers in 2 files" "Measured: several callers"
  run_g
  only_fails decision-measured
  expect_out "holds no number"

t "decision-measured: a number in the question only does not count"
  fresh
  vary "Decision: keep the old flag or drop it? | Measured: 3 callers in 2 files" "Decision: drop 2 flags? | Measured: many callers"
  run_g
  only_fails decision-measured

t "decision-measured control: a question that holds a pipe is read up to the last Measured"
  fresh
  vary "Decision: keep the old flag or drop it? | Measured: 3 callers in 2 files" "Decision: keep a | b? | Measured: 12 callers"
  run_g
  expect_exit 0

t "decision-measured: a verified finding's Decision is held to the same rule"
  fresh
  vary "Ratchet: a property test over add" $'Decision: widen to 128 bits?\nRatchet: a property test over add'
  vary "decisions=1" "decisions=2"
  run_g
  only_fails decision-measured

# --- tests-only --------------------------------------------------------------------------------------

t "tests-only: a production file in the proof range fails, and the check names it"
  mk_hunt src/extra.py
  fresh
  run_g
  only_fails tests-only
  expect_out "src/extra.py"

step_move_prod() { git -C "$R" mv src/calc.py tests/calc_moved.py; }

t "tests-only: a production file moved into tests in the proof range fails (a rename is a delete and an add)"
  PROOF_STEP=step_move_prod mk_hunt
  fresh
  run_g
  only_fails tests-only
  expect_out "src/calc.py"

t "tests-only: a production file changed after the proof commit fails"
  mk_hunt
  printf 'changed\n' >> "$R/src/calc.py"
  git -C "$R" add -A; git -C "$R" commit -qm "fix: the bug (the hunt must not)"
  run_g
  only_fails tests-only
  expect_out "after PROOF COMMIT the branch changed more than the record"
  expect_out "src/calc.py"

t "tests-only: a test file added after the proof commit fails (only the record may follow)"
  mk_hunt
  printf 'x\n' > "$R/tests/test_late.py"
  git -C "$R" add -A; git -C "$R" commit -qm "test: one more, after the proof"
  run_g
  only_fails tests-only
  expect_out "tests/test_late.py"

t "tests-only: a record the branch did not commit, passed from elsewhere, fails (the branch changed other than it)"
  mk_hunt
  cp "$REC" "$TEST_TMP/copy-of-record.md"
  OUTPUT=$(bash "$BHG" --root "$R" --base "$BASE" "$TEST_TMP/copy-of-record.md" 2>&1); STATUS=$?
  only_fails tests-only

t "tests-only: a PROOF COMMIT that is not a full sha fails"
  mk_hunt
  vary "PROOF COMMIT: $PROOF" "PROOF COMMIT: ${PROOF:0:12}"
  run_g
  expect_exit 1
  expect_out "not a full 40-character sha"

t "tests-only: a PROOF COMMIT that is not a commit of this repository fails"
  mk_hunt
  vary "PROOF COMMIT: $PROOF" "PROOF COMMIT: 0123456789abcdef0123456789abcdef01234567"
  run_g
  expect_exit 1
  expect_out "is not a commit in this repository"

t "tests-only: a PROOF COMMIT that is not an ancestor of HEAD fails"
  mk_hunt
  git -C "$R" checkout -q -b side "$BASE"
  mkdir -p "$R/tests"; printf 'x\n' > "$R/tests/test_side.py"
  git -C "$R" add -A; git -C "$R" commit -qm "test: on another branch"
  SIDE=$(git -C "$R" rev-parse HEAD)
  git -C "$R" checkout -q "$BRANCH"
  vary "PROOF COMMIT: $PROOF" "PROOF COMMIT: $SIDE"
  run_g
  expect_exit 1
  expect_out "not an ancestor of HEAD"

t "tests-only: a --base that moved on after the hunt was cut is read by merge-base, not as a diff"
  mk_hunt
  git -C "$R" checkout -q -b advanced "$BASE"
  printf 'newer\n' > "$R/src/newer.py"
  git -C "$R" add -A; git -C "$R" commit -qm "feat: someone else's work on the base"
  git -C "$R" checkout -q "$BRANCH"
  OUTPUT=$(bash "$BHG" --root "$R" --base advanced "$REC" 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "src/newer.py"

t "tests-only control: a test file anywhere under a tests folder, and a *_test.* name, are tests"
  mk_hunt tests/deep/more/test_x.py src/widget_test.go
  fresh
  run_g
  expect_exit 0
