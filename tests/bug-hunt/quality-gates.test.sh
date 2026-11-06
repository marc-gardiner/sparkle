#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 area B: the quality programme's file checks --
# scripts/taxonomy-lint.sh (T-005), scripts/quality-topology-check.sh (QT1),
# scripts/spec-gate.sh (universe_path) and scripts/ci-parity.sh (the CI parity report).
# Gated: see gate.sh. Each case asserts the CORRECT behaviour.

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

LINT="$BUGHUNT_ROOT/scripts/taxonomy-lint.sh"
TOPO="$BUGHUNT_ROOT/scripts/quality-topology-check.sh"
SPEC="$BUGHUNT_ROOT/scripts/spec-gate.sh"
PARITY="$BUGHUNT_ROOT/scripts/ci-parity.sh"

# --- BUG-155 ---------------------------------------------------------------------------
# T-005: a dimension quality.md raises to enforce needs a criterion whose **Verified by** names
# its checker, or says `n/a — <reason>`. The bare-n/a check is a case-sensitive regex
# (`^n/a[[:space:]]*(—|-|:)?[[:space:]]*$`), so `N/A` passes as if it were a checker's name,
# and so does `TBD`. The rule exists so "a bare n/a [does not hide] the reason a reviewer needs"
# (its own hint); the same shape was fixed in the investigation guard (BUG-115) and the
# adversarial guard's NO CANDIDATES line (BUG-111).

A11Y_Q="$TEST_TMP/q-a11y.md"
printf 'dimensions:\n  - id: accessibility\n    mode: enforce\n' > "$A11Y_Q"

# a11y_task <verified-by value> -- a spec task carrying one accessibility criterion.
a11y_task() {
  local f
  f=$(mktemp "$TEST_TMP/t155.XXXXXX")
  printf '# t\n\n## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n\n#### AC-VERIFY-1: pages are accessible\n- **Priority**: MUST\n- **Dimension**: accessibility\n- **Verified by**: %s\n- **Given** a page\n- **When** it loads\n- **Then** the axe pass reports no violation\n' "$1" > "$f"
  printf '%s' "$f"
}

t "BUG-155: '**Verified by**: N/A' fails T-005 like a bare n/a"
if ! bug_gate BUG-155; then
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "N/A")"
  expect_exit 1
  expect_out "T-005"
fi

t "BUG-155: '**Verified by**: TBD' fails T-005"
if ! bug_gate BUG-155; then
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "TBD")"
  expect_exit 1
  expect_out "T-005"
fi

t "BUG-155 control: a bare lowercase n/a already fails T-005"
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "n/a")"
  expect_exit 1
  expect_out "T-005"

t "BUG-155 control: a named checker passes T-005"
  run_cmd bash "$LINT" --quality "$A11Y_Q" "$(a11y_task "agents/e2e-walker-agent.md, its axe pass during /sparkle:verify")"
  expect_exit 0

# --- BUG-156 ---------------------------------------------------------------------------
# QT1 promises "the file has a `dimensions:` list (it may be empty)", but the shared parser
# (scripts/lib/quality-registry-parse.awk) only opens the list on a line that is exactly
# `dimensions:` plus spaces. `dimensions: []` -- YAML's own spelling of an empty list -- and
# `dimensions:   # none yet` read as no list at all, QT1 fails, and with it every reader that
# runs the check first: quality-lenses (so commit-guard C7), quality-evidence, quality-ci,
# taxonomy-lint T-005 and quality-profile.

t "BUG-156: 'dimensions: []' is an empty topology and passes"
if ! bug_gate BUG-156; then
  q="$TEST_TMP/q156a.md"; printf 'dimensions: []\n' > "$q"
  run_cmd bash "$TOPO" "$q"
  expect_exit 0
fi

t "BUG-156: 'dimensions:' followed by a comment is an empty topology and passes"
if ! bug_gate BUG-156; then
  q="$TEST_TMP/q156b.md"; printf 'dimensions:   # none yet\n' > "$q"
  run_cmd bash "$TOPO" "$q"
  expect_exit 0
fi

t "BUG-156 control: a bare 'dimensions:' passes"
  q="$TEST_TMP/q156c.md"; printf 'dimensions:\n' > "$q"
  run_cmd bash "$TOPO" "$q"
  expect_exit 0

# --- BUG-157 ---------------------------------------------------------------------------
# The universe_path line is matched with the bold optional on each side of the key, so
# `- **universe_path:** universe/main` (colon inside the bold, a common Markdown spelling) is
# taken as opting in. The value is then everything after the first colon, `** universe/main`,
# and the gate stops the build with "universe '** universe/main' does not exist".
# Whether nsm-validate is installed does not matter here: the case only asserts the closing
# `**` is not read as part of the path.

