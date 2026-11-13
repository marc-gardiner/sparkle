#!/usr/bin/env bash
# Tests for testability's evidence line, which scripts/quality-evidence.sh reads by running
# scripts/testability-scan.sh itself over the phase's changed files: the count of changed source
# files that no test file names. testability is advised by default; every case names it in a
# quality.md. Each case is a fresh repo S whose baseline holds src/billing.py with
# tests/test_billing.py naming it. The task drops spec, so it has one Trust Ledger block
# (`phase: -`), and S has no dispatch log: the reading needs no lens delivery.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_srepo -- a fresh S. Sets S, T and Q (a quality.md that chooses testability).
mk_srepo() {
  S=$(mktemp -d "$TEST_TMP/s.XXXXXX")
  git -C "$S" init -q
  git -C "$S" config core.autocrlf false
  mkdir -p "$S/src" "$S/tests"
  printf 'def billing():\n    return 1\n' > "$S/src/billing.py"
  printf 'from src.billing import billing\n\ndef test_billing():\n    assert billing() == 1\n' > "$S/tests/test_billing.py"
  gc "$S" add -A && gc "$S" commit -qm base
  mkdir -p "$S/.sparkle/tasks"
  T="$S/.sparkle/tasks/s.md"
  printf -- '---\nslug: s\n---\n# Task: s\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
  Q="$TEST_TMP/q-$RANDOM$RANDOM.md"
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n  - id: testability\n    mode: %s\n```\n' "${MODE:-advise}" > "$Q"
}

# run_s [<quality-evidence.sh>] -- write S's evidence lines; TL is the testability line.
run_s() {
  local qe="${1:-$QE}"
  OUTPUT=$(cd "$S" && bash "$qe" --quality "$Q" "$T" - 2>&1); STATUS=$?
  TL=$(grep 'testability |' "$T" | tr -d '\r')
}
expect_tl() {
  [ "$TL" = "$1" ] && _ok || _no "testability line" "want: $1
got:  $TL
$OUTPUT"
}

TL_PASS='    - testability | advise | scripts/testability-scan.sh | 0 | 0 | pass'
TL_FAIL1='    - testability | advise | scripts/testability-scan.sh | 1 | 0 | fail'
TL_SKIP='    - testability | advise | scripts/testability-scan.sh | - | 0 | skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)'

t "a changed source file a test names is a pass, named for testability-scan.sh"
  mk_srepo
  printf 'x = 1\n' >> "$S/src/billing.py"
  run_s
  expect_exit 0
  expect_tl "$TL_PASS"

t "a new source file no test names counts"
  mk_srepo
  printf 'y = 1\n' > "$S/src/orphan.py"
  run_s
  expect_tl "$TL_FAIL1"

t "control: the same new file passes once the phase writes a test that names it"
  mk_srepo
  printf 'y = 1\n' > "$S/src/orphan.py"
  printf 'from src.orphan import y\n' > "$S/tests/test_orphan.py"
  run_s
  expect_tl "$TL_PASS"

t "a phase that changed no source file is skipped"
  mk_srepo
  printf 'notes\n' > "$S/NOTES.md"
  run_s
  expect_tl "$TL_SKIP"

t ".sparkle/ files are not measured"
  mk_srepo
  printf 'z = 1\n' > "$S/.sparkle/tool.py"
  run_s
  expect_tl "$TL_SKIP"

t "enforce with a count over the threshold fails the line, and the mode is the topology's"
  MODE=enforce mk_srepo
  printf 'y = 1\n' > "$S/src/orphan.py"
  run_s
  expect_tl '    - testability | enforce | scripts/testability-scan.sh | 1 | 0 | fail'

# ---------------------------------------------------------------------------
# A scan that cannot be trusted is not covered, never a reading
# ---------------------------------------------------------------------------
# A copy of scripts/ and context/ whose testability-scan.sh is a stub. It sits in TEST_TMP,
# outside every S, so no S sees it as a changed file.

STUB="$TEST_TMP/stubtree"
mkdir -p "$STUB"
cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$STUB/"
stub_scan() { printf '#!/usr/bin/env bash\n%s\n' "$1" > "$STUB/scripts/testability-scan.sh"; }

t "a scan that exits 2 is not covered, with its last line"
  stub_scan 'echo "testability-scan: not a git worktree: x" >&2; exit 2'
  mk_srepo
  printf 'y = 1\n' > "$S/src/orphan.py"
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_exit 0
  expect_tl '    - testability | advise | scripts/testability-scan.sh | - | 0 | not covered — scripts/testability-scan.sh could not run (exit 2): testability-scan: not a git worktree: x'

t "a scan with no count is not covered"
  stub_scan 'echo "FILES_MEASURED=1"; exit 0'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_tl '    - testability | advise | scripts/testability-scan.sh | - | 0 | not covered — scripts/testability-scan.sh could not run (exit 0): FILES_MEASURED=1'

t "a scan whose exit code disagrees with its count is not covered"
  stub_scan 'printf "FILES_MEASURED=1\nUNTESTED_FILES=0\n"; exit 1'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_tl '    - testability | advise | scripts/testability-scan.sh | - | 0 | not covered — scripts/testability-scan.sh exit 1 disagrees with its count 0'

t "a scan that counts with exit 0 is not covered either"
  stub_scan 'printf "FILES_MEASURED=1\nUNTESTED_FILES=1\n"; exit 0'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_tl '    - testability | advise | scripts/testability-scan.sh | - | 0 | not covered — scripts/testability-scan.sh exit 0 disagrees with its count 1'

t "control: the stub tree reads a real-shaped count as the reading"
  stub_scan 'printf "FILES_MEASURED=3\nUNTESTED_FILES=2\n"; exit 1'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_tl '    - testability | advise | scripts/testability-scan.sh | 2 | 0 | fail'

t "render: a script reading renders under the script's name"
  mk_srepo
  printf 'y = 1\n' > "$S/src/orphan.py"
  run_s
  OUTPUT=$(bash "$QE" --render "$T" 2>&1); STATUS=$?
  expect_exit 0
  expect_out '  - `testability` (advise, does not block) — scripts/testability-scan.sh — 1 vs 0: fail'
