#!/usr/bin/env bash
# Tests for flake detection (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § Flake detection, nightly):
# scripts/flake-scan.sh runs the project's Full Suite command (.sparkle/profile.md § Commands, the command
# /sparkle:build's verifier runs) 5 times and reads how many runs'
# exit codes disagreed with the rest: 5/0 and 0/5 are 0, 4/1 and 1/4 are 1, 3/2 and 2/3 are 2.
# A hung run, or a command that cannot be found or run, is not covered, never a pass or a flake.
# Also the registry entry, the `scheduled` check and --propose for flake-detection, and the install that runs
# before it on a fresh runner (docs/quality-programme-design.md § One recorded install): scripts/recorded-install.sh, and flake-scan.sh --install.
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

# mk_proj [full suite command] -- R, a project with fake-suite.sh and a profile.md whose Full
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
    printf '# Project profile\n\n## Commands\n### Test\n'
    printf '```bash\n# Run the tests of some files\nnot-the-full-suite\n```\n'
    printf '### Full Suite\n```bash\n# The single authoritative full run\n'
    printf '%s\n' "${1:-bash fake-suite.sh}"
    printf '```\n'
  } > "$R/.sparkle/profile.md"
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
  # the `scheduled` check wants the nightly workflow for enforce; generate it as ignite would.
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: main\n```\n' > "$R/.sparkle/sparkle-config.md"
  (cd "$R" && bash "$REPO_ROOT/scripts/quality-ci.sh" --quality "$Q" > /dev/null 2>&1)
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

t "no profile.md is not covered, naming where the command goes"
  mk_proj; rm -f "$R/.sparkle/profile.md"; mk_q advise
  scan --quality "$Q" .
  expect_exit 2
  expect_out "not covered — no .sparkle/profile.md, so no Full Suite command is recorded"
  [ "$(runs)" = 0 ] && _ok || _no "something ran"

t "a Full Suite block still at its placeholder is not covered; the Unit Tests block is not taken instead"
  mk_proj '[Your command, e.g., npm run test, bun test, dotnet test, pytest]'; mk_q advise
  scan --quality "$Q" .
  expect_exit 2
  expect_out "not covered — no Full Suite command in .sparkle/profile.md § Commands"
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
# The install (docs/quality-programme-design.md § One recorded install): scripts/recorded-install.sh runs the
# Install block of profile.md once, and flake-scan.sh --install reads its last line
# ---------------------------------------------------------------------------

INST="$REPO_ROOT/scripts/recorded-install.sh"
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"

# add_install <command> -- an Install block in R's profile.md, as the template lays it out.
add_install() {
  printf '### Install\n```bash\n# Both generated CI workflows run this first\n%s\n```\n' "$1" >> "$R/.sparkle/profile.md"
}
# inst <args>... -- recorded-install.sh from inside R, as the nightly step runs it.
inst() { OUTPUT=$(cd "$R" && bash "$INST" "$@" 2>&1); STATUS=$?; }
# ilog <text> -- IL, an install result file holding <text>.
ilog() { IL=$(mktemp "$TEST_TMP/install.XXXXXX"); printf '%s\n' "$1" > "$IL"; }

t "install: --install ending in ok runs the suite; a red suite's line says the install ran first"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 1 1 1"; ilog $'  | added 3 packages\ninstall: ok'
  scan --quality "$Q" --install "$IL" .
  expect_exit 0
  expect_out "the suite is red, not flaky, so this reads 0 (a red suite is the per-pr job's to report; the recorded Install command ran first)"
  [ "$(runs)" = 5 ] && _ok || _no "expected 5 runs, got $(runs)"

t "install: a failed install is not covered, exit 2, and the suite never runs"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 0 0"; ilog $'  | npm ERR! missing lockfile\ninstall: failed — exit 1'
  scan --quality "$Q" --install "$IL" .
  expect_exit 2
  expect_out "flake-detection | advise | $CHK | - | 0 | not covered — the recorded Install command did not succeed (exit 1), so the suite was not run"
  [ "$(runs)" = 0 ] && _ok || _no "the suite ran $(runs) time(s) after a failed install"

t "install: a result file that is missing, or whose last line is the command's own output, is not covered"
  mk_proj; mk_q advise; export FAKE_CODES="0 0 0 0 0"
  scan --quality "$Q" --install "$TEST_TMP/no-such-install.out" .
  expect_exit 2
  expect_out "not covered — no install result in $TEST_TMP/no-such-install.out"
  ilog '  | install: ok'
  scan --quality "$Q" --install "$IL" .
  expect_exit 2
  expect_out "not covered — no install result in"
  [ "$(runs)" = 0 ] && _ok || _no "the suite ran"

t "install: none recorded goes on, and a red suite's line says nothing was installed first"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 1 1 1"; ilog 'install: none — no Install command in .sparkle/profile.md'
  scan --quality "$Q" --install "$IL" .
  expect_exit 0
  expect_out "no Install command is recorded in .sparkle/profile.md § Commands, so nothing was installed first"
  [ "$(runs)" = 5 ] && _ok || _no "expected 5 runs, got $(runs)"

t "install: a hand run with no --install and no Install block says none is recorded; with one, that it did not run"
  mk_proj; mk_q advise; export FAKE_CODES="1 1 1 1 1"
  scan --quality "$Q" .
  expect_out "no Install command is recorded in .sparkle/profile.md § Commands"
  mk_proj; mk_q advise; add_install "npm ci"; export FAKE_CODES="1 1 1 1 1"
  scan --quality "$Q" .
  expect_out "run without --install, so the recorded Install command was not run first"
  expect_no_out "no Install command is recorded"

