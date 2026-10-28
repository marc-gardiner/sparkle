#!/usr/bin/env bash
# Tests for scripts/provenance-validator.sh — the checks that a work item's
# path through the graph was legal, and the transition check that decides
# whether its next step may be taken (ROADMAP.md Phase 6,
# docs/workflow-graph-design.md §3c, §3d).
#
# The transition check is the PRIMARY enforcement in the design: writing the
# provenance entry is the gate, and it fails closed. A gate that fails OPEN
# under any of these conditions is worse than no gate, because the ledger would
# then read as proof of a legal run that never happened — so every case below
# asserts the exit code, not just the message.
#
# Fixtures are built from one canonical legal run with a single thing changed,
# for the same reason the graph tests are: a case must not be able to pass for
# a reason other than the defect it names.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PV="$ROOT/scripts/provenance-validator.sh"

run_pv() { run_cmd bash "$PV" "$@"; }

# The itinerary a Level-2, two-phase, no-creative, no-E2E task commits to.
itinerary() {
  cat <<'EOF'
itineraries:
  - version: 1
    status: active
    confirmed_by: marc
    confirmed_at: 2026-08-15T09:12:00Z
    nodes: [spec.intake, spec.complexity-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.batch-each, build.batch-run, build.batch-gate, build.integration-fix-each, build.integration-run, build.integration-gate, build.review-gate, build.adversarial-run, build.adversarial-gate, build.phase-gate, verify.verify-gate, verify.e2e-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      build.phase-each: 2
provenance:
EOF
}

# entry <node> <class> <result> <next> — one completed provenance entry.
entry() {
  printf '  - node: %s\n' "$1"
  printf '    entered: 2026-08-15T09:00:00Z\n'
  printf '    completed: 2026-08-15T09:30:00Z\n'
  printf '    input: {class: %s, result: %s}\n' "$2" "$3"
  [ -n "${4:-}" ] && printf '    next: %s\n' "$4"
  return 0
}

# make_chain — one clean pass through Stage 3's fine-grained make lane: the
# batch loop succeeds first try, the bundled integration/build/lint loop
# succeeds first try, and the review gate passes with no findings. Used twice
# in full_run (once per phase) — see docs/workflow-graph-design.md §9d.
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
  entry build.review-gate          observed pass                build.adversarial-run
  entry build.adversarial-run      observed done                build.adversarial-gate
  entry build.adversarial-gate     observed pass                build.phase-gate
}

# The canonical legal run, in full. Every fixture below is a prefix of this or
# a copy of it with one edit.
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
  entry verify.verify-gate     observed pass                   verify.e2e-fork
  entry verify.e2e-fork        config   e2e_not_configured     learn.reflect
  entry learn.reflect         state    written                learn.rules-extract
  entry learn.rules-extract   state    promoted               land.archive
  entry land.archive          state    archived               land.pr
  entry land.pr               state    opened                 land.worktree-clean
  entry land.worktree-clean   state    removed                land.done-end
  entry land.done-end         state    done
}

# ledger [n] — the run, truncated after n provenance entries (all of it if n is
# omitted). Truncation is at entry boundaries: a half-written entry would fail
# for a parse reason and prove nothing about the check under test.
ledger() {
  local out; out=$(mktemp "$TEST_TMP/ledger.XXXXXX")
  if [ -n "${1:-}" ]; then
    full_run | awk -v n="$1" '/^  - node: /{c++; if (c > n) exit} {print}' > "$out"
  else
    full_run > "$out"
  fi
  printf '%s\n' "$out"
}

# broken <sed-expr>... — the full run with edits applied.
broken() {
  local out; out=$(mktemp "$TEST_TMP/ledger.XXXXXX")
  local args=()
  for e in "$@"; do args+=(-e "$e"); done
  full_run | sed "${args[@]}" > "$out"
  printf '%s\n' "$out"
}

# ---------------------------------------------------------------------------
# The legal run
# ---------------------------------------------------------------------------

t "a legal, complete run passes"
  run_pv "$(ledger)"
  expect_exit 0
  expect_out "PASS"

