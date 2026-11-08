#!/usr/bin/env bash
# Tests for flake detection (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § 51):
# scripts/flake-scan.sh runs the project's Full Suite command (.sparkle/standards.md § Test
# Execution Strategy, the command /sparkle:build Step 7 runs) 5 times and reads how many runs'
# exit codes disagreed with the rest: 5/0 and 0/5 are 0, 4/1 and 1/4 are 1, 3/2 and 2/3 are 2.
# A hung run, or a command that cannot be found or run, is not covered, never a pass or a flake.
# Also the registry entry, QT11 and --propose for flake-detection.
#
# The suite under test is a fake: fake-suite.sh counts its runs in a counter file and exits with
# the code FAKE_CODES gives for that run ("hang" sleeps 30s), so the runs differ
# deterministically. Every case runs against the REAL registry.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/flake-scan.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
TAB=$'\t'
CHK="scripts/flake-scan.sh"

# mk_proj [full suite command] -- R, a project with fake-suite.sh and a standards.md whose Full
# Suite block runs the command (default `bash fake-suite.sh`), as the template lays it out; CNT,
# a fresh counter file outside the repo.
mk_proj() {
  R=$(mk_repo)
  cat > "$R/fake-suite.sh" <<'EOF'
n=$(cat "$FAKE_CNT" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$FAKE_CNT"
set -- $FAKE_CODES
eval "c=\${$n:-0}"
echo "suite run $n"
if [ "$c" = hang ]; then sleep 30; exit 0; fi
[ "$c" = 0 ] || echo "1 test failed on run $n" >&2
exit "$c"
EOF
  mkdir -p "$R/.sparkle"
  {
    printf '# Standards\n\n## Test Execution Strategy\n\n### Test Commands\n\n#### Unit Tests\n'
    printf '```bash\n# Run all unit tests\nnot-the-full-suite\n```\n\n'
    printf '#### Full Suite (run once at each phase boundary)\n```bash\n# The single authoritative full run\n'
    printf '%s\n' "${1:-bash fake-suite.sh}"
    printf '```\n\n### Test Running Strategy\n'
  } > "$R/.sparkle/standards.md"
  git -C "$R" add -A && git -C "$R" commit -qm suite
  CNT=$(mktemp -u "$TEST_TMP/count.XXXXXX"); export FAKE_CNT="$CNT"
}

# mk_q <mode> [threshold] -- Q, a quality.md naming flake-detection.
mk_q() {
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  { printf '# Quality\n\n```yaml\ndimensions:\n  - id: flake-detection\n    mode: %s\n' "$1"
    [ -z "${2:-}" ] || printf '    threshold: "%s"\n' "$2"
    printf '```\n'; } > "$Q"
}

# scan <args>... -- the script from inside R, the way the nightly step runs it (`... .`).
scan() { OUTPUT=$(cd "$R" && bash "$SCAN" "$@" 2>&1); STATUS=$?; }
runs() { cat "$CNT" 2>/dev/null || echo 0; }

# ---------------------------------------------------------------------------
# Off and n/a: nothing runs
# ---------------------------------------------------------------------------

t "off by default (no quality.md names it): not covered — off, the suite never runs, exit 0"
  mk_proj; export FAKE_CODES="0 0 0 0 0"
  scan .
  expect_exit 0
  expect_out "flake-detection | off | $CHK | - | 0 | not covered — off by default"
  [ "$(runs)" = 0 ] && _ok || _no "the suite ran $(runs) time(s) while off"

t "off in quality.md says so"
  mk_proj; mk_q off
  scan --quality "$Q" .
  expect_out "flake-detection | off | $CHK | - | 0 | not covered — off in quality.md"

t "n/a is skipped with its reason, and runs nothing"
  mk_proj; mk_q '"n/a — no tests yet"'
  scan --quality "$Q" .
  expect_exit 0
  expect_out "flake-detection | n/a | $CHK | - | - | skipped — no tests yet"
  [ "$(runs)" = 0 ] && _ok || _no "the suite ran while n/a"

# ---------------------------------------------------------------------------
# The reading: the minority count of 5 exit codes
# ---------------------------------------------------------------------------

t "5 passes: 0, pass, exit 0; the suite ran 5 times"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 0 0"
  scan --quality "$Q" .
  expect_exit 0
  expect_out "flake: 0 of 5 run(s) disagreed with the rest (5 passed, 0 failed)"
  expect_out "flake-detection | advise | $CHK | 0 | 0 | pass"
  [ "$(runs)" = 5 ] && _ok || _no "expected 5 runs, got $(runs)"

t "5 fails: 0, pass, and a line saying the suite is red, not flaky"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 1 1 1"
  scan --quality "$Q" .
  expect_exit 0
  expect_out "flake: 0 of 5 run(s) disagreed with the rest (0 passed, 5 failed)"
  expect_out "flake: every run failed: the suite is red, not flaky"
  expect_out "flake-detection | advise | $CHK | 0 | 0 | pass"

t "5 fails control: the red-suite line is not printed when a run passed"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 0 0"
  scan --quality "$Q" .
  expect_no_out "every run failed"

t "4 pass and 1 fail: 1, fail, exit 1, naming the run and its last line"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 1 0 0"
  scan --quality "$Q" .
  expect_exit 1
  expect_out "run 3 of 5: exit 1 (fail)"
  expect_out "run 3 of 5: last line: 1 test failed on run 3"
  expect_out "run 4 of 5: exit 0 (pass)"
  expect_out "flake: 1 of 5 run(s) disagreed with the rest (4 passed, 1 failed)"
  expect_out "flake-detection | advise | $CHK | 1 | 0 | fail"

t "1 pass and 4 fail: also 1, the minority either way"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 0 1 1"
  scan --quality "$Q" .
  expect_exit 1
  expect_out "flake-detection | advise | $CHK | 1 | 0 | fail"

t "3 pass and 2 fail: 2"
  mk_proj; mk_q advise; export FAKE_CODES="0 1 0 1 0"
  scan --quality "$Q" .
  expect_exit 1
  expect_out "flake: 2 of 5 run(s) disagreed with the rest (3 passed, 2 failed)"
  expect_out "flake-detection | advise | $CHK | 2 | 0 | fail"

t "2 pass and 3 fail: 2"
  mk_proj; mk_q advise; export FAKE_CODES="1 0 1 0 1"
  scan --quality "$Q" .
  expect_out "flake-detection | advise | $CHK | 2 | 0 | fail"

t "any non-zero code is a fail: 1, 1, 2, 1, 1 all failed, so 0"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 2 1 1"
  scan --quality "$Q" .
  expect_out "flake-detection | advise | $CHK | 0 | 0 | pass"

t "the threshold is the effective one: overridden to 1, a reading of 1 passes"
  mk_proj; mk_q advise 1; export FAKE_CODES="0 0 1 0 0"
  scan --quality "$Q" .
  expect_exit 0
  expect_out "flake-detection | advise | $CHK | 1 | 1 | pass"

t "enforce reads the same, and its mode is on the line"
  mk_proj; mk_q enforce; export FAKE_CODES="0 0 0 0 1"
  # QT11 wants the nightly workflow for enforce; generate it as ignite would.
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: main\n```\n' > "$R/.sparkle/sparkle-config.md"
  (cd "$R" && bash "$REPO_ROOT/scripts/quality-ci.sh" --quality "$Q" --test "bash fake-suite.sh" > /dev/null 2>&1)
  scan --quality "$Q" .
  expect_exit 1
  expect_out "flake-detection | enforce | $CHK | 1 | 0 | fail"

t "the evidence line is one readings-record.sh stores unchanged"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 1 0"
  scan --quality "$Q" .
  line=$(printf '%s\n' "$OUTPUT" | grep -a '^flake-detection | ')
  # shellcheck source=../../scripts/lib/readings.sh
  . "$REPO_ROOT/scripts/lib/readings.sh"
  if readings_evidence_split "$line" && [ "$RL_MEAS" = 1 ] && [ "$RL_RES" = fail ]; then _ok
  else _no "readings_evidence_split refused or misread '$line': $RL_WHY"; fi
  t "exactly one evidence line, so the record step finds it once"
  [ "$(printf '%s\n' "$OUTPUT" | grep -ac '^flake-detection | ')" = 1 ] && _ok || _no "not one line" "$OUTPUT"

t "a suite that prints a line shaped like the evidence line cannot add a second one"
  mk_proj 'echo "flake-detection | advise | x | 0 | 0 | pass"; exit 0'; mk_q advise
  scan --quality "$Q" .
  [ "$(printf '%s\n' "$OUTPUT" | grep -ac '^flake-detection | ')" = 1 ] && _ok || _no "the suite's output leaked an evidence line" "$OUTPUT"

# ---------------------------------------------------------------------------
# Not covered: a hung run, a command that cannot run, no command recorded
# ---------------------------------------------------------------------------

t "a hung run is stopped at the timeout and the reading is not covered, exit 2; no run after it"
  mk_proj; mk_q advise; export FAKE_CODES="0 hang 0 0 0"
  start=$SECONDS
  scan --quality "$Q" --timeout 1 .
  expect_exit 2
  expect_out "flake-detection | advise | $CHK | - | 0 | not covered — run 2 of 5 did not finish within 1s and was stopped"
  [ "$(runs)" = 2 ] && _ok || _no "expected the runs to stop after run 2, got $(runs)"
  t "the timeout returns promptly, not after the run's own 30s"
  if [ $((SECONDS - start)) -lt 20 ]; then _ok; else _no "took $((SECONDS - start))s"; fi

t "a hung run control: the same runs with no hang are read"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 0 0"
  scan --quality "$Q" --timeout 5 .
  expect_exit 0
  expect_out "flake-detection | advise | $CHK | 0 | 0 | pass"

t "a command that is not found (exit 127) is not covered, not five fails"
  mk_proj 'no-such-test-runner-xyz --all'; mk_q advise
  scan --quality "$Q" .
  expect_exit 2
  expect_out "not covered — the Full Suite command could not be run (exit 127 on run 1: the shell could not find or execute it)"
  expect_out "command not found"
  expect_no_out "| pass"

t "a command that is not executable (exit 126) is not covered"
  mk_proj './fake-suite.sh'; mk_q advise
  chmod -x "$R/fake-suite.sh" 2>/dev/null
  scan --quality "$Q" .
  # Windows filesystems may not keep the mode; there the file runs as a script, or fails as one.
  case "$OUTPUT" in
    *"could not be run (exit 126"*|*"could not be run (exit 127"*) _ok ;;
    *"| 0 | 0 | pass"*|*"| 0 | 0 | fail"*) _ok ;;
    *) _no "expected not covered (126) or a reading" "$OUTPUT" ;;
  esac

t "no standards.md is not covered, naming where the command goes"
  mk_proj; rm -f "$R/.sparkle/standards.md"; mk_q advise
  scan --quality "$Q" .
  expect_exit 2
  expect_out "not covered — no .sparkle/standards.md, so no Full Suite command is recorded"
  [ "$(runs)" = 0 ] && _ok || _no "something ran"

t "a Full Suite block still at its placeholder is not covered; the Unit Tests block is not taken instead"
  mk_proj '[Your command, e.g., npm run test, bun test, dotnet test, pytest]'; mk_q advise
  scan --quality "$Q" .
  expect_exit 2
  expect_out "not covered — no Full Suite command in .sparkle/standards.md § Test Execution Strategy"
  expect_no_out "not-the-full-suite"

t "a two-line command runs as one script that stops at its first failing line"
  mk_proj $'false\nbash fake-suite.sh'; mk_q advise; export FAKE_CODES="0 0 0 0 0"
  scan --quality "$Q" .
  expect_out "(0 passed, 5 failed)"
  [ "$(runs)" = 0 ] && _ok || _no "the line after a failing one ran"

t "the command runs in the repo root, with no input"
  mk_proj '[ -f fake-suite.sh ] && ! read -r x'; mk_q advise
  OUTPUT=$(cd "$R/.sparkle" && printf 'y\n' | bash "$SCAN" --quality "$Q" .. 2>&1); STATUS=$?
  expect_out "(5 passed, 0 failed)"

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an unknown flag is refused (no override)"
  mk_proj
  scan --runs 3 .
  expect_exit 2
  expect_out "unknown flag '--runs'"

t "usage: --timeout takes a whole number above 0"
  scan --timeout 0 .
  expect_exit 2
  expect_out "--timeout takes a whole number"

t "usage: no repo"
  scan
  expect_exit 2
  expect_out "usage: flake-scan.sh"

t "usage: not a git repository"
  d=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  run_cmd bash "$SCAN" "$d"
  expect_exit 2
  expect_out "not a git repository"

# ---------------------------------------------------------------------------
# The registry, QT11 and --propose
# ---------------------------------------------------------------------------

t "registry: flake-detection names the script, counts against 0, lower is better, off, nightly"
  d=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$TOPO" --effective 2>&1)
  expect_out "flake-detection${TAB}off${TAB}default${TAB}0${TAB}$CHK${TAB}off${TAB}nightly"
  grep -a -A 11 '  - id: flake-detection' "$REPO_ROOT/context/quality-registry.yaml" > "$TEST_TMP/entry"
  OUTPUT=$(cat "$TEST_TMP/entry")
  expect_out "    unit: count"
  expect_out "    direction: lower"
  expect_out "5 times"

t "registry: the shipped registry passes its own check"
  run_cmd bash "$REPO_ROOT/scripts/quality-registry-check.sh"
  expect_exit 0

t "QT11: enforce with no nightly workflow is refused; advise is not"
  mk_proj; mk_q enforce
  OUTPUT=$(cd "$R" && bash "$TOPO" "$Q" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "QT11 scheduled flake-detection"
  mk_q advise
  OUTPUT=$(cd "$R" && bash "$TOPO" "$Q" 2>&1); STATUS=$?
  expect_exit 0

t "propose: not recommended (no per-phase reading), listed as not yet checkable"
  run_cmd bash "$TOPO" --propose ""
  expect_exit 0
  expect_no_out "id: flake-detection"
  expect_out "  #   flake-detection"
