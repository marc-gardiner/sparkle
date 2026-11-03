#!/usr/bin/env bash
# Tests for scripts/phase-approval-check.sh — before a build phase starts, and before
# reflection, every phase already built has its Trust Ledger evidence and a human
# approval (ROADMAP.md Phase 97).
#
# The properties pinned hardest, because each is a way the check could look like it
# works while letting a phase through:
#   1. A built phase with NO Trust Ledger block fails. The block is the record that
#      the verifier, standards and adversarial steps ran; a ticked phase without one
#      is a phase whose evidence nobody can show.
#   2. Only `approved` passes. `pending` and `changes-requested` both block, and say
#      which, because the next action differs.
#   3. The template's example block (`- phase: [N]`, verdict pending) is not a phase.
#      Counting it would block every task that kept the example.
#   4. --all-built fails on an unticked phase; without it, an unticked phase is the
#      next one to build and is fine.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
PAC="${PHASE_APPROVAL_CHECK:-$ROOT/scripts/phase-approval-check.sh}"

run_check() {
  OUTPUT=$(bash "$PAC" "$@" 2>&1)
  STATUS=$?
}

# task <name> <roadmap-phases> <trust-blocks> — writes a task file, sets TASK.
# <roadmap-phases> is the body of ### Phases; <trust-blocks> the body of the yaml fence.
task() {
  TASK="$TEST_TMP/$1.md"
  {
    printf '# Task: demo\n\n## Task Description\n\nGreet by name.\n\n'
    printf '## Implementation Roadmap\n\n### New Source Files\n- [x] `src/greet.py` — greeting\n\n### Phases\n%s\n\n' "$2"
    printf '## Trust Ledger\n\n```yaml\n%s\n```\n' "$3"
  } > "$TASK"
}

block() {  # block <phase> <verdict-field>
  printf -- '- phase: %s\n  verifier: {tests: 4/4, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}\n  phase_gate: %s\n' "$1" "$2"
}
APPROVED='{verdict: approved, by: human, at: 2026-10-29T10:00:00Z}'

# --- usage (exit 2) ------------------------------------------------------------

t "usage: no argument exits 2"
  run_check
  expect_exit 2
  expect_out "usage"

t "usage: a missing task file exits 2"
  run_check "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "not found"

t "usage: an unknown flag exits 2 — there is no override"
  task t0 '- [ ] Phase 1: greet' ''
  run_check "$TASK" --skip
  expect_exit 2

# --- before a phase starts ------------------------------------------------------

t "nothing built yet: passes"
  task t1 $'- [ ] Phase 1: greet\n- [ ] Phase 2: farewell' ''
  run_check "$TASK"
  expect_exit 0
  expect_out "PASS"

t "phase 1 built and approved: phase 2 may start"
  task t2 $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' "$(block 1 "$APPROVED")"
  run_check "$TASK"
  expect_exit 0

t "phase 1 awaiting its gate: blocked, and says it is pending"
  task t3 $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' "$(block 1 '{verdict: pending}')"
  run_check "$TASK"
  expect_exit 1
  expect_out "phase 1"
  expect_out "pending"

t "phase 1 with changes requested: blocked, and says so"
  task t4 $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' \
    "$(block 1 '{verdict: changes-requested, by: human, at: 2026-10-29T10:00:00Z, note: "rename it"}')"
  run_check "$TASK"
  expect_exit 1
  expect_out "changes-requested"

# commands/build.md Step 12.3: a gate asked again keeps the earlier answer after the
# new verdict. The check reads the first verdict on the line, not the earlier one.
t "approved on a second asking, earlier changes-requested kept: passes"
  task t4b $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' \
    "$(block 1 '{verdict: approved, by: human, at: 2026-10-29T11:00:00Z, earlier: "changes-requested at 2026-10-29T10:00:00Z: rename it"}')"
  run_check "$TASK"
  expect_exit 0