t "a legal, complete run passes --require-complete"
  run_pv "$(ledger)" --require-complete
  expect_exit 0

t "a partial run passes on its own, because being in flight is not a violation"
  run_pv "$(ledger 17)"
  expect_exit 0
  expect_out "PASS"

t "a partial run FAILS --require-complete"
  run_pv "$(ledger 17)" --require-complete
  expect_exit 1
  expect_out "has not reached an end node"

t "--require-complete names an itinerary node that was never entered"
  run_pv "$(ledger 17)" --require-complete
  expect_out "which was never entered"

# ---------------------------------------------------------------------------
# P3 adjacency — every transition is a legal edge
# ---------------------------------------------------------------------------

t "P3: a transition that is not an edge in the graph fails"
  run_pv "$(broken 's/^    next: spec.plan-gate$/    next: land.pr/')"
  expect_exit 1
  expect_out "is not a legal edge out of spec.plan"

t "P3: a recorded next that disagrees with the entry that follows it fails"
  run_pv "$(broken '0,/^    next: learn.rules-extract$/s//    next: land.archive/')"
  expect_exit 1
  expect_out "but entry"

t "P3: a completed entry that records no edge at all fails"
  run_pv "$(broken '0,/^    next: spec.plan-gate$/s///')"
  expect_exit 1
  expect_out "completed without recording which edge it took"

t "P3: the declared loop back-edge is legal, and is not reported"
  # Asserted on the message, not on the bare code: temp-file names are random
  # and one of them contained the literal "P3", which passed this vacuously.
  run_pv "$(ledger)"
  expect_no_out "is not a legal edge"

# ---------------------------------------------------------------------------
# P4 justified skip — an unrecorded skip is an omission, not an optimisation
# ---------------------------------------------------------------------------

t "P4: a node recorded as skipped that declares no skip_when fails"
  run_pv "$(broken '0,/result: created/s//result: skipped/')"
  expect_exit 1
  expect_out "the node declares no skip_when"

# ---------------------------------------------------------------------------
# P5 completeness — the path starts at a declared entry point
# ---------------------------------------------------------------------------

t "P5: a path that does not start at a declared entry point fails"
  run_pv "$(broken '/^  - node: spec.intake$/,/^    next: spec.complexity-fork$/d')"
  expect_exit 1
  expect_out "is not a declared entry point"

t "P5: an end node followed by anything but a fresh entry point fails"
  run_pv "$(broken 's/^  - node: land.archive$/  - node: land.done-end/')"
  expect_exit 1
  expect_out "may only continue by re-entering at a declared entry point"

# ---------------------------------------------------------------------------
# P6 — the input class that decided each fork/gate/loop edge is recorded
# ---------------------------------------------------------------------------

t "P6: a gate traversed without recording its deciding class fails"
  run_pv "$(broken '/^  - node: spec.plan-gate$/,/^    next: /{/^    input: /d}')"
  expect_exit 1
  expect_out "records no input class"

t "P6: a class that disagrees with the graph's decided_by fails"
  run_pv "$(broken 's/{class: human, result: pass}/{class: observed, result: pass}/')"
  expect_exit 1
  expect_out "the graph says this edge is decided by 'human'"

t "P6: a work node needs no recorded class, because nothing forks there"
  run_pv "$(ledger)"
  expect_no_out "records no input class"

# ---------------------------------------------------------------------------
# P7 budgets — a loop that ran past the ceiling its itinerary fixed
# ---------------------------------------------------------------------------

t "P7: a loop that ran past its ceiling fails"
  run_pv "$(broken 's/^      build.phase-each: 2$/      build.phase-each: 1/')"
  expect_exit 1
  expect_out "over the ceiling of 1"

t "P7: a loop inside its ceiling is not reported"
  run_pv "$(ledger)"
  expect_no_out "over the ceiling"

# ---------------------------------------------------------------------------
# P8 conformance — any step outside the template fails the run
# ---------------------------------------------------------------------------

