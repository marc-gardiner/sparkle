#!/usr/bin/env bash
# Tests for scripts/graph-validator.sh — the structural gate on the workflow
# graph (ROADMAP.md Phase 6, docs/workflow-graph-design.md §7).
#
# The design says this validator "ships with tests" because a structural gate
# nothing verifies is precisely the defect Phase 13 exists to fix. Two claims
# are being pinned here, and they fail differently:
#
#   1. The SHIPPED graph validates. If it stops validating, /sparkle:go stops
#      being able to answer where a work item is.
#   2. Each check actually fires. A validator that exits 0 on everything is
#      indistinguishable from no validator at all, and it is the cheaper thing
#      to accidentally write.
#
# Every negative case is the shipped graph with ONE thing broken, so a case can
# never pass for a reason other than the defect it names.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GV="$ROOT/scripts/graph-validator.sh"
GRAPH="$ROOT/graph/workflow-graph.yaml"

run_gv() { run_cmd bash "$GV" "$@"; }

# mutate <sed-expression>... — the shipped graph with edits applied, as a path.
mutate() {
  local out; out=$(mktemp "$TEST_TMP/graph.XXXXXX")
  local args=()
  for e in "$@"; do args+=(-e "$e"); done
  sed "${args[@]}" "$GRAPH" > "$out"
  printf '%s\n' "$out"
}

# ---------------------------------------------------------------------------
# The shipped graph
# ---------------------------------------------------------------------------

t "the shipped graph validates"
  run_gv
  expect_exit 0
  expect_out "PASS"

t "usage: a missing graph file is an error, not a pass"
  run_gv "$TEST_TMP/does-not-exist.yaml"
  expect_exit 2

# ---------------------------------------------------------------------------
# G1 parse — a file that does not parse has no structure to check
# ---------------------------------------------------------------------------

t "G1: an unparseable line fails rather than being skipped"
  run_gv "$(mutate 's/^    kind: work$/   kind: work/')"
  expect_exit 1
  expect_out "G1 parse"

t "G1: a parse failure suppresses the structural checks instead of passing them vacuously"
  run_gv "$(mutate 's/^    kind: work$/   kind: work/')"
  expect_out "No structural check ran"

t "G1: a value containing ': ' is rejected rather than guessed at"
  run_gv "$(mutate 's/^    does: Explore the flagged.*$/    does: Explore this: the flagged design decision and record it./')"
  expect_exit 1
  expect_out "G1 parse"

# ---------------------------------------------------------------------------
# G4 naming — the suffix carries the kind (design §4)
# ---------------------------------------------------------------------------

t "G4: an id suffix that disagrees with its kind fails"
  run_gv "$(mutate 's/^  - id: spec.design$/  - id: spec.design-gate/')"
  expect_exit 1
  expect_out "id suffix says 'gate' but kind is 'work'"

t "G4: a lane not in the declared lane list fails"
  run_gv "$(mutate 's/^  - id: land.pr$/  - id: ship.pr/' 's/next: land.pr/next: ship.pr/')"
  expect_exit 1
  expect_out "is not in the declared lane list"

# ---------------------------------------------------------------------------
# G5/G6 edges and reachability
# ---------------------------------------------------------------------------

t "G5: an edge to a node that does not exist fails"
  run_gv "$(mutate 's/^    next: spec.complexity-fork$/    next: spec.nowhere/')"
  expect_exit 1
  expect_out "edge points at 'spec.nowhere'"

t "G6: an unreachable node fails"
  # land.pr is orphaned by routing land.archive straight past it. It has to be a
  # node entry.dispatch-fork does not name: the fork gives every command's first
  # lifecycle node an inbound edge, so those cannot be orphaned by one edit.
  run_gv "$(mutate 's/^    next: land.pr$/    next: land.worktree-clean/')"
  expect_exit 1
  expect_out "land.pr: unreachable from any entry point"

t "G6: an entry point that is not a node fails"
  run_gv "$(mutate 's/^entry_points: .*$/entry_points: [spec.imaginary]/')"
  expect_exit 1
  expect_out "is not a node"

t "G6: a node reachable only through a gate failure edge is reachable"
  # entry.halt-end is where a failed entry.phase-gate stops the run, and nothing
  # on the happy path leads there. If reachability walked forward edges only, the
  # graph could not express "this precondition failing ends the run" without
  # inventing a fake forward edge to a node no successful run ever visits.
  run_gv
  expect_exit 0
  expect_no_out "entry.halt-end"

t "G6: dropping the failure edge into it makes entry.halt-end unreachable again"
  # Pins the reason the case above passes. Without this, deleting the on_fail
  # handling from the reachability walk would still leave the suite green.
  run_gv "$(mutate 's/^    on_fail: entry.halt-end$/    on_fail: spec.plan/')"
  expect_exit 1
  expect_out "entry.halt-end: unreachable from any entry point"

# ---------------------------------------------------------------------------
# G7 cycles — a declared loop and a gate failure edge are legal; nothing else is
# ---------------------------------------------------------------------------

t "G7: a cycle in the forward edges fails"
  run_gv "$(mutate 's/^    next: land.pr$/    next: land.archive/')"
  expect_exit 1
  expect_out "closes a cycle that is neither a declared loop body nor a gate failure edge"

