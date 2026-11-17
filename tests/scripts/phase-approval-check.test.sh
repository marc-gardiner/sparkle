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
#   5. A task file with NO Implementation Roadmap passes only when Scout's approved graph says
#      the task drops spec (read from the repository the check runs in, by the task file's
#      slug and feature). A graph that keeps spec, no graph entry, or an unreadable graph fails:
#      a task that keeps spec owes a roadmap, and its own file's word is no proof.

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

# mk_graph_repo <dropped> [<slug>] -- a repo whose metadata branch (its first branch, named in
# origin/HEAD's sparkle-config.md) holds Scout's graph for feature feat-x with one entry, <slug>
# (default demo), whose dropped list is <dropped>. Sets GR. "" gives a repo with no graph at all.
mk_graph_repo() {
  local b
  GR=$(mk_repo)
  b=$(git -C "$GR" symbolic-ref --short HEAD)
  mkdir -p "$GR/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$b" > "$GR/.sparkle/sparkle-config.md"
  if [ -n "$1" ]; then
    printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: %s\n    dropped: %s\n---\n\n# Feature\n' "${2:-demo}" "$1" \
      > "$GR/.sparkle/roadmap/feat-x.md"
  fi
  git -C "$GR" add -A; git -C "$GR" commit -qm graph
  set_origin_head "$GR" "$b"
}
# roadmapless <name> -- a task file with no Implementation Roadmap, a tmp copy as the gates make
# (outside the repo, named for the gate), whose frontmatter names slug demo and feature feat-x.
roadmapless() {
  TASK="$TEST_TMP/$1.gate.md"
  printf -- '---\nslug: demo\nfeature: feat-x\nstatus: INITIALIZED\n---\n\n# demo\n\n## Task Description\n\nFix it.\n' > "$TASK"
}
# run_in <repo> <args>... -- the check, run from <repo> the way a build session runs it.
run_in() {
  local repo="$1"; shift
  OUTPUT=$(cd "$repo" && bash "$PAC" "$@" 2>&1)
  STATUS=$?
}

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

# commands/build.md § The phase gate, its ledger fill: a gate asked again keeps the earlier answer after the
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

t "no Implementation Roadmap: passes when Scout's graph drops spec for the task"
  mk_graph_repo "[spec: a one-file fix]"
  roadmapless nr1
  run_in "$GR" "$TASK"
  expect_exit 0
  expect_out "graph drops spec for demo"

t "no Implementation Roadmap: FAILS when Scout's graph keeps spec for the task"
  mk_graph_repo "[]"
  roadmapless nr2
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "
  expect_out "keeps spec"

t "no Implementation Roadmap: a graph that drops other steps but not spec still fails"
  mk_graph_repo "[adversarial: a rename; verify: no UI]"
  roadmapless nr3
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "

t "no Implementation Roadmap: spec dropped with no reason is not dropped"
  mk_graph_repo "[spec:]"
  roadmapless nr4
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "

t "no Implementation Roadmap: no graph at all fails closed"
  mk_graph_repo ""
  roadmapless nr5
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "

t "no Implementation Roadmap: the task file's own dropped: line is not proof"
  mk_graph_repo "[]"
  roadmapless nr6
  sed -i 's/^feature: feat-x$/feature: feat-x\ndropped: [spec: claimed in the file]/' "$TASK"
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "

t "no Implementation Roadmap: a graph with no entry for the task is no proof, even when the file claims spec dropped"
  mk_graph_repo "[spec: a one-file fix]" some-other-task
  roadmapless nr6b
  sed -i 's/^feature: feat-x$/feature: feat-x\ndropped: [spec: claimed in the file]/' "$TASK"
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "
  expect_out "no entry for demo"

t "no Implementation Roadmap: a task file naming no feature fails closed"
  mk_graph_repo "[spec: a one-file fix]"
  roadmapless nr7
  sed -i '/^feature: /d' "$TASK"
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "  spec: "

t "no Implementation Roadmap: a repo with no origin/HEAD cannot read the graph, so it fails"
  mk_graph_repo "[spec: a one-file fix]"
  git -C "$GR" symbolic-ref --delete refs/remotes/origin/HEAD
  roadmapless nr8
  run_in "$GR" "$TASK"
  expect_exit 1
  expect_out "Scout's graph was not read"