t "P8: entering a node the active itinerary does not include fails"
  run_pv "$(broken 's/, learn.rules-extract//')"
  expect_exit 1
  expect_out "any step outside the template fails the run"

# ---------------------------------------------------------------------------
# P9 deviation — amend/replan/restart are recorded and human-approved
# ---------------------------------------------------------------------------

replan_run() {
  local out; out=$(mktemp "$TEST_TMP/ledger.XXXXXX")
  {
    full_run \
      | awk -v n=17 '/^  - node: /{c++; if (c > n) exit} {print}' \
      | sed -e 's/^    status: active$/    status: superseded/' \
            -e 's/^      build.phase-each: 2$/      build.phase-each: 1/' \
      | awk '/^provenance:/{
               print "  - version: 2"
               print "    status: active"
               print "    confirmed_by: marc"
               print "    confirmed_at: 2026-08-15T10:36:00Z"
               print "    nodes: [spec.intake, spec.complexity-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.batch-each, build.batch-run, build.batch-gate, build.integration-fix-each, build.integration-run, build.integration-gate, build.review-gate, build.adversarial-run, build.adversarial-gate, build.phase-gate, verify.verify-gate, verify.e2e-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]"
               print "    budgets:"
               print "      build.phase-each: 3"
             } {print}'
    printf '  - event: %s\n' "${1:-replan}"
    printf '    at: 2026-08-15T10:36:00Z\n'
    # ${3-marc}, not ${3:-marc}: the no-approver case passes an EMPTY approver
    # deliberately, and `:-` would substitute the default back in and make the
    # case pass for the wrong reason. An empty approver OMITS the key rather
    # than writing `approved_by:` with nothing after it, which the parser
    # rejects as malformed before P9 ever gets to run.
    if [ -n "${3-marc}" ]; then
      printf '    input: {class: %s, approved_by: %s}\n' "${2:-human}" "${3-marc}"
    else
      printf '    input: {class: %s}\n' "${2:-human}"
    fi
    printf '    itinerary: %s\n' "${4:-2}"
    printf '    reason: phase 1 showed the decomposition split the wrong seam\n'
  } > "$out"
  printf '%s\n' "$out"
}

t "P9: a properly approved replan passes, and the new itinerary takes force"
  run_pv "$(replan_run)"
  expect_exit 0
  expect_out "PASS"

t "P9: a deviation that is not amend/replan/restart fails"
  run_pv "$(replan_run vibes)"
  expect_exit 1
  expect_out "is not one of amend/replan/restart"

t "P9: a deviation not recorded as human-approved fails"
  run_pv "$(replan_run replan observed)"
  expect_exit 1
  expect_out "human-approved by construction"

t "P9: a deviation with no approver fails"
  run_pv "$(replan_run replan human '')"
  expect_exit 1
  expect_out "no approved_by"

t "P9: a deviation naming an itinerary that does not exist fails"
  run_pv "$(replan_run replan human marc 9)"
  expect_exit 1
  expect_out "is not declared"

t "P11: a second itinerary left marked active fails — exactly one is in force"
  two="$TEST_TMP/two-active.yaml"
  sed 's/^    status: superseded$/    status: active/' "$(replan_run)" > "$two"
  run_pv "$two"
  expect_exit 1
  expect_out "two itineraries are marked active"

t "P11: an itinerary nobody confirmed is not a commitment"
  run_pv "$(broken '/^    confirmed_by: marc$/d')"
  expect_exit 1
  expect_out "records no confirmed_by"

# ---------------------------------------------------------------------------
# P10 — interruption is visible for free, and is the resumption signal
# ---------------------------------------------------------------------------

open_run() {
  local out; out=$(mktemp "$TEST_TMP/ledger.XXXXXX")
  { ledger_body=$(ledger 6); cat "$ledger_body"
    printf '  - node: build.build\n    entered: 2026-08-15T09:44:05Z\n'; } > "$out"
  printf '%s\n' "$out"
}

t "an entry with no completed is legal as the LAST entry — that is an interruption"
  run_pv "$(open_run)"
  expect_exit 0
  expect_out "in flight at build.build"