t "recorded-install: no Install block, or its placeholder, reads none, exit 0, and runs nothing"
  mk_proj
  inst .
  expect_exit 0
  expect_out "install: none — no Install command in .sparkle/profile.md § Commands"
  mk_proj; add_install '[Your command, e.g., npm ci, bun install --frozen-lockfile]'
  inst .
  expect_exit 0
  expect_out "install: none — "

t "recorded-install: an Installation heading is not the Install block"
  mk_proj
  printf '### Installation notes\n```bash\ntouch wrong-block\n```\n' >> "$R/.sparkle/profile.md"
  inst .
  expect_out "install: none — "
  [ ! -e "$R/wrong-block" ] && _ok || _no "the Installation block ran"

t "recorded-install: the command runs once, from the repo root, with no input; its output is prefixed, ok last"
  mk_proj; add_install $'[ -f fake-suite.sh ] && ! read -r x\necho installed >> install-marker\necho "added 3 packages"'
  OUTPUT=$(cd "$R/.sparkle" && printf 'y\n' | bash "$INST" .. 2>&1); STATUS=$?
  expect_exit 0
  expect_out "  | added 3 packages"
  [ "$(printf '%s\n' "$OUTPUT" | tail -n 1)" = "install: ok" ] && _ok || _no "the last line is not install: ok" "$OUTPUT"
  [ "$(cat "$R/install-marker" 2>/dev/null)" = installed ] && _ok || _no "the command did not run once from the root"

t "recorded-install: a failing command reads failed with its exit code, exit 1; a line after it does not run"
  mk_proj; add_install $'echo "npm ERR! oops"\n(exit 3)\ntouch after-fail'
  inst .
  expect_exit 1
  expect_out "  | npm ERR! oops"
  expect_out "install: failed — exit 3"
  [ ! -e "$R/after-fail" ] && _ok || _no "the line after the failing one ran"

t "recorded-install: a hung install is stopped at the timeout and reads failed"
  mk_proj; add_install 'sleep 30'
  start=$SECONDS
  inst --timeout 1 .
  expect_exit 1
  expect_out "install: failed — did not finish within 1s and was stopped"
  if [ $((SECONDS - start)) -lt 20 ]; then _ok; else _no "took $((SECONDS - start))s"; fi

t "recorded-install: a per-pr file that installs something else refuses, and nothing runs"
  mk_proj; add_install 'touch installed-old'
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: main\n```\n' > "$R/.sparkle/sparkle-config.md"
  (cd "$R" && bash "$CI_SH" > /dev/null 2>&1)
  sed -i 's/^touch installed-old$/touch installed-new/' "$R/.sparkle/profile.md"
  inst .
  expect_exit 1
  expect_out "install: failed — .github/workflows/sparkle-quality-per-pr.yml installs something other than the Install block"
  [ ! -e "$R/installed-new" ] && [ ! -e "$R/installed-old" ] && _ok || _no "an install ran while the two disagreed"

t "recorded-install control: a per-pr file generated from the same block runs it"
  (cd "$R" && bash "$CI_SH" > /dev/null 2>&1)
  inst .
  expect_exit 0
  [ -e "$R/installed-new" ] && _ok || _no "the install did not run" "$OUTPUT"

t "install: round trip, recorded-install.sh's own failed output makes flake-scan not covered"
  mk_proj; mk_q advise; add_install 'exit 4'; export FAKE_CODES="0 0 0 0 0"
  (cd "$R" && bash "$INST" . > "$TEST_TMP/rt.out" 2>&1)
  scan --quality "$Q" --install "$TEST_TMP/rt.out" .
  expect_exit 2
  expect_out "not covered — the recorded Install command did not succeed (exit 4)"

t "install: round trip control, an ok install lets the suite be read"
  mk_proj; mk_q advise; add_install 'true'; export FAKE_CODES="0 0 0 0 0"
  (cd "$R" && bash "$INST" . > "$TEST_TMP/rt.out" 2>&1)
  scan --quality "$Q" --install "$TEST_TMP/rt.out" .
  expect_exit 0
  expect_out "flake-detection | advise | $CHK | 0 | 0 | pass"

t "recorded-install usage: an unknown flag is refused (no override), and a repo is needed"
  inst --force .
  expect_exit 2
  expect_out "unknown flag '--force'"
  inst
  expect_exit 2
  expect_out "usage: recorded-install.sh"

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
# The registry, the `scheduled` check and --propose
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

t "a Full Suite line starting [[ is run, not dropped as a placeholder (BUG-320, BUG-330)"
  mk_proj '[[ -f guard.txt ]] || exit 1
true'; mk_q advise
  scan --quality "$Q" .
  expect_out "run 1 of 5: exit 1 (fail)"

t "registry: the shipped registry passes its own check"
  run_cmd bash "$REPO_ROOT/scripts/quality-registry-check.sh"
  expect_exit 0

t "scheduled: enforce with no nightly workflow is refused; advise is not"
  mk_proj; mk_q enforce
  OUTPUT=$(cd "$R" && bash "$TOPO" "$Q" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "scheduled flake-detection"
  mk_q advise
  OUTPUT=$(cd "$R" && bash "$TOPO" "$Q" 2>&1); STATUS=$?
  expect_exit 0

t "propose: not an entry (no per-phase reading), listed as needing the nightly workflow"
  run_cmd bash "$TOPO" --propose ""
  expect_exit 0
  expect_no_out "id: flake-detection"
  expect_out "  #   flake-detection — needs the nightly CI workflow"
