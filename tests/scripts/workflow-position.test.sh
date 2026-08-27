#!/usr/bin/env bash
# Tests for scripts/workflow-position.sh — the GPS query that replaced
# /sparkle:go's hand-maintained routing table (ROADMAP.md Phase 6,
# docs/workflow-graph-design.md §3b).
#
# §3b calls its four questions "the acceptance criteria for the whole design",
# so they are pinned here as tests rather than asserted in prose:
#
#   where am I · what's next · what's left · where do I go back to
#
# The fourth matters most on a bad day: a GPS that cannot re-route is a map.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WP="$ROOT/scripts/workflow-position.sh"

run_wp() { run_cmd bash "$WP" "$@"; }

itinerary() {
  cat <<'EOF'
itineraries:
  - version: 1
    status: active
    confirmed_by: marc
    confirmed_at: 2026-08-15T09:12:00Z
    nodes: [spec.intake, spec.complexity-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.batch-each, build.batch-run, build.batch-gate, build.integration-fix-each, build.integration-run, build.integration-gate, build.review-gate, build.phase-gate, verify.verify-gate, verify.uat-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      build.phase-each: 2
provenance:
EOF
}

entry() {
  printf '  - node: %s\n' "$1"
  printf '    entered: 2026-08-15T09:00:00Z\n'
  printf '    completed: 2026-08-15T09:30:00Z\n'
  printf '    input: {class: %s, result: %s}\n' "$2" "$3"
  [ -n "${4:-}" ] && printf '    next: %s\n' "$4"
  return 0
}

# make_chain — one clean pass through Stage 3's fine-grained make lane. See
# tests/scripts/provenance-validator.test.sh for the same helper; kept
# duplicated rather than shared since these test files don't share fixtures.
make_chain() {
  entry build.build                observed green              build.batch-each
  entry build.batch-each           observed continue           build.batch-run
  entry build.batch-run            observed green              build.batch-gate
  entry build.batch-gate           observed pass                build.batch-each
  entry build.batch-each           observed batch_green        build.integration-fix-each
  entry build.integration-fix-each observed continue           build.integration-run
  entry build.integration-run      observed clean               build.integration-gate
  entry build.integration-gate     observed pass                build.integration-fix-each
  entry build.integration-fix-each observed integration_clean  build.review-gate
  entry build.review-gate          observed pass                build.phase-gate
}

full_run() {
  itinerary
  entry spec.intake          state    created                spec.complexity-fork
  entry spec.complexity-fork observed level_2_plus           spec.plan
  entry spec.plan            state    phases_2               spec.plan-gate
  entry spec.plan-gate       human    pass                   spec.design-fork
  entry spec.design-fork   state    design_not_required  build.phase-each
  entry build.phase-each       observed continue               build.build
  make_chain
  entry build.phase-gate       human    pass                   build.phase-each
  entry build.phase-each       observed continue               build.build
  make_chain
  entry build.phase-gate       human    pass                   build.phase-each
  entry build.phase-each       observed all_phases_complete    verify.verify-gate
  entry verify.verify-gate     observed pass                   verify.uat-fork
  entry verify.uat-fork        config   uat_not_configured     learn.reflect
  entry learn.reflect         state    written                learn.rules-extract
  entry learn.rules-extract   state    promoted               land.archive
  entry land.archive          state    archived               land.pr
  entry land.pr               state    opened                 land.worktree-clean
  entry land.worktree-clean   state    removed                land.done-end
  entry land.done-end         state    done
}

ledger() {
  local out; out=$(mktemp "$TEST_TMP/pos.XXXXXX")
  if [ -n "${1:-}" ]; then
    full_run | awk -v n="$1" '/^  - node: /{c++; if (c > n) exit} {print}' > "$out"
  else
    full_run > "$out"
  fi
  printf '%s\n' "$out"
}

# ---------------------------------------------------------------------------
# Where am I
# ---------------------------------------------------------------------------

t "where am I: names the node the item is at"
  run_wp "$(ledger 17)"
  expect_exit 0
  expect_out "build.phase-each"

t "where am I: gives a position within the committed itinerary"
  run_wp "$(ledger 17)"
  expect_out "(6 of 23)"

t "where am I: an unstarted item says so instead of guessing"
  none="$TEST_TMP/none.yaml"; printf 'provenance:\n' > "$none"
  run_wp "$none"
  expect_exit 0
  expect_out "not started"

t "where am I: a finished item reads as done, not as a blank position"
  run_wp "$(ledger)"
  expect_exit 0
  expect_out "land.done-end"
  expect_out "(done)"

# ---------------------------------------------------------------------------
# What's next
# ---------------------------------------------------------------------------

t "what's next: prints the node's does line, which is the instruction"
  run_wp "$(ledger 17)"
  expect_out "Build the next phase"

t "what's next: --mode next is the bare node id, for scripting"
  run_wp "$(ledger 17)" --mode next
  expect_exit 0
  expect_out "build.phase-each"

t "what's next: names the slash command to run"
  run_wp "$(ledger 6)"
  expect_out "run: /sparkle:build"

t "what's next: at a LOOP, offers the body and the exit rather than only the exit"
  # The loop's `next` is its EXIT. Reporting that while phases remain sent the
  # user to /sparkle:verify in the middle of a build.
  run_wp "$(ledger 17)"
  expect_out "another iteration → build.build"
  expect_out "all_phases_complete → verify.verify-gate"

t "what's next: at a FORK, names what decides it instead of picking a branch"
  run_wp "$(ledger 4)"
  expect_out "decided by: state"
  expect_out "if design_required → spec.design"

t "what's next: --mode command declines to answer when a fork decides first"
  run_wp "$(ledger 4)" --mode command
  expect_exit 1

t "an interrupted node is reported as the place to resume"
  open="$TEST_TMP/open.yaml"
  { cat "$(ledger 6)"; printf '  - node: build.build\n    entered: 2026-08-15T09:44:05Z\n'; } > "$open"
  run_wp "$open"
  expect_exit 0
  expect_out "build.build"
  expect_out "resume here"

# ---------------------------------------------------------------------------
# What's left — the question with no equivalent before this phase
# ---------------------------------------------------------------------------

t "what's left: a count of nodes to the end"
  run_wp "$(ledger 17)"
  expect_out "left: 17 node(s) to land.done-end"

t "what's left: --mode remaining is the full route, on request"
  run_wp "$(ledger 17)" --mode remaining
  expect_exit 0
  expect_out "verify.verify-gate"
  expect_out "land.done-end"

t "what's left: the full route starts at where you are, not at the beginning"
  run_wp "$(ledger 17)" --mode remaining
  expect_no_out "spec.intake"

# ---------------------------------------------------------------------------
# Where do I go back to — a GPS that cannot re-route is a map
# ---------------------------------------------------------------------------

t "off course: a gate reports where a failure routes back to"
  run_wp "$(ledger 16)"
  expect_out "if it fails: back to build.build"

t "off course: --mode on-fail is the bare failure edge"
  run_wp "$(ledger 2)" --mode on-fail
  expect_exit 1   # spec.plan is a work node — it has no failure edge to give

t "off course: --mode on-fail answers for a node that is a gate"
  run_wp "$(ledger 3)" --mode on-fail
  expect_exit 0
  expect_out "spec.plan"

# ---------------------------------------------------------------------------
# Budget — the fix loop's remaining headroom, which lived in scattered prose
# ---------------------------------------------------------------------------

t "reports how much of a loop's budget is used"
  run_wp "$(ledger 17)"
  expect_out "budget: 1 of 2 used in build.phase-each"

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "a missing task file is an error"
  run_wp "$TEST_TMP/nope.md"
  expect_exit 2

t "an unknown mode is an error, not a silent default"
  run_wp "$(ledger 17)" --mode sideways
  expect_exit 2

t "reads the ledger from a task file's Workflow Provenance section"
  taskfile="$TEST_TMP/fix-auth.md"
  { printf '# fix-auth\n\n## Workflow Provenance\n\n```yaml\n'
    cat "$(ledger 17)"
    printf '```\n'; } > "$taskfile"
  run_wp "$taskfile"
  expect_exit 0
  expect_out "fix-auth  ·  build.phase-each"
