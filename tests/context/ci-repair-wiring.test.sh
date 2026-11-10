#!/usr/bin/env bash
# Tests for the prose that wires the CI repair route (ROADMAP.md Phase 93; docs/quality-programme-design.md
# § 58): /sparkle:go offers the repair on a failing check, /sparkle:build --ci-repair runs the one
# procedure in context/ci-repair.md, and that procedure is Step 7's fix loop with a capped count.
#
# The wiring is prose, so these cases read it. The behaviour of the gate and of the I9 ceiling is
# tested where the scripts are (tests/scripts/ci-repair-gate.test.sh, investigation-guard.test.sh).
# The last cases check the three places that say "3" agree.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GO="$REPO_ROOT/commands/go.md"
BUILD="$REPO_ROOT/commands/build.md"
CR="$REPO_ROOT/context/ci-repair.md"
GATE="$REPO_ROOT/scripts/ci-repair-gate.sh"
IVG="$REPO_ROOT/scripts/investigation-guard.sh"
TDD="$REPO_ROOT/agents/build-tdd-agent.md"
ROADMAP="$REPO_ROOT/ROADMAP.md"

section() { # section <file> <start-pattern> <stop-pattern>
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

t "go offers the repair under a failing checks line, naming the one command, for any task"
  OUTPUT=$(section "$GO" '^   [*][*]When the value starts `failing:`' '^   The twelfth column')
  expect_out 'offer the repair, and run it only on a yes'
  expect_out 'repair: /sparkle:build <slug> --ci-repair   (up to 3 attempts; context/ci-repair.md)'
  expect_out 'The command is the same for a task that keeps `spec` and one that drops it.'

t "go runs neither the gate nor gh for the repair, and does not poll"
  expect_out '`go` does not run the'
  expect_out 'Do not poll: the human'

t "only a failing value gets the offer"
  expect_out 'Only a `failing:` value gets the'
  expect_out '`pending` is waiting, not failing, and `unknown` is not claimed'

t "go's checks line stays a fact, not a step"
  OUTPUT=$(section "$GO" '^   The row.s eleventh column' '^   [*][*]When the value starts')
  expect_out 'It is a fact for the human, not a step'

t "build takes --ci-repair and diverts to the one procedure, running nothing else"
  OUTPUT=$(grep -a '^argument-hint:' "$BUILD")
  expect_out '[--ci-repair]'
  OUTPUT=$(tr -d '' < "$BUILD")
  expect_out 'IF it contains `--ci-repair`:'
  expect_out 'Follow ${CLAUDE_PLUGIN_ROOT}/context/ci-repair.md and'
  expect_out 'No other step of this command runs. A task that keeps `spec` and one that drops it alike.'
  expect_out 'pass its slug'

t "the procedure is Step 7's fix loop: same worker, same guard, a CI repair Trigger and its own slug"
  OUTPUT=$(tr -d '\r' < "$CR")
  expect_out '**It is Step 7'"'"'s fix loop, entered with a different failure.**'
  expect_out '`PHASE_SLUG: ci-repair-<slug>`'
  expect_out '`Trigger: CI repair <check names>`'
  expect_out 'scripts/investigation-guard.sh'
  expect_out '.sparkle/.test-logs/tdd-ci-repair-<slug>-iter-*.md'
  expect_out 'reproduce the check locally first'
  expect_out 'a root cause first'

t "the procedure asks the gate before and after, and obeys its exit codes"
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-repair-gate.sh --base origin/<pr_target>'
  expect_out 'ci-repair-gate.sh --base origin/<pr_target> --after <tip from step 2>'
  expect_out '`PROCEED attempt <n> of 3`'
  expect_out '`BLOCKED <kind> — you: <what the human has to do>`'
  expect_out '`NOTHING-TO-REPAIR <why>`'
  expect_out 'An unreadable state is never permission.'
  expect_out 'gh run view <run> --log-failed'

t "the count is the trailer, in git; the commit is new and the push is plain"
  expect_out 'Sparkle-CI-Repair: attempt <n> of 3 (<check names>)'
  expect_out 'the number of'
  expect_out 'commits on the branch carrying a `Sparkle-CI-Repair:` trailer'
  expect_out 'never `--amend`, never a rebase, never'
  expect_out '**Push with a plain `git push`**'
  expect_out '**Never force-push and never rewrite the pull request'"'"'s history.**'

t "the blocks are named, and the report leads with what the human does"
  OUTPUT=$(section "$CR" '^## Blocks' '^## What this does not do')
  expect_out '**The report'"'"'s first line says what the human has to do**'
  expect_out '`cap-spent`'
  expect_out '`outside-repo`'
  expect_out 'a missing secret, an outage'
  expect_out '`red-on-base`'
  expect_out '**destructive step**'
  expect_out 'stop *before* acting'

t "what is out of scope is written down"
  OUTPUT=$(section "$CR" '^## What this does not do' '^ZZZ')
  expect_out '**No merge-conflict repair.**'
  expect_out '**No autonomous polling or watching.**'
  expect_out '**No repair of a check that failed before the pull request existed.**'
  expect_out '**No spend accounting.**'
  expect_out 'Phase 43'

t "the TDD agent lists the CI repair trigger"
  OUTPUT=$(tr -d '\r' < "$TDD")
  expect_out '| CI repair <check names>]'
  expect_out 'or begin `CI repair`'

t "ROADMAP: Phase 93 has nothing open, and Phase 43 records that repair attempts join its ledger"
  OUTPUT=$(section "$ROADMAP" '^## Phase 93 ' '^## Phase 94 ')
  expect_no_out '- [ ]'
  expect_out ': done (19.26.0'
  OUTPUT=$(section "$ROADMAP" '^## Phase 43 ' '^## Phase 44 ')
  expect_out '**Count CI repair attempts in the same ledger when this is built.**'

# --- the cap is 3 in every place that says it -----------------------------------------------

t "the gate's cap, its trailer pattern, the guard's CI repair ceiling and the procedure agree on 3"
  gate_max=$(sed -nE 's/^MAX=([0-9]+)$/\1/p' "$GATE")
  gate_re=$(sed -nE "s/^TRAILER_RE='.* of ([0-9]+)'\$/\\1/p" "$GATE")
  ivg_ceil=$(sed -nE 's/.*"CI repair"\*\).*I9_CEIL\[\$loop\]=([0-9]+).*/\1/p' "$IVG")
  if [ "$gate_max" = 3 ] && [ "$gate_re" = 3 ] && [ "$ivg_ceil" = 3 ]; then _ok
  else _no "gate MAX=$gate_max, trailer 'of $gate_re', guard ceiling=$ivg_ceil; expected all 3"; fi
  OUTPUT=$(tr -d '\r' < "$CR")
  expect_out 'The cap is **three attempts per pull request**'
