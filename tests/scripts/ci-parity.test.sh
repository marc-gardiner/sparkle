#!/usr/bin/env bash
# Tests for scripts/ci-parity.sh, the report of the `run:` commands in a project's GitHub
# workflows that /sparkle:build's verifier did not run (ROADMAP.md Phase 87, Wave 3b, "Drift and
# parity"; docs/quality-programme-design.md § Drift and CI parity). Report-only: exit 0 whatever it finds, 2 on
# bad input, never 1.
#
# The last block checks the wiring: the verifier runs the script and copies its `ci:` line,
# build's verifier step says the line never gates, and /sparkle:doctor runs scripts/quality-ci.sh --check.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PARITY="$REPO_ROOT/scripts/ci-parity.sh"

# new_proj -- a fresh project directory with an empty workflows directory; sets P and W.
new_proj() {
  P=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  W="$P/.github/workflows"
  mkdir -p "$W"
}

# wf <name> <content> -- writes a workflow file.
wf() { printf '%s\n' "$2" > "$W/$1"; }

# in_proj <args>... -- run the script from inside $P, the way the verifier runs it.
in_proj() { OUTPUT=$(cd "$P" && bash "$PARITY" "$@" 2>&1); STATUS=$?; }

STEPS='jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install
        run: npm ci
      - run: npm test'

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused"
  new_proj; in_proj --skip
  expect_exit 2
  expect_out "no override flags"

t "usage: --ran with no command is refused"
  new_proj; in_proj --ran
  expect_exit 2
  expect_out "--ran takes a command"

t "usage: an empty --ran is refused"
  new_proj; in_proj --ran ""
  expect_exit 2
  expect_out "--ran takes a command"

t "usage: --workflows naming a file, not a directory, is refused"
  new_proj; printf 'x\n' > "$P/file"
  in_proj --workflows file --ran "npm test"
  expect_exit 2
  expect_out "not a directory"

t "usage: a stray argument is refused"
  new_proj; in_proj npm
  expect_exit 2
  expect_out "unexpected argument"

# ---------------------------------------------------------------------------
# Nothing to compare is n/a, not an error
# ---------------------------------------------------------------------------

t "n/a: no workflows directory"
  P=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  in_proj --ran "npm test"
  expect_exit 0
  expect_out "ci: n/a — no .github/workflows directory"

t "n/a: an empty workflows directory"
  new_proj; in_proj --ran "npm test"
  expect_exit 0
  expect_out "ci: n/a — no workflow file"

t "n/a: workflows with no run: command"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - uses: actions/checkout@v4'
  in_proj --ran "npm test"
  expect_exit 0
  expect_out "ci: n/a — no run: command"

# ---------------------------------------------------------------------------
# The report
# ---------------------------------------------------------------------------

t "report: a CI command the verifier did not run is listed with its file and line; exit stays 0"
  new_proj; wf ci.yml "$STEPS"
  in_proj --ran "npm test"
  expect_exit 0
  expect_out "not run: .github/workflows/ci.yml:7  npm ci"
  expect_no_out "not run: .github/workflows/ci.yml:8"
  expect_out "ci: 1 of 2 workflow command(s) not run by the verifier"

t "report: every command the verifier ran is matched, 0 listed"
  new_proj; wf ci.yml "$STEPS"
  in_proj --ran "npm test" --ran "npm ci"
  expect_exit 0
  expect_no_out "not run:"
  expect_out "ci: 0 of 2"

t "report: no --ran at all lists every command, still exit 0"
  new_proj; wf ci.yml "$STEPS"
  in_proj
  expect_exit 0
  expect_out "ci: 2 of 2"

t "report: matching is exact after collapsing spaces (npm run test is not npm test)"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - run: npm   test
      - run: npm run test'
  in_proj --ran "  npm test "
  expect_out "ci: 1 of 2"
  expect_out "not run: .github/workflows/ci.yml:5  npm run test"

