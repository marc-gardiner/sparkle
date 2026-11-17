#!/usr/bin/env bash
# Tests for readability-complexity's evidence line, which scripts/quality-evidence.sh reads by
# running scripts/structure-scan.sh --per-file itself (ROADMAP.md Phase 87 Wave 3a;
# docs/quality-programme-design.md § Structure readings per phase). It used to copy the standards agent's own
# `readability_complexity` count, a number a model wrote.
#
# The reading is the number of the phase's changed source files that the phase took over the
# line limit (500) or the import limit (15), or that were over already and grew. Each case is a
# fresh repo S whose baseline commit holds src/big.py (600 lines), src/mid.py (400) and
# src/fan.py (20 imports). The task is a task that drops spec in S/.sparkle/tasks/, and S has no
# dispatch log: the reading needs no lens delivery.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# lines <path> <n> -- <path> in S with exactly <n> plain lines.
lines() {
  local i=1
  mkdir -p "$(dirname "$S/$1")"
  : > "$S/$1"
  while [ "$i" -le "$2" ]; do printf 'x%s = %s\n' "$i" "$i" >> "$S/$1"; i=$((i + 1)); done
}
# imports <path> <n> -- append <n> import lines to <path> in S.
imports() {
  local i=1
  mkdir -p "$(dirname "$S/$1")"
  while [ "$i" -le "$2" ]; do printf 'import m%s_%s\n' "$RANDOM" "$i" >> "$S/$1"; i=$((i + 1)); done
}

