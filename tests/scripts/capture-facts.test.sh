#!/usr/bin/env bash
# Tests for scripts/capture-facts.sh — the numbers half of a task's capture
# (ROADMAP.md Phase 101). It reads records that already exist and prints them.
#
# The properties pinned hardest, because each is a way the capture could state a fact
# nobody recorded:
#   1. The Trust Ledger's own example block (`- phase: [N]`) is not a phase. Counting it
#      would report a build that never happened.
#   2. A source that is absent says "none recorded", never 0. "Nothing went wrong" and
#      "nothing was looked at" must not read alike.
#   3. Numbers are summed over real blocks only; a mutation line that says "n/a" adds
#      nothing, and survivors are total minus killed.
#   4. Fix loops are counted from the iteration logs, by their `Fix Applied: yes` line.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
CF="${CAPTURE_FACTS:-$ROOT/scripts/capture-facts.sh}"

run_cf() {
  OUTPUT=$(bash "$CF" "$@" 2>&1)
  STATUS=$?
}

# ledger_task <name> <yaml-body> [<guard-log-lines>] — writes a task file, sets TASK.
ledger_task() {
  TASK="$TEST_TMP/$1.md"
  {
    printf '# Task: demo\n\n## Trust Ledger\n\n```yaml\n%s\n```\n' "$2"
    [ -n "${3:-}" ] && printf '\n## Guard & Recovery Log\n%s\n' "$3"
  } > "$TASK"
}

EXAMPLE='- phase: [N]
  verifier: {tests: [p]/[t], build: pass, lint: pass}
  phase_gate: {verdict: pending}'
P1='- phase: 1
  verifier: {tests: 4/4, build: pass, lint: pass}
  standards: {rule_violations_fixed: 2, security: pass}
  adversarial:
    mutation: "5/6 killed on phase diff"
    survivors: [a.py:3 — nothing asserts x, y]
    adversarial_tests_kept: 2
  phase_gate: {verdict: approved, by: human}'
P2='- phase: 2
  verifier: {tests: 6/7, build: pass}
  standards: {rule_violations_fixed: 0}
  adversarial:
    mutation: "n/a — docs only"
    adversarial_tests_kept: 0
  phase_gate: {verdict: changes-requested}'

# --- usage (exit 2) ------------------------------------------------------------

t "usage: no argument exits 2"
  run_cf
  expect_exit 2
  expect_out "usage"

t "usage: a missing task file exits 2"
  run_cf demo "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "not found"

t "usage: an unknown flag exits 2"
  ledger_task u1 "$P1"
  run_cf --force demo "$TASK"
  expect_exit 2

# --- the ledger ----------------------------------------------------------------

t "ledger: the template's example block is not a phase"
  ledger_task l1 "$EXAMPLE"
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_exit 0
  expect_out "Phases built: none recorded"

t "ledger: two real blocks are counted, and the example beside them is not"
  ledger_task l2 "$EXAMPLE
$P1
$P2"
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Phases built: 2; gates approved: 1/2; 1 returned changes-requested"

t "ledger: tests are summed over phases"
  expect_out "Verifier: 10/11 tests passing"

t "ledger: not killed is total minus killed, listed survivors are counted apart, and an n/a mutation line adds nothing"
  expect_out "Mutation: 5/6 killed; 1 not killed; 1 survivor(s) listed in the Trust Ledger"

t "ledger: adversarial tests kept and rule violations fixed are summed"
  expect_out "Adversarial tests kept: 2"
  expect_out "Rule violations fixed in-loop: 2"

t "ledger: a mutant that lived but is not listed is not a survivor (RUN-LOG item 28: 6 not killed, 2 listed)"
  ledger_task l5 '- phase: 1
  verifier: {tests: 4/4, build: pass}
  adversarial:
    mutation: "29/35 killed on phase diff"
    survivors: [a.py:3 — nothing asserts x, b.py:9 — nothing asserts y]
  phase_gate: {verdict: approved}'
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Mutation: 29/35 killed; 6 not killed; 2 survivor(s) listed in the Trust Ledger"

t "ledger: survivors written as a list under the key are counted too, and the next phase's block is not"
  ledger_task l6 '- phase: 1
  verifier: {tests: 4/4, build: pass}
  adversarial:
    mutation: "5/6 killed on phase diff"
    survivors:
      - a.py:3 — nothing asserts x
      - b.py:9 — nothing asserts y
  phase_gate: {verdict: approved}
- phase: 2
  verifier: {tests: 1/1, build: pass}
  adversarial:
    mutation: "1/1 killed on phase diff"
    survivors: []
  phase_gate: {verdict: approved}'
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Mutation: 6/7 killed; 1 not killed; 2 survivor(s) listed in the Trust Ledger"

t "ledger: a task that drops spec writes one 'phase: -' block, counted as one unit built"
  ledger_task l4 '- phase: -
  verifier: {tests: 5/5, build: n/a, lint: pass}
  standards: {rule_violations_fixed: 1}
  adversarial:
    mutation: "3/4 killed on phase diff"
    adversarial_tests_kept: 1
  phase_gate: {verdict: n/a — spec dropped}'
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Phases built: 1; gates approved: 0/1"
  expect_out "Verifier: 5/5 tests passing"
  expect_out "Mutation: 3/4 killed; 1 not killed; 0 survivor(s) listed in the Trust Ledger"

t "ledger: no mutation line anywhere says none recorded, not 0"
  ledger_task l3 '- phase: 1
  verifier: {tests: 1/1, build: pass}
  phase_gate: {verdict: approved}'
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Mutation: none recorded"
  expect_out "Rule violations fixed in-loop: none recorded"

# --- the guard log -------------------------------------------------------------

t "guard log: absent says the guard passed first try"
  ledger_task g1 "$P1"
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Guard & Recovery Log: no entries"

t "guard log: entries are counted, one per line"
  ledger_task g2 "$P1" '- Phase 1: guard FAIL clean-tree → PASS
- Phase 2: guard FAIL workers-dispatched → PASS'
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Guard & Recovery Log: 2 entries"

# --- fix loops -----------------------------------------------------------------

t "fix loops: no log directory says so"
  ledger_task f1 "$P1"
  run_cf --root "$TEST_TMP/no-such-root" demo "$TASK"
  expect_out "Fix loops: no iteration logs found"

t "fix loops: logs are counted and only 'Fix Applied: yes' counts as a fix"
  R="$TEST_TMP/fixroot"; mkdir -p "$R/.sparkle/.test-logs"
  printf 'Fix Applied: yes\nRoot Cause: x\n' > "$R/.sparkle/.test-logs/tdd-p1-iter-1.md"
  printf 'Fix Applied: no\n'                  > "$R/.sparkle/.test-logs/tdd-p1-iter-2.md"
  printf 'unrelated\n'                        > "$R/.sparkle/.test-logs/adversarial-p1.md"
  run_cf --root "$R" demo "$TASK"
  expect_out "Fix loops: 2 iteration log(s), 1 with a fix applied"

# --- usage lines ---------------------------------------------------------------

t "usage lines: no graph says not measured, never a number"
  run_cf --root "$TEST_TMP" demo "$TASK"
  expect_out "Tokens used: not measured"