t "report: a | block gives one command per line, comments and blank lines dropped"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - name: Many
        run: |
          # set up

          npm run lint
          npm run typecheck
        env:
          CI: "1"
      - run: echo after'
  in_proj --ran "npm run lint"
  expect_out "not run: .github/workflows/ci.yml:9  npm run typecheck"
  expect_out "not run: .github/workflows/ci.yml:12  echo after"
  expect_no_out "set up"
  expect_no_out "CI:"
  expect_out "ci: 2 of 3"

t "report: a line ending in a backslash is joined to the next"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - run: |
          ./check.sh \
            --strict
          make'
  in_proj --ran "make"
  expect_out "not run: .github/workflows/ci.yml:5  ./check.sh --strict"
  expect_out "ci: 1 of 2"

t "report: a multi-line --ran is split into lines the same way"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - run: |
          npm run lint
          npm run typecheck'
  in_proj --ran $'npm run lint\nnpm run typecheck'
  expect_out "ci: 0 of 2"

t "report: a > block is one command, its lines joined"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - run: >-
          make
          all'
  in_proj --ran "make all"
  expect_out "ci: 0 of 1"

t "report: quoted values lose their quotes; a plain value loses its trailing comment"
  new_proj; wf ci.yml "jobs:
  a:
    steps:
      - run: \"echo \\\"hi\\\"\"
      - run: 'it''s'
      - run: npm test # the unit tests"
  in_proj --ran 'echo "hi"' --ran "it's" --ran "npm test"
  expect_out "ci: 0 of 3"

t "report: a plain value on the lines below run: is read"
  new_proj; wf ci.yml 'jobs:
  a:
    steps:
      - run:
          go vet ./...'
  in_proj
  expect_out "not run: .github/workflows/ci.yml:5  go vet ./..."

t "report: defaults.run (a mapping) and run-name are not commands"
  new_proj; wf ci.yml 'run-name: deploy by me
defaults:
  run:
    shell: bash
    working-directory: app
jobs:
  a:
    steps:
      - run: make'
  in_proj --ran make
  expect_no_out "shell"
  expect_no_out "deploy"
  expect_out "ci: 0 of 1"

t "report: a CRLF workflow is read"
  new_proj; printf 'jobs:\r\n  a:\r\n    steps:\r\n      - run: make crlf\r\n' > "$W/w.yml"
  in_proj --ran "make crlf"
  expect_out "ci: 0 of 1"

t "report: .yaml files are read too"
  new_proj; wf ci.yaml "$STEPS"
  in_proj --ran "npm test"
  expect_out "not run: .github/workflows/ci.yaml:7  npm ci"