t "no Implementation Roadmap: a CRLF task file reads its slug and feature"
  mk_graph_repo "[spec: a one-file fix]"
  roadmapless nr9
  sed -i 's/$/\r/' "$TASK"
  run_in "$GR" "$TASK"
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

t "--all-built: no Implementation Roadmap on a task that drops spec is left to the caller's git check"
  mk_graph_repo "[spec: a one-file fix]"
  roadmapless nr10
  run_in "$GR" "$TASK" --all-built
  expect_exit 0
  expect_out "no Implementation Roadmap"

# --- --deviations: the facts "Where it deviated" starts from -----------------------------
#
# The flag prints facts from the task file alone and checks nothing: phases planned, phases built,
# and each gate answer that was changes-requested with its note. /sparkle:close pastes the lines
# into the PR body and pr-body-guard.sh --task (its deviations check) checks they are still there. Pinned hardest:
# the gate's checks are not touched by it, and the lines are the file's facts, not a verdict.

t "deviations: counts planned and built phases, from the file alone"
  task d1 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell\n- [ ] Phase 3: wave' \
    "$(block 1 "$APPROVED")"$'\n'"$(block 2 "$APPROVED")"
  run_check --deviations "$TASK"
  expect_exit 0
  expect_out "- phases planned: 3"
  expect_out "- phases built: 2"
  expect_no_out "gate:"

t "deviations: prints each changes-requested answer, the earlier ones and the current one, with notes"
  task d2 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell' \
    "$(block 1 '{verdict: approved, by: human, at: 2026-10-29T11:00:00Z, earlier: "changes-requested at 2026-10-29T10:00:00Z: rename it; changes-requested at 2026-10-29T10:30:00Z: add a test"}')"$'\n'"$(block 2 '{verdict: changes-requested, by: human, at: 2026-10-30T09:00:00Z, note: "handle empty input"}')"
  run_check --deviations "$TASK"
  expect_exit 0
  expect_out "- phase 1 gate: changes-requested at 2026-10-29T10:00:00Z: rename it"
  expect_out "- phase 1 gate: changes-requested at 2026-10-29T10:30:00Z: add a test"
  expect_out "- phase 2 gate: changes-requested at 2026-10-30T09:00:00Z: handle empty input"

t "deviations: a gate approved first time prints no gate line, pending included"
  task d3 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell' \
    "$(block 1 "$APPROVED")"$'\n'"$(block 2 '{verdict: pending}')"
  run_check --deviations "$TASK"
  expect_exit 0
  expect_no_out "gate:"

t "deviations: it prints for a task the evidence, approved and all-built checks would fail, and does not judge it"
  task d4 $'- [x] Phase 1: greet\n- [x] Phase 2: farewell' "$(block 1 '{verdict: pending}')"
  run_check "$TASK"
  expect_exit 1
  run_check --deviations "$TASK"
  expect_exit 0
  expect_out "- phases planned: 2"
  expect_no_out "FAIL"
  expect_no_out "PASS"

t "deviations: the template's example block is not a phase and prints nothing"
  task d5 $'- [x] Phase 1: greet' "$(block 1 "$APPROVED")"$'\n- phase: [N]\n  phase_gate: {verdict: changes-requested, at: x, note: "example"}'
  run_check --deviations "$TASK"
  expect_exit 0
  expect_no_out "example"

t "deviations: a task with no Implementation Roadmap prints zero phases and exits 0"
  roadmapless d6
  run_check --deviations "$TASK"
  expect_exit 0
  expect_out "- phases planned: 0"
  expect_out "- phases built: 0"

t "deviations usage: a missing task file exits 2"
  run_check --deviations "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "not found"

t "deviations usage: no task file exits 2"
  run_check --deviations
  expect_exit 2
  expect_out "usage"

t "deviations usage: it takes no other flag"
  task d7 '- [x] Phase 1: greet' "$(block 1 "$APPROVED")"
  run_check --deviations --all-built "$TASK"
  expect_exit 2

t "deviations twin: the approved check still blocks changes-requested, with the flag added to the script"
  task d8 $'- [x] Phase 1: greet' "$(block 1 '{verdict: changes-requested, by: human, at: 2026-10-29T10:00:00Z, note: "rename it"}')"
  run_check "$TASK"
  expect_exit 1
  expect_out "  approved: "