t "P6: an OPEN fork needs no recorded class — the decision has not been made yet"
  # Regression: this flagged every interruption at a fork as a violation, which
  # the transition-guard hook then turned into a blocked commit.
  openfork="$TEST_TMP/openfork.yaml"
  { cat "$(ledger 1)"; printf '  - node: spec.complexity-fork\n    entered: 2026-08-15T09:10:01Z\n'; } > "$openfork"
  run_pv "$openfork"
  expect_exit 0
  expect_no_out "records no input class"

t "P10: an entry with no completed that is NOT last is a hole in the ledger"
  run_pv "$(broken '0,/^    completed: 2026-08-15T09:30:00Z$/s///')"
  expect_exit 1
  expect_out "entered but never completed"

# ---------------------------------------------------------------------------
# The transition check — the primary enforcement, and it fails closed
# ---------------------------------------------------------------------------

t "--can-enter permits a legal next node"
  run_pv "$(ledger 19)" --can-enter build.phase-each
  expect_exit 0
  expect_out "PERMIT"

t "--can-enter REFUSES a node that is not a legal edge from here"
  run_pv "$(ledger 17)" --can-enter verify.verify-gate
  expect_exit 1
  expect_out "REFUSE"

t "--can-enter REFUSES a node that is not in the graph at all"
  run_pv "$(ledger 17)" --can-enter build.nonsense
  expect_exit 1
  expect_out "is not a node in the graph"

t "--can-enter REFUSES moving on while a node is still open"
  run_pv "$(open_run)" --can-enter build.phase-gate
  expect_exit 1
  expect_out "still open"

t "--can-enter permits resuming the node that is still open"
  run_pv "$(open_run)" --can-enter build.build
  expect_exit 0
  expect_out "PERMIT"

t "--can-enter REFUSES another iteration once the loop budget is used up"
  # One iteration done, ceiling of one. The ledger so far is legal — the point
  # is that the NEXT step is refused, not that the past was illegal.
  tight="$TEST_TMP/tight.yaml"
  sed 's/^      build.phase-each: 2$/      build.phase-each: 1/' "$(ledger 19)" > "$tight"
  run_pv "$tight"
  expect_exit 0
  run_pv "$tight" --can-enter build.build
  expect_exit 1
  expect_out "has used its ceiling"

t "--can-enter fails CLOSED when the ledger itself does not validate"
  # The check must never permit a step out of a state it cannot vouch for.
  run_pv "$(broken 's/^    next: spec.plan-gate$/    next: land.pr/')" --can-enter build.build
  expect_exit 1
  expect_out "REFUSE"

t "--can-enter on an empty ledger permits only a declared entry point"
  empty="$TEST_TMP/empty.yaml"; printf 'provenance:\n' > "$empty"
  run_pv "$empty" --can-enter spec.intake
  expect_exit 0
  expect_out "PERMIT"

t "--can-enter on an empty ledger REFUSES a node in the middle of the graph"
  run_pv "$TEST_TMP/empty.yaml" --can-enter build.build
  expect_exit 1
  expect_out "only a declared entry point may be entered"

# ---------------------------------------------------------------------------
# The entry lane — walked once per COMMAND, not once per work item
# ---------------------------------------------------------------------------
#
# The fixtures above are lifecycle-only, which is deliberate: a ledger written
# before Stage 2 still validates. These cases add the prologue, and what they
# are pinning is that it stays a PREAMBLE. If the prologue ever counted as a
# lifecycle transition, the second command run against an item would fail; if it
# counted for nothing at all, entry.dispatch-fork would be a way to reach any
# node in the graph from any other. Both directions are tested.

# prologue <command> <handoff> — one full pass down the entry chain, ending with
# the dispatch fork handing off to <handoff>.
prologue() {
  entry entry.context-check    state  printed    entry.discovery-check
  entry entry.discovery-check  state  fetched    entry.clean-tree-check
  entry entry.clean-tree-check state  clean      entry.slug-check
  entry entry.slug-check       state  resolved   entry.sync-check
  entry entry.sync-check       state  rebased    entry.branch-check
  entry entry.branch-check     state  read       entry.phase-gate
  entry entry.phase-gate       state  pass       entry.rules-check
  entry entry.rules-check      state  current    entry.dispatch-fork
  entry entry.dispatch-fork    config "$1"       "$2"
}