t "changes requested on a second asking, earlier answer kept: still blocked"
  task t4c $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' \
    "$(block 1 '{verdict: changes-requested, by: human, at: 2026-10-29T11:00:00Z, earlier: "changes-requested at 2026-10-29T10:00:00Z: rename it"}')"
  run_check "$TASK"
  expect_exit 1
  expect_out "changes-requested"

t "a ticked phase with no Trust Ledger block: blocked — its evidence is missing"
  task t5 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell\n- [ ] Phase 3: wave' "$(block 1 "$APPROVED")"
  run_check "$TASK"
  expect_exit 1
  expect_out "phase 2"
  expect_out "no Trust Ledger block"

t "a block with no phase_gate line at all: blocked"
  task t6 $'- [x] Phase 1: greet' '- phase: 1
  verifier: {tests: 4/4, build: pass, lint: pass, spec: n/a, preexisting_failures: 0}'
  run_check "$TASK"
  expect_exit 1
  expect_out "no phase_gate"

t "every failing phase is reported, not just the first"
  task t7 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell\n- [ ] Phase 3: wave' \
    "$(block 1 '{verdict: pending}')"
  run_check "$TASK"
  expect_exit 1
  expect_out "phase 1"
  expect_out "phase 2"

t "the template's example block is not a phase"
  task t8 $'- [ ] Phase 1: greet' "$(block '[N]' '{verdict: pending}')"
  run_check "$TASK"
  expect_exit 0

t "New Source Files checkboxes are not phases"
  # task() always writes one ticked source-file line; with no phase ticked, nothing is built.
  task t9 $'- [ ] Phase 1: greet' ''
  run_check "$TASK"
  expect_exit 0

t "an upper-case [X] counts as ticked"
  task t10 $'- [X] Phase 1: greet\n- [ ] Phase 2: farewell' ''
  run_check "$TASK"
  expect_exit 1
  expect_out "no Trust Ledger block"

t "a CRLF task file reads the same"
  task t11 $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' "$(block 1 "$APPROVED")"
  sed -i 's/$/\r/' "$TASK"
  run_check "$TASK"
  expect_exit 0

t "a quoted verdict reads the same"
  task t12 $'- [x] Phase 1: greet' "$(block 1 '{verdict: "approved", by: human}')"
  run_check "$TASK"
  expect_exit 0

t "a task file with no Implementation Roadmap has nothing to check"
  TASK="$TEST_TMP/fast.md"
  printf '# Task: demo\n\n## Task Description\n\nFix it.\n\n## Implementation Notes\n\nOne line.\n' > "$TASK"
  run_check "$TASK"
  expect_exit 0

# --- before reflection (--all-built) ----------------------------------------------

t "--all-built: every phase built and approved passes"
  task t13 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell' "$(block 1 "$APPROVED")
$(block 2 "$APPROVED")"
  run_check "$TASK" --all-built
  expect_exit 0

t "--all-built: an unticked phase fails and is named"
  task t14 $'- [x] Phase 1: greet\n- [ ] Phase 2: farewell' "$(block 1 "$APPROVED")"
  run_check "$TASK" --all-built
  expect_exit 1
  expect_out "phase 2"
  expect_out "not built"

t "--all-built: the last phase still pending its gate fails"
  task t15 $'- [x] Phase 1: greet' "$(block 1 '{verdict: pending}')"
  run_check "$TASK" --all-built
  expect_exit 1
  expect_out "pending"

t "--all-built: an Implementation Roadmap with no phases at all fails"
  task t16 '' ''
  run_check "$TASK" --all-built
  expect_exit 1
  expect_out "no phases"

t "--all-built: no Implementation Roadmap (a no-spec task) is left to the caller's git check"
  TASK="$TEST_TMP/fast2.md"
  printf '# Task: demo\n\n## Task Description\n\nFix it.\n' > "$TASK"
  run_check "$TASK" --all-built
  expect_exit 0
  expect_out "no Implementation Roadmap"