t "G7: the shipped graph's declared loop back-edge is NOT reported as a cycle"
  run_gv
  expect_no_out "G7"

t "G7: the shipped graph's gate failure edges are NOT reported as cycles"
  # spec.plan-gate routes back to spec.plan, and verify.verify-gate back into
  # the phase loop. Both are backward edges the design requires a gate to have.
  run_gv
  expect_exit 0

# ---------------------------------------------------------------------------
# G8 loops — an unbounded loop makes conformance unanswerable (design §3c)
# ---------------------------------------------------------------------------

t "G8: a loop with no budget fails the build"
  run_gv "$(mutate '/^    budget: plan:phase_count$/d')"
  expect_exit 1
  expect_out "must declare 'budget'"

t "G8: a loop with no until fails"
  run_gv "$(mutate '/^    until: all_phases_complete$/d')"
  expect_exit 1
  expect_out "must declare 'until'"

t "G8: a budget that is neither an integer nor plan:<key> fails"
  run_gv "$(mutate 's/^    budget: plan:phase_count$/    budget: as many as it takes/')"
  expect_exit 1
  expect_out "budget must be an integer or plan:<key>"

t "G8: a loop body that does not close back to its head fails"
  run_gv "$(mutate 's/^    body: \[build.build, build.phase-gate\]$/    body: [build.build]/')"
  expect_exit 1
  expect_out "must close"

t "G8: the same failure on a Stage-3 make-lane loop, not just the shipped Stage-1 one"
  # build.batch-each's back-edge is inferred the same structural way as
  # build.phase-each's: build.batch-gate (bodylast) must next/on_fail the loop
  # id. Dropping it from the body list breaks that inference here too.
  run_gv "$(mutate 's/^    body: \[build.batch-run, build.batch-gate\]$/    body: [build.batch-run]/')"
  expect_exit 1
  expect_out "must close"

# ---------------------------------------------------------------------------
# G9/G10 — re-routing and recorded deciders
# ---------------------------------------------------------------------------

t "G9: a gate with no failure edge fails"
  run_gv "$(mutate '/^    on_fail: spec.plan$/d')"
  expect_exit 1
  expect_out "must declare its failure edge"

t "G10: a fork that names no deciding input class fails"
  run_gv "$(mutate '/^    decided_by: config$/d')"
  expect_exit 1
  expect_out "does not name the input class"

t "G10: an input class outside human/observed/config/state fails"
  run_gv "$(mutate 's/^    decided_by: config$/    decided_by: vibes/')"
  expect_exit 1
  expect_out "is not one of human/observed/config/state"

# ---------------------------------------------------------------------------
# G11/G12/G13 — fields, road signs, dispatch
# ---------------------------------------------------------------------------

t "G11: a field on a kind that has no use for it fails"
  run_gv "$(mutate 's/^    agent: reflection-agent$/    skip_when: refs_fresh/')"
  expect_exit 1
  expect_out "has no meaning on a work node"

t "G12: a does line that only restates the id fails"
  run_gv "$(mutate 's/^    does: Promote findings.*$/    does: rules extract/')"
  expect_exit 1
  expect_out "only restates the id"

t "G12: a does line too terse to read aloud fails"
  run_gv "$(mutate 's/^    does: Promote findings.*$/    does: Promote them./')"
  expect_exit 1
  expect_out "too terse to read aloud"

t "G12: a node with no does line at all fails"
  run_gv "$(mutate '/^    does: Done. Nothing further.*$/d')"
  expect_exit 1
  expect_out "missing road sign"

t "G13: a malformed command would route a user at nothing, so it fails"
  run_gv "$(mutate 's/^    command: sparkle:build$/    command: build/')"
  expect_exit 1
  expect_out "is not of the form sparkle:<name>"

t "G13: a command may name a subcommand, because several nodes share one file"
  # verify.e2e-gate and verify.verify-gate are both /sparkle:verify; ops.ignite,
  # ops.e2e-init and ops.ux-ingest are all /sparkle:ignite. Printing the bare
  # command would route the user at the wrong branch of the file.
  run_gv "$(mutate 's/^    command: sparkle:build$/    command: sparkle:build phase/')"
  expect_exit 0
  expect_no_out "G13"

t "G13: a second subcommand token is still malformed"
  run_gv "$(mutate 's/^    command: sparkle:build$/    command: sparkle:build one two/')"
  expect_exit 1
  expect_out "is not of the form sparkle:<name>"

t "every node that names a command names a real slash command file"
  # The graph is only a usable dispatcher if what it names exists. This is the
  # half the graph itself cannot check. A subcommand token is dropped first —
  # `sparkle:verify e2e` is commands/verify.md, and the subcommand's own body
  # lives in a context file the command dispatches to.
  missing=""
  while IFS= read -r cmd; do
    name="${cmd#sparkle:}"
    name="${name%% *}"
    [ -f "$ROOT/commands/$name.md" ] || missing="$missing $cmd"
  done <<EOF
$(sed -n 's/^    command: //p' "$GRAPH" | sort -u)
EOF
  OUTPUT="$missing"; STATUS=0
  expect_no_out "sparkle:"