# A two-command item: /sparkle:task creates it, then /sparkle:plan plans it.
# Each command runs the whole prologue again — that is the shape being pinned.
two_commands() {
  local out; out=$(mktemp "$TEST_TMP/ledger.XXXXXX")
  { itinerary
    prologue task spec.intake
    entry spec.intake          state    created       spec.complexity-fork
    entry spec.complexity-fork observed level_2_plus  spec.plan
    prologue plan spec.plan
    entry spec.plan            state    phases_2      spec.plan-gate
  } > "$out"
  printf '%s\n' "$out"
}

t "a run with the prologue walked once per command passes"
  run_pv "$(two_commands)"
  expect_exit 0
  expect_out "PASS"

t "the prologue does not break lifecycle adjacency across a command boundary"
  # spec.complexity-fork recorded next=spec.plan, and nine prologue entries sit
  # between it and spec.plan. Judged against the last LIFECYCLE node, that is
  # exactly the edge it declared.
  run_pv "$(two_commands)"
  expect_no_out "P3"

t "the prologue's own chain is still checked link by link"
  run_pv "$(sed 's/^    next: entry.slug-check$/    next: entry.sync-check/' "$(two_commands)" > "$TEST_TMP/p1.yaml"; printf '%s\n' "$TEST_TMP/p1.yaml")"
  expect_exit 1
  expect_out "P3"

t "the dispatch fork may not hand off somewhere the item cannot go from where it is"
  # The hand-off is to learn.reflect, which IS a declared branch of the fork and
  # IS in the itinerary — so neither the fork's own edge check nor conformance
  # catches it. Only judging the hand-off against the last lifecycle node does,
  # and that is the check that stops the fork becoming a wormhole between lanes.
  { itinerary
    prologue task spec.intake
    entry spec.intake          state    created       spec.complexity-fork
    entry spec.complexity-fork observed level_2_plus  spec.plan
    prologue reflect learn.reflect
    entry learn.reflect         state    written       learn.rules-extract; } > "$TEST_TMP/p2.yaml"
  run_pv "$TEST_TMP/p2.yaml"
  expect_exit 1
  expect_out "recorded next=spec.plan but entry"

t "the prologue cannot be used to start an item in the middle of the lifecycle"
  { itinerary; prologue archive learn.rules-extract
    entry learn.rules-extract state promoted land.archive; } > "$TEST_TMP/p3.yaml"
  run_pv "$TEST_TMP/p3.yaml"
  expect_exit 1
  expect_out "the prologue is a way in, not a way past"

t "prologue nodes are not required to appear in the itinerary"
  # The itinerary is a template of the lifecycle path. The prologue is neither
  # optional nor a planning decision, so demanding it be listed would add nine
  # nodes per command to something a human is asked to approve.
  run_pv "$(two_commands)"
  expect_no_out "P8"

t "--require-complete does not demand the prologue, only the lifecycle"
  { cat "$(ledger)"; } > "$TEST_TMP/p4.yaml"
  run_pv "$TEST_TMP/p4.yaml" --require-complete
  expect_exit 0

t "a guard skipped on the condition the graph declares is legal"
  { itinerary
    entry entry.context-check state printed entry.discovery-check
    printf '  - node: entry.discovery-check\n'
    printf '    entered: 2026-08-15T09:00:00Z\n'
    printf '    completed: 2026-08-15T09:00:01Z\n'
    printf '    input: {class: state, result: skipped, skip_when: discovery_ran_this_session}\n'
    printf '    next: entry.clean-tree-check\n'; } > "$TEST_TMP/p5.yaml"
  run_pv "$TEST_TMP/p5.yaml"
  expect_exit 0
  expect_out "PASS"