t "report: --workflows points at another directory"
  new_proj; wf ci.yml "$STEPS"
  OUTPUT=$(bash "$PARITY" --workflows "$W" --ran "npm test" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "ci: 1 of 2"

t "report: a generated sparkle-quality-*.yml IS read, so its stale commands show"
  new_proj; wf sparkle-quality-per-pr.yml 'jobs:
  project-checks:
    steps:
      - name: tests
        run: |
          pytest -q'
  in_proj --ran "pytest"
  expect_out "not run: .github/workflows/sparkle-quality-per-pr.yml:6  pytest -q"

VERDICT_JOB='
  sparkle-verdict:
    steps:
      - name: verdict
        run: bash .sparkle-plugin/scripts/quality-ci-verdict.sh --ref main --base "$BASE_REF"
  after:
    steps:
      - run: make after'

t "report: a generated file's sparkle-verdict job is Sparkle's own step, and is not listed (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step)"
  new_proj; wf sparkle-quality-per-pr.yml "jobs:
  project-checks:
    steps:
      - name: tests
        run: |
          pytest -q$VERDICT_JOB"
  in_proj --ran "pytest -q"
  expect_no_out "quality-ci-verdict.sh"
  expect_out "not run: .github/workflows/sparkle-quality-per-pr.yml:13  make after"
  expect_out "ci: 1 of 2"

t "report: a job named sparkle-verdict in a project's own workflow is listed"
  new_proj; wf ci.yml "jobs:$VERDICT_JOB"
  in_proj --ran "make after"
  expect_out "not run: .github/workflows/ci.yml:5  bash .sparkle-plugin/scripts/quality-ci-verdict.sh"

t "report: a file ending inside a block still reports its last command"
  new_proj; printf 'jobs:\n  a:\n    steps:\n      - run: |\n          ./a.sh \\' > "$W/ci.yml"
  wf z.yml "$STEPS"
  in_proj --ran "npm test" --ran "npm ci"
  expect_out "not run: .github/workflows/ci.yml:5  ./a.sh"
  expect_out "ci: 1 of 3"

# ---------------------------------------------------------------------------
# Wiring: the verifier runs it, build says it never gates, doctor runs --check
# ---------------------------------------------------------------------------

VERIFIER="$REPO_ROOT/agents/build-verifier-agent.md"
STEP7="$REPO_ROOT/context/build-steps/integration-verification.md"
DOCTOR="$REPO_ROOT/commands/doctor.md"

t "wiring: the verifier runs scripts/ci-parity.sh"
  grep -qF 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-parity.sh' "$VERIFIER" && _ok || _no "agents/build-verifier-agent.md does not run the script"

t "wiring: the verifier's return carries the ci: line, outside the verdict"
  grep -qE '^ci: +<ci-parity.sh' "$VERIFIER" && _ok || _no "no ci: line in the return contract"
  grep -qF '`ci` never changes `verdict`' "$VERIFIER" && _ok || _no "the return contract does not keep ci out of the verdict"

t "wiring: build's verifier step says the ci: line is report-only"
  grep -qF '`ci:` is report-only' "$STEP7" && _ok || _no "integration-verification.md does not say ci: is report-only"

t "wiring: doctor runs quality-ci.sh --check (its generated CI check)"
  grep -qF 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --check' "$DOCTOR" && _ok || _no "commands/doctor.md does not run the validator"
  grep -qF 'generated-ci ....' "$DOCTOR" && _ok || _no "the generated CI line is missing from doctor's output format"

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-158 ---------------------------------------------------------------------------
# A quoted `run:` value followed by a YAML comment, `- run: "npm test" # unit tests`, means
# `npm test`. The parser saw a quote at the start but not at the end of the line, took the value
# for a quoted scalar running onto later lines, and kept `npm test" # unit tests` as the
# command: ci-parity then reported a command the verifier did run as "not run".

t "BUG-158: a double-quoted run value with a trailing comment matches the command the verifier ran"
  w=$(mktemp -d "$TEST_TMP/wf158.XXXXXX")
  printf 'jobs:\n  t:\n    steps:\n      - run: "npm test" # unit tests\n      - run: npm run lint\n' > "$w/ci.yml"
  run_cmd bash "$PARITY" --workflows "$w" --ran "npm test" --ran "npm run lint"
  expect_exit 0
  expect_out "ci: 0 of 2 workflow command(s) not run by the verifier"

t "BUG-158: a single-quoted one does too, and a # inside the quotes stays in the command"
  w=$(mktemp -d "$TEST_TMP/wf158.XXXXXX")
  printf "jobs:\n  t:\n    steps:\n      - run: 'echo a # b' # say it\n" > "$w/ci.yml"
  run_cmd bash "$PARITY" --workflows "$w" --ran "echo a # b"
  expect_exit 0
  expect_out "ci: 0 of 1 workflow command(s) not run by the verifier"

t "BUG-158 control: a quoted run value with no comment matches"
  w=$(mktemp -d "$TEST_TMP/wf158.XXXXXX")
  printf 'jobs:\n  t:\n    steps:\n      - run: "npm test"\n      - run: npm run lint # lint\n' > "$w/ci.yml"
  run_cmd bash "$PARITY" --workflows "$w" --ran "npm test" --ran "npm run lint"
  expect_exit 0
  expect_out "ci: 0 of 2 workflow command(s) not run by the verifier"