t "BUG-157: '**universe_path:** <path>' is read as <path>"
if ! bug_gate BUG-157; then
  d=$(mktemp -d "$TEST_TMP/sg.XXXXXX")
  mkdir -p "$d/.sparkle" "$d/universe/main"
  printf -- '- **universe_path:** universe/main\n' > "$d/.sparkle/sparkle-config.md"
  : > "$d/universe/main/rule.r1.md"
  run_cmd bash "$SPEC" --presence "$d"
  expect_no_out "** universe/main"
fi

t "BUG-157 control: '**universe_path**: <path>' is read as <path>"
  d=$(mktemp -d "$TEST_TMP/sg.XXXXXX")
  mkdir -p "$d/.sparkle" "$d/universe/main"
  printf -- '- **universe_path**: universe/main\n' > "$d/.sparkle/sparkle-config.md"
  : > "$d/universe/main/rule.r1.md"
  run_cmd bash "$SPEC" --presence "$d"
  expect_no_out "does not exist"

# --- BUG-158 ---------------------------------------------------------------------------
# A quoted `run:` value followed by a YAML comment, `- run: "npm test" # unit tests`, is valid
# and means `npm test`. The parser sees a quote at the start but not at the end of the line, so
# it treats the value as a quoted scalar running onto later lines and keeps
# `npm test" # unit tests` as the command. ci-parity then reports a command Step 7 did run as
# "not run". Report-only, but it is the report's one job.

t "BUG-158: a quoted run value with a trailing comment matches the command Step 7 ran"
if ! bug_gate BUG-158; then
  wf=$(mktemp -d "$TEST_TMP/wf.XXXXXX")
  printf 'jobs:\n  t:\n    steps:\n      - run: "npm test" # unit tests\n      - run: npm run lint\n' > "$wf/ci.yml"
  run_cmd bash "$PARITY" --workflows "$wf" --ran "npm test" --ran "npm run lint"
  expect_exit 0
  expect_out "ci: 0 of 2 workflow command(s) not run by Step 7"
fi

t "BUG-158 control: a quoted run value with no comment matches"
  wf=$(mktemp -d "$TEST_TMP/wf.XXXXXX")
  printf 'jobs:\n  t:\n    steps:\n      - run: "npm test"\n      - run: npm run lint # lint\n' > "$wf/ci.yml"
  run_cmd bash "$PARITY" --workflows "$wf" --ran "npm test" --ran "npm run lint"
  expect_exit 0
  expect_out "ci: 0 of 2 workflow command(s) not run by Step 7"

# --- BUG-160 ---------------------------------------------------------------------------
# `--propose <surfaces>` with no `--covered` -- the call context/ignite/quality-topology.md
# makes whenever the probe printed `covered: (none)` -- reaches `${#COV_BY[@]}` on an
# associative array that was declared but never assigned. Under `set -u` that is an unbound
# variable: bash abandons the whole top-level `if` block before its `exit 0` and carries on
# with the next command, the file check. So the "ready to paste" proposal is followed by the
# effective-topology summary and a VERDICT line, and the exit code is the file check's: 1 when
# the current directory's .sparkle/quality.md fails, although --propose "reads no quality.md".
# Came in with --covered (7a9b638); the existing tests assert substrings, which the extra lines
# do not disturb.

t "BUG-160: --propose with no --covered prints only the proposal and ignores the cwd's quality.md"
if ! bug_gate BUG-160; then
  d=$(mktemp -d "$TEST_TMP/prop.XXXXXX")
  mkdir -p "$d/.sparkle"
  printf 'dimensions:\n  - id: nope\n    mode: enforce\n' > "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$TOPO" --propose ui 2>&1); STATUS=$?
  expect_exit 0
  expect_out "  - id: accessibility"
  expect_no_out "VERDICT"
  expect_no_out "unbound variable"
fi

t "BUG-160 control: with --covered the same call prints only the proposal"
  d=$(mktemp -d "$TEST_TMP/prop.XXXXXX")
  mkdir -p "$d/.sparkle"
  printf 'dimensions:\n  - id: nope\n    mode: enforce\n' > "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$TOPO" --propose ui --covered diff-coverage=.coveragerc 2>&1); STATUS=$?
  expect_exit 0
  expect_out "  - id: accessibility"
  expect_no_out "VERDICT"