t "P4: a guard skipped on a condition the graph does not declare fails"
  sed 's/skip_when: discovery_ran_this_session/skip_when: i_was_in_a_hurry/' \
    "$TEST_TMP/p5.yaml" > "$TEST_TMP/p6.yaml"
  run_pv "$TEST_TMP/p6.yaml"
  expect_exit 1
  expect_out "P4"

t "a halted invocation may be followed by another attempt"
  # entry.phase-gate failing routes to entry.halt-end. The work item has not
  # finished — it has not moved at all — so the next command must be able to
  # start its own prologue on top of it.
  { itinerary
    entry entry.context-check    state printed entry.discovery-check
    entry entry.discovery-check  state fetched entry.clean-tree-check
    entry entry.clean-tree-check state clean   entry.slug-check
    entry entry.slug-check       state resolved entry.sync-check
    entry entry.sync-check       state rebased entry.branch-check
    entry entry.branch-check     state read    entry.phase-gate
    entry entry.phase-gate       state fail    entry.halt-end
    entry entry.halt-end         state halted
    entry entry.context-check    state printed entry.discovery-check; } > "$TEST_TMP/p7.yaml"
  run_pv "$TEST_TMP/p7.yaml"
  expect_exit 0
  expect_out "PASS"

t "--require-complete is not satisfied by halting in the prologue"
  # entry.halt-end is an end node, but it is not one the itinerary committed to.
  # Treating it as the finish line would let any item declare itself done by
  # failing its own precondition check.
  run_pv "$TEST_TMP/p7.yaml" --require-complete
  expect_exit 1
  expect_out "has not reached an end node"

t "--can-enter permits re-entering the prologue after a completed lifecycle node"
  run_pv "$(ledger 17)" --can-enter entry.context-check
  expect_exit 0
  expect_out "PERMIT"

t "--can-enter REFUSES a hand-off the last lifecycle node does not lead to"
  # An item that has just forked to level_2_plus, with a completed prologue
  # sitting on top of it, asking to enter learn.reflect. That is a legal fork
  # branch and an itinerary node, so the refusal can only come from the
  # lifecycle-adjacency arm.
  { itinerary
    prologue task spec.intake
    entry spec.intake          state    created       spec.complexity-fork
    entry spec.complexity-fork observed level_2_plus  spec.plan
    prologue reflect learn.reflect; } > "$TEST_TMP/p8.yaml"
  run_pv "$TEST_TMP/p8.yaml" --can-enter learn.reflect
  expect_exit 1
  expect_out "not a legal edge out of spec.complexity-fork"

t "--can-enter still REFUSES starting a prologue while a node is open"
  # Resumption outranks the command boundary: an open node is the interruption,
  # and burying it under the next command's prologue would lose the signal.
  run_pv "$(open_run)" --can-enter entry.context-check
  expect_exit 1
  expect_out "is still open"

# ---------------------------------------------------------------------------
# Failing closed on unusable input
# ---------------------------------------------------------------------------

t "a ledger that does not parse fails rather than reporting an empty run"
  bad="$TEST_TMP/bad.yaml"; printf 'provenance:\n  - node: spec.intake\n   entered: x\n' > "$bad"
  run_pv "$bad"
  expect_exit 1
  expect_out "ledger line"

t "a missing task file is an error, not a pass"
  run_pv "$TEST_TMP/nope.md"
  expect_exit 2

t "a task file whose Workflow Provenance section has no yaml block is an error"
  noblock="$TEST_TMP/noblock.md"
  printf '# task\n\n## Workflow Provenance\n\nnothing here\n' > "$noblock"
  run_pv "$noblock"
  expect_exit 2

t "the ledger is read from a task file's Workflow Provenance section"
  taskfile="$TEST_TMP/task.md"
  { printf '# fix-auth\n\nSome prose.\n\n## Workflow Provenance\n\n```yaml\n'
    cat "$(ledger)"
    printf '```\n\n## Something After\n\nMore prose.\n'; } > "$taskfile"
  run_pv "$taskfile"
  expect_exit 0
  expect_out "PASS"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-67: --can-enter permits resuming the open FINAL budgeted iteration of a loop"
  # Ceiling of one; the one iteration was entered and interrupted. Resuming it is
  # not a second iteration.
  tight67="$TEST_TMP/tight67.yaml"
  sed 's/^      build.phase-each: 2$/      build.phase-each: 1/' "$(open_run)" > "$tight67"
  run_pv "$tight67" --can-enter build.build
  expect_exit 0
  expect_out "PERMIT"