# mk_srepo -- a fresh S. Sets S and T.
#   STEPS=<text>  the task's standards line (default a clean one with no readability field)
mk_srepo() {
  S=$(mktemp -d "$TEST_TMP/s.XXXXXX")
  git -C "$S" init -q
  git -C "$S" config core.autocrlf false
  lines src/big.py 600
  lines src/mid.py 400
  : > "$S/src/fan.py"; imports src/fan.py 20
  gc "$S" add -A && gc "$S" commit -qm base
  mkdir -p "$S/.sparkle/tasks"
  T="$S/.sparkle/tasks/s.md"
  printf -- '---\nslug: s\n---\n# Task: s\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '%s\n' "${STEPS:-  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}}" >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}

# run_s [<quality-evidence.sh>] [--quality <file>] -- write S's evidence lines; RC is the
# readability-complexity line.
run_s() {
  local qe="$QE"
  if [ $# -gt 0 ] && [ "$1" != --quality ]; then qe="$1"; shift; fi
  OUTPUT=$(cd "$S" && bash "$qe" "$@" "$T" - 2>&1); STATUS=$?
  RC=$(grep 'readability-complexity |' "$T" | tr -d '\r')
}
# expect_rc <line> -- RC is exactly <line> (the four leading spaces of a line in the block included).
expect_rc() {
  [ "$RC" = "$1" ] && _ok || _no "readability-complexity line" "want: $1
got:  $RC
$OUTPUT"
}

RC_PASS='    - readability-complexity | advise | scripts/structure-scan.sh | 0 | 0 | pass'
RC_FAIL1='    - readability-complexity | advise | scripts/structure-scan.sh | 1 | 0 | fail'
RC_SKIP='    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | skipped — no changed source file to measure (tests, docs and .sparkle/ files are not measured)'

# ---------------------------------------------------------------------------
# What counts
# ---------------------------------------------------------------------------

t "a file the phase took over the line limit counts, named for structure-scan.sh"
  mk_srepo
  lines src/mid.py 600
  run_s
  expect_exit 0
  expect_rc "$RC_FAIL1"

t "a file already over the limit that grew counts"
  mk_srepo
  lines src/big.py 650
  run_s
  expect_rc "$RC_FAIL1"

t "a file over the limit that was touched but did not grow does not count"
  mk_srepo
  lines src/big.py 580
  run_s
  expect_rc "$RC_PASS"

t "a file that grew but stays under the limit does not count"
  mk_srepo
  lines src/mid.py 499
  run_s
  expect_rc "$RC_PASS"

t "a file the phase took over the import limit counts"
  mk_srepo
  : > "$S/src/mid.py"; imports src/mid.py 16
  run_s
  expect_rc "$RC_FAIL1"

t "a file over the import limit that gained an import counts"
  mk_srepo
  imports src/fan.py 1
  run_s
  expect_rc "$RC_FAIL1"

t "a new untracked file over the limit counts"
  mk_srepo
  lines src/new.py 501
  run_s
  expect_rc "$RC_FAIL1"

t "each file counts once: two worse files read 2"
  mk_srepo
  lines src/mid.py 600
  imports src/mid.py 16
  lines src/new.py 700
  run_s
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | 2 | 0 | fail'

t "a file deleted since HEAD is left out, and the reading is still made"
  mk_srepo
  rm "$S/src/big.py"
  printf 'y = 1\n' >> "$S/src/mid.py"
  run_s
  expect_exit 0
  expect_rc "$RC_PASS"

t ".sparkle/ files are not measured"
  mk_srepo
  lines .sparkle/tool.py 900
  run_s
  expect_rc "$RC_SKIP"

t "control: the same file outside .sparkle/ counts"
  mk_srepo
  lines tool.py 900
  run_s
  expect_rc "$RC_FAIL1"

t "tests are not measured"
  mk_srepo
  lines tests/test_big.py 900
  run_s
  expect_rc "$RC_SKIP"

t "a phase that changed no source file is skipped"
  mk_srepo
  run_s
  expect_rc "$RC_SKIP"

# ---------------------------------------------------------------------------
# The agent's count is not the reading
# ---------------------------------------------------------------------------

t "the agent's own count in the ledger is not the reading"
  STEPS='  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a, readability_complexity: 0}' mk_srepo
  lines src/mid.py 600
  run_s
  expect_rc "$RC_FAIL1"

t "an agent count that is not a number is not refused: the field is not read"
  STEPS='  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a, readability_complexity: n/a}' mk_srepo
  run_s
  expect_exit 0
  expect_rc "$RC_SKIP"

t "a standards step Scout dropped does not skip it: the reading needs no agent"
  # Since BUG-270 the task file's `skipped` line alone drops nothing: the drop is Scout's,
  # from the approved graph or (no graph entry) the frontmatter's `dropped:`. Without it the
  # drop never happens and this case cannot tell a skip-on-drop from no skip at all.
  STEPS='  standards: skipped — docs only' mk_srepo
  sed -i 's/^slug: s$/slug: s\ndropped: [standards: docs only]/' "$T"
  lines src/mid.py 600
  run_s
  expect_rc "$RC_FAIL1"
  # ...and the drop did take: the lens dimensions read skipped.
  OUTPUT=$(tr -d '\r' < "$T")
  expect_out "skipped — standards dropped: docs only"

t "the mode and threshold are the topology's"
  mk_srepo
  printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n  - id: readability-complexity\n    mode: enforce\n    threshold: "1"\n```\n' > "$TEST_TMP/rc-quality.md"
  lines src/mid.py 600
  run_s --quality "$TEST_TMP/rc-quality.md"
  expect_rc '    - readability-complexity | enforce | scripts/structure-scan.sh | 1 | 1 | pass'

# ---------------------------------------------------------------------------
# A scan that cannot be trusted is not covered, never a reading
# ---------------------------------------------------------------------------
# A copy of scripts/ and context/ whose structure-scan.sh is a stub. It sits in TEST_TMP, outside
# every S, so no S sees it as a changed file.

STUB="$TEST_TMP/stubtree"
mkdir -p "$STUB"
cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$STUB/"
# stub_scan <body> -- the stub structure-scan.sh's body.
stub_scan() { printf '#!/usr/bin/env bash\n%s\n' "$1" > "$STUB/scripts/structure-scan.sh"; }

t "a scan that exits 2 is not covered, with its last line"
  stub_scan 'echo "structure-scan: cannot resolve HEAD in x" >&2; exit 2'
  mk_srepo
  lines src/mid.py 600
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_exit 0
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | not covered — scripts/structure-scan.sh could not run (exit 2): structure-scan: cannot resolve HEAD in x'

t "a scan with no count is not covered"
  stub_scan 'echo "SOURCE_LINE_LIMIT=500"; exit 0'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | not covered — scripts/structure-scan.sh could not run (exit 0): SOURCE_LINE_LIMIT=500'

t "a scan whose exit code disagrees with its count is not covered"
  stub_scan 'printf "FILES_MEASURED=1\nCOUNTED_FILES=0\n"; exit 1'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | not covered — scripts/structure-scan.sh exit 1 disagrees with its count 0'

t "a scan that counts with exit 0 is not covered either"
  stub_scan 'printf "FILES_MEASURED=1\nCOUNTED_FILES=1\n"; exit 0'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | - | 0 | not covered — scripts/structure-scan.sh exit 0 disagrees with its count 1'

t "control: the stub tree reads a real-shaped count as the reading"
  stub_scan 'printf "FILES_MEASURED=3\nCOUNTED_FILES=2\n"; exit 1'
  mk_srepo
  run_s "$STUB/scripts/quality-evidence.sh"
  expect_rc '    - readability-complexity | advise | scripts/structure-scan.sh | 2 | 0 | fail'

# ---------------------------------------------------------------------------
# The line is a line --render accepts
# ---------------------------------------------------------------------------

t "render: a script reading renders under the script's name"
  mk_srepo
  lines src/mid.py 600
  run_s
  OUTPUT=$(bash "$QE" --render "$T" 2>&1); STATUS=$?
  expect_exit 0
  expect_out '  - `readability-complexity` (advise, does not block) — scripts/structure-scan.sh — 1 vs 0: fail'
