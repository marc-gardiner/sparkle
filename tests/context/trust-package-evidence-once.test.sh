#!/usr/bin/env bash
# The PR states its evidence once (output-cleanup batch, D2 and D4). The trust package is where the
# evidence is; Verification points at it; "Where it deviated" opens with lines printed from the task
# file; the profile of the whole project is not in the task PR.
#
# The wiring is prose, so these cases read it. The scripts it leans on have their own tests:
# tests/scripts/pr-body-guard.test.sh (the mandatory, trust-package and deviations checks), phase-approval-check.test.sh (--deviations) and
# quality-evidence.test.sh (the fold). Each case here is paired with a row in
# tests/mutants/output-cleanup-t.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TP="$REPO_ROOT/context/close/trust-package.md"
MP="$REPO_ROOT/context/close/merge-and-pr.md"
PC="$REPO_ROOT/context/pr-conventions.md"
CL="$REPO_ROOT/commands/close.md"
VA="$REPO_ROOT/agents/build-verifier-agent.md"
S10="$REPO_ROOT/context/build-steps/update-sparkle-files.md"
TT="$REPO_ROOT/templates/task-template.md"

STATUS=0

# --- the trust package: one line for the evidence the build already settled -------------------

t "the trust package has no hand-written Tests or Standards bullet: the Quality lines cover them"
  OUTPUT=$(tr -d '\r' < "$TP")
  expect_no_out '- **Tests** —'
  expect_no_out '- **Standards** —'
  expect_no_out '- **Mutation** —'
  expect_no_out '- **Adversarial tests** —'

t "one line folds mutation and adversarial tests, and quotes the runner's own summary line"
  expect_out '- **Mutation and adversarial tests** —'
  expect_out '`runner_summary`, verbatim>" (`build-verifier-agent`, phase <N>).'

t "the template keeps E2E, Spec criteria, Spec and Human gates"
  expect_out '- **E2E** —'
  expect_out '- **Spec criteria** —'
  expect_out '- **Spec** —'
  expect_out '- **Human gates** —'

t "a marked place for per-criterion lines is a comment, so no body check reads it as an unfilled placeholder"
  expect_out '<!-- per-criterion lines, pasted from a script, go here -->'

t "the Quality description says what folds and that a dropped step never does"
  expect_out 'Dimensions that did not apply to the change fold into one line'
  expect_out 'A skip caused by a'

# --- D4: the profile is not in the task PR ----------------------------------------------------

t "the trust package no longer runs the project profile or carries its subsection"
  expect_no_out 'quality-profile.sh'
  expect_no_out '### Sparkle profile'
  expect_no_out '<details>'

t "the trust package still prints the Quality bullet through quality-evidence.sh --render"
  expect_out 'quality-evidence.sh --render "$TASK_FILE"'

# --- the raw evidence: the verifier's own line, carried into the ledger -------------------------

t "the verifier returns the test runner's own summary line, beside its structured counts"
  OUTPUT=$(tr -d '\r' < "$VA")
  expect_out 'runner_summary: "<the test command'"'"'s own final summary line, quoted verbatim'

t "the Trust Ledger block and the task template carry runner_summary"
  OUTPUT=$(tr -d '\r' < "$S10")
  expect_out 'runner_summary: "<the verifier'"'"'s runner_summary line, verbatim>"'
  OUTPUT=$(tr -d '\r' < "$TT")
  expect_out 'runner_summary: "[the test runner'"'"'s own last line, verbatim]"'

# --- Verification points at the package; Where it deviated opens with the task file's facts -------

t "pr-conventions: on a Sparkle PR, Verification points at the trust package"
  OUTPUT=$(tr -d '\r' < "$PC")
  expect_out '**`Verification` points at the trust package.**'
  expect_out '"See Trust package below"'

t "pr-conventions: Where it deviated opens with lines printed from the task file, checked by the deviations check"
  expect_out '**It opens with facts printed from the task file, not written.**'
  expect_out 'phase-approval-check.sh --deviations <task-file>'
  expect_out '- **Also blocking (`deviations`)**, only with `--task <task-file>`'

t "pr-conventions: the evidence-class list names the single mutation and adversarial line"
  expect_out '**Mutation and adversarial tests** (with the test runner'"'"'s own summary line, quoted)'

t "close runs --deviations and pastes the lines at the top of Where it deviated"
  OUTPUT=$(tr -d '\r' < "$MP")
  expect_out 'phase-approval-check.sh" --deviations "$TASK_FILE"'
  expect_out 'Paste what it printed at the top of `## Where it deviated`, word for word'

t "close's guard call passes --task beside --require-trust-package"
  expect_out 'pr-body-guard.sh" --require-trust-package --task "$TASK_FILE" "$BODY_FILE"'

t "close's template Verification is the pointer, with no author-written claim bullet"
  expect_out 'See Trust package below.'
  expect_no_out '- ✅ [claim]'

t "commands/close.md's PR Conventions names the --task flag and the deviation lines"
  OUTPUT=$(tr -d '\r' < "$CL")
  expect_out 'pr-body-guard.sh --require-trust-package --task <the task file>'
  expect_out 'phase-approval-check.sh --deviations'