t "BUG-67 control: with the same ceiling spent, a NEW iteration is still refused"
  tight67b="$TEST_TMP/tight67b.yaml"
  sed 's/^      build.phase-each: 2$/      build.phase-each: 1/' "$(ledger 19)" > "$tight67b"
  run_pv "$tight67b" --can-enter build.build
  expect_exit 1
  expect_out "has used its ceiling"

t "BUG-68: a CRLF ledger validates exactly like its LF original"
  crlf68="$TEST_TMP/crlf68.yaml"
  sed 's/$/\r/' "$(ledger)" > "$crlf68"
  run_pv "$crlf68" --require-complete
  expect_exit 0
  expect_out "complete"
  expect_no_out "P1"

t "BUG-68: a CRLF task file's ledger is extracted and validated"
  task68="$TEST_TMP/task68.md"
  { printf '# t\n\n## Workflow Provenance\n\n```yaml\n'; cat "$(open_run)"; printf '```\n'; } | sed 's/$/\r/' > "$task68"
  run_pv "$task68"
  expect_exit 0
  expect_out "in flight at build.build"

t "BUG-68: a CRLF graph parses exactly like its LF original"
  graph68="$TEST_TMP/graph68.yaml"
  sed 's/$/\r/' "$ROOT/graph/workflow-graph.yaml" > "$graph68"
  run_pv "$(ledger)" --graph "$graph68" --require-complete
  expect_exit 0

t "BUG-68 control: a CRLF ledger with a real violation still fails"
  crlf68b="$TEST_TMP/crlf68b.yaml"
  sed 's/$/\r/' "$(broken 's/^    next: spec.plan-gate$/    next: land.pr/')" > "$crlf68b"
  run_pv "$crlf68b"
  expect_exit 1
  expect_out "P3"

# ---------------------------------------------------------------------------
# Level 1 fast path (2026-09-27). The complexity fork used to send level_1 into
# build.phase-each, the full build loop, which /sparkle:task's fast path never
# enters. So a fast-path task could reach learn.reflect only by recording build
# and verify nodes that never ran: one Hello World run did exactly that and got
# through, the next refused to and was stopped at reflect. The fast path now
# has its own node, build.fast-path, whose edge goes to learn.reflect.
# ---------------------------------------------------------------------------

# l1_ledger <stage> — a Level 1 ledger (no itinerary: a Level 1 task has no plan
# to confirm) advanced to <stage>: intake | fork | fast | reflect | full.
l1_ledger() {
  local out="$TEST_TMP/l1-$1.$RANDOM.yaml"
  {
    printf 'provenance:\n'
    entry spec.intake state created spec.complexity-fork
    case "$1" in
      fork)         entry spec.complexity-fork observed level_1 build.fast-path ;;
      fast|reflect) entry spec.complexity-fork observed level_1 build.fast-path
                    entry build.fast-path state committed learn.reflect ;;
      full)         entry spec.complexity-fork observed level_1_full build.phase-each ;;
    esac
    [ "$1" = reflect ] && entry learn.reflect state written learn.rules-extract
    true
  } > "$out"
  printf '%s' "$out"
}

t "Level 1: intake -> fork -> build.fast-path -> learn.reflect is a legal path"
  run_pv "$(l1_ledger reflect)"
  expect_exit 0

t "Level 1: learn.reflect may be entered once build.fast-path is done"
  run_pv "$(l1_ledger fast)" --can-enter learn.reflect
  expect_exit 0
  expect_out "PERMIT"

t "Level 1: the fork's level_1 edge is build.fast-path"
  run_pv "$(l1_ledger fork)" --can-enter build.fast-path
  expect_exit 0
  expect_out "PERMIT"

