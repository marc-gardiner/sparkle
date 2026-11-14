#!/usr/bin/env bash
# Tests for scripts/doc-drift-check.sh: every `doc_mismatch:` line in a task's Trust Ledger must
# be in .sparkle/roadmap/doc-drift.md once /sparkle:close has kept the doc mismatches (RUN-LOG
# item 35: the step is model work, and nothing said when a line was dropped).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
CHECK="${DOC_DRIFT_CHECK:-$REPO_ROOT/scripts/doc-drift-check.sh}"

run_dd() { run_cmd bash "$CHECK" "$@"; }

# task <name> <yaml-body> -- a task file with a Trust Ledger. Sets TASK.
task() {
  TASK="$TEST_TMP/$1-task.md"
  printf '# Task: demo\n\n## Trust Ledger\n\n```yaml\n%s\n```\n\n## Other\n  doc_mismatch: [not in the ledger section]\n' "$2" > "$TASK"
}

# drift <name> <text> -- a doc-drift file. Sets DRIFT.
drift() {
  DRIFT="$TEST_TMP/$1-drift.md"
  printf -- '---\nstatus: proposed\n---\n\n# Fix where the docs disagree with the code\n\n%s\n' "$2" > "$DRIFT"
}

TWO='- phase: 1
  doc_mismatch: [README.md: says tabs; the code uses 4 spaces]
  phase_gate: {verdict: approved}
- phase: 2
  doc_mismatch: [docs/guide.md: names --old; the flag is --new]
  phase_gate: {verdict: approved}'

# --- usage (exit 2) ------------------------------------------------------------

t "usage: no arguments exits 2"
  run_dd
  expect_exit 2
  expect_out "usage"

t "usage: a missing task file exits 2"
  run_dd "$TEST_TMP/nope.md" "$TEST_TMP/d.md"
  expect_exit 2
  expect_out "task file not found"

t "usage: a flag exits 2 (the check has no override)"
  task u1 "$TWO"
  run_dd --skip "$TASK"
  expect_exit 2
  expect_out "no flags"

# --- the check -----------------------------------------------------------------

t "every line kept: PASS"
  task k1 "$TWO"
  drift k1 '- README.md: says tabs; the code uses 4 spaces
- docs/guide.md: names --old; the flag is --new'
  run_dd "$TASK" "$DRIFT"
  expect_exit 0
  expect_out "PASS (2 doc_mismatch line(s)"

t "a line that never reached the file: FAIL, and it is named"
  task k2 "$TWO"
  drift k2 '- README.md: says tabs; the code uses 4 spaces'
  run_dd "$TASK" "$DRIFT"
  expect_exit 1
  expect_out "MISSING: docs/guide.md: names --old; the flag is --new"
  expect_no_out "MISSING: README.md"

t "no doc-drift file at all, with lines to keep: FAIL"
  task k3 "$TWO"
  run_dd "$TASK" "$TEST_TMP/never-written.md"
  expect_exit 1
  expect_out "2 of 2"

t "a dismissed bullet still holds its text, so it counts as kept"
  task k4 "$TWO"
  drift k4 '- README.md: says tabs; the code uses 4 spaces
  dismissed: intended
- docs/guide.md: names --old; the flag is --new'
  run_dd "$TASK" "$DRIFT"
  expect_exit 0

t "line breaks and runs of spaces in the file do not hide a line"
  task k5 "$TWO"
  drift k5 '- README.md: says tabs;
    the code uses   4 spaces
- docs/guide.md: names --old; the flag is --new'
  run_dd "$TASK" "$DRIFT"
  expect_exit 0

t "a task with no doc_mismatch, or only [], has nothing to keep, even with no file"
  task n1 '- phase: 1
  doc_mismatch: []
  phase_gate: {verdict: approved}'
  run_dd "$TASK" "$TEST_TMP/never-written.md"
  expect_exit 0
  expect_out "nothing to keep"

t "a doc_mismatch outside the Trust Ledger section is not read"
  task n2 '- phase: 1
  phase_gate: {verdict: approved}'
  run_dd "$TASK" "$TEST_TMP/never-written.md"
  expect_exit 0
  expect_no_out "MISSING"
