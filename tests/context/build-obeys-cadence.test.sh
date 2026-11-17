#!/usr/bin/env bash
# Tests for build obeying each check's cadence (ROADMAP.md Phase 111, Wave 4, E3):
#
#   - the verifier runs the affected tests every phase; the full suite runs once, at /sparkle:verify,
#     and the verifier runs it only in the last phase of a task that drops verify (asked of
#     scripts/step-dropped.sh)
#   - /sparkle:verify runs the full suite before the browser run or the entry-point run, and a
#     failing one stops it
#   - backend latency is not run in build: no latency step in the verifier, no latency line in the
#     verifier's return
#   - the evals step passes --tag phase
#   - a check whose effective cadence is not per-phase is not run by the verifier
#
# The flow is prose, so these cases read the files that carry each rule. Each is paired with a
# row in tests/mutants/build-obeys-cadence.tsv that takes the rule's line out.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
S7="$REPO_ROOT/context/build-steps/integration-verification.md"
S7_EVALS="$REPO_ROOT/context/build-steps/evals.md"
VERIFIER="$REPO_ROOT/agents/build-verifier-agent.md"
VERIFY="$REPO_ROOT/commands/verify.md"

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "the verifier runs the affected tests every phase"
  OUTPUT=$(flat "$S7")
  expect_out 'Every phase runs the **affected tests**, per `${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`.'
  expect_out 'The **full suite** runs once per task, at `/sparkle:verify`'

t "the verifier runs the full suite only in the last phase of a task that drops verify, asked of step-dropped.sh"
  OUTPUT=$(flat "$S7")
  expect_out 'a task that drops `verify`: nothing later would run it, so the verifier runs the full suite in the task'"'"'s **last phase** instead'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh <repo> <slug> verify'
  expect_out 'Exit 0 (verify dropped) in the task'"'"'s last phase: `suite: full`.'
  expect_out 'for a task that drops `spec`, its one pass is its last phase'

t "the verifier's test run names which suite the verifier runs"
  OUTPUT=$(flat "$S7")
  expect_out '#### The test run (the affected tests; the full suite only when verify is dropped)'
  expect_out '`suite: affected`'
  expect_out '`suite: full`'
  expect_no_out 'run the **FULL suite ONCE** here'

t "the verifier's return says which suite it ran"
  OUTPUT=$(flat "$VERIFIER")
  expect_out 'suite: affected|full'
  expect_out '**suite** — `affected` or `full`'

t "the verifier runs no latency step, and says latency is read at /sparkle:verify"
  OUTPUT=$(flat "$S7")
  expect_out '#### Latency (not run in build)'
  expect_out 'a backend'"'"'s Apdex and a UI'"'"'s Core Web Vitals are read at `/sparkle:verify`'
  expect_no_out 'scripts/latency-apdex.sh'
  expect_no_out 'latency-apdex.sh'
  expect_no_out '`latency:` line from'

t "the verifier runs no latency step and returns no latency line"
  OUTPUT=$(flat "$VERIFIER")
  expect_no_out 'latency-apdex.sh'
  expect_no_out 'Run the **latency step**'
  case "$(tr -d '\r' < "$VERIFIER")" in
    *$'\nlatency:'*) _no "the return contract still has a latency: line" ;;
    *) _ok ;;
  esac

t "the evals step passes --tag phase, in the verifier's evals page and in the verifier"
  OUTPUT=$(flat "$S7_EVALS")
  expect_out 'runs `scripts/eval-run.sh --tag phase`, which decides everything'
  expect_out 'A project with no case tagged `phase` has every case counted, and the `evals:` line says so.'
  OUTPUT=$(flat "$VERIFIER")
  expect_out '`bash ${CLAUDE_PLUGIN_ROOT}/scripts/eval-run.sh --tag phase [--quality <quality>]'

t "the verifier runs a check only at its effective cadence, from the topology"
  OUTPUT=$(flat "$S7")
  expect_out 'the verifier runs a check only when that cadence is `per-phase`'
  expect_out 'scripts/quality-topology-check.sh --effective'
  expect_out '`skipped — runs <cadence>, not per phase`'
  expect_out 'put `skip: <steps>` (`sbom`, `evals`, `api`) in the verifier'"'"'s dispatch'

t "the verifier does not run a step the dispatch skips"
  OUTPUT=$(flat "$VERIFIER")
  expect_out 'The dispatch may carry `skip: <steps>`'
  expect_out 'Do not run a step it names'

t "/sparkle:verify runs the full suite before the browser run or the entry-point run, and a failing one stops it"
  OUTPUT=$(flat "$VERIFY")
  expect_out '## Run the full suite'
  expect_out 'Run it **before** the browser run or the entry-point run'
  expect_out 'Any other failing test **stops verify**'
  expect_out 'do not start the app, write no report and no capture'
  expect_out 'For a task slug in either run mode, run the full suite first (§ Run the full suite).'

t "/sparkle:verify takes the full suite's command from profile.md, as flake-scan.sh does"
  OUTPUT=$(flat "$VERIFY")
  expect_out '`.sparkle/profile.md` § Commands, the `### Full Suite` block'