t "Level 1: level_1 recorded against the old build.phase-each edge is a P12 mismatch"
  old="$TEST_TMP/l1-old.$RANDOM.yaml"
  { printf 'provenance:\n'
    entry spec.intake state created spec.complexity-fork
    entry spec.complexity-fork observed level_1 build.phase-each
  } > "$old"
  run_pv "$old"
  expect_exit 1
  expect_out "P12"

t "Level 1 --full: level_1_full takes the build loop, build.phase-each"
  run_pv "$(l1_ledger full)"
  expect_exit 0

t "Level 1 control: learn.reflect straight after spec.intake is still refused"
  # Where the 2026-09-27 run that refused to invent entries stood: the fork was
  # never recorded. The fix is a real route, not a shortcut past the fork.
  run_pv "$(l1_ledger intake)" --can-enter learn.reflect
  expect_exit 1
  expect_out "REFUSE"

# ---------------------------------------------------------------------------
# P7 on a Level 1 `--full` task: it has no itinerary, so no plan-time ceiling
# ---------------------------------------------------------------------------
#
# build.phase-each's budget is `plan:phase_count`, which only an itinerary can fix.
# `/sparkle:task --full` never runs /sparkle:plan, so before this its ledger failed P7
# ("no ceiling in force") the moment build.build was entered -- the 2026-10-28 E1a
# run reached that point once the guard let the dispatch through (ROADMAP.md Phase 96).
# The one case with a defined answer is a fork that recorded level_1_full: a single
# phase, ceiling 1. Every other item with no itinerary still has no ceiling.

# l1_full_run <phases-built> <fork-result> <end> — a ledger with no itinerary, where
# <end> is `open` (stop with the next phase's phase-each done, build.build not yet
# entered) or `done` (all phases built, phase-each closed on all_phases_complete).
l1_full_run() {
  local n="$1" result="$2" end="$3" i out
  out="$TEST_TMP/l1fr-$n-$result-$end.$RANDOM.yaml"
  {
    printf 'provenance:\n'
    entry spec.intake state created spec.complexity-fork
    if [ "$result" = level_1_full ]; then
      entry spec.complexity-fork observed level_1_full build.phase-each
    else
      entry spec.complexity-fork observed "$result" spec.plan
    fi
    for i in $(seq 1 "$n"); do
      entry build.phase-each observed continue build.build
      make_chain
      entry build.phase-gate human pass build.phase-each
    done
    if [ "$end" = open ]; then
      entry build.phase-each observed continue build.build
    else
      entry build.phase-each observed all_phases_complete verify.verify-gate
    fi
  } > "$out"
  printf '%s' "$out"
}

t "Level 1 --full: one phase built with no itinerary is inside the ceiling of 1"
  run_pv "$(l1_full_run 1 level_1_full done)"
  expect_exit 0
  expect_no_out "P7"

t "Level 1 --full: a second phase runs past the ceiling of 1"
  run_pv "$(l1_full_run 2 level_1_full done)"
  expect_exit 1
  expect_out "over the ceiling of 1"

t "Level 1 --full: --can-enter build.build is permitted for the first phase"
  run_pv "$(l1_full_run 0 level_1_full open)" --can-enter build.build
  expect_exit 0
  expect_out "PERMIT"

t "Level 1 --full: --can-enter build.build is refused once the one phase has been built"
  run_pv "$(l1_full_run 1 level_1_full open)" --can-enter build.build
  expect_exit 1
  expect_out "used its ceiling of 1"

t "control: an item with no itinerary whose fork was NOT level_1_full still has no ceiling"
  # Same shape, but the fork says level_2_plus. That item skipped /sparkle:plan, which
  # is exactly what the missing ceiling exists to catch.
  run_pv "$(l1_full_run 1 level_2_plus done)"
  expect_exit 1
  expect_out "no ceiling in force"

t "control: an itinerary's ceiling still wins over the single-phase default"
  # The Level 2 run fixes build.phase-each at 2 and builds two phases: still legal.
  run_pv "$(ledger)"
  expect_exit 0
  expect_no_out "over the ceiling"
