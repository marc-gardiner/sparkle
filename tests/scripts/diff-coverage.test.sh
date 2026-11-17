#!/usr/bin/env bash
# Tests for scripts/diff-coverage.sh, the diff-coverage reading (ROADMAP.md Phase 87 Wave 3a;
# docs/quality-programme-design.md § Diff coverage per phase), and for the evidence line scripts/quality-evidence.sh
# writes from it.
#
# Each case is a fresh repo R whose base commit holds src/a.py (six lines) and README.md. A case
# changes files after the base, writes an LCOV or Cobertura report by hand with the line numbers
# it wants covered, and reads it. Line numbers in a report are the CHANGED file's.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DC="$REPO_ROOT/scripts/diff-coverage.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_crepo -- a fresh R with the base commit. Sets R.
mk_crepo() {
  R=$(mktemp -d "$TEST_TMP/r.XXXXXX")
  git -C "$R" init -q
  git -C "$R" config core.autocrlf false
  mkdir -p "$R/src"
  printf 'def a():\n    return 1\n\ndef b():\n    return 2\n# end\n' > "$R/src/a.py"
  printf '# Readme\n' > "$R/README.md"
  gc "$R" add -A && gc "$R" commit -qm base
}

# lcov <file> <line,count>... -- one LCOV section for <file>.
lcov() {
  local f="$1"; shift
  printf 'TN:\nSF:%s\n' "$f"
  for p in "$@"; do printf 'DA:%s\n' "$p"; done
  printf 'LF:%s\nLH:0\nend_of_record\n' "$#"
}

# cob_class <filename> <number:hits>... -- one Cobertura <class> element.
cob_class() {
  local f="$1"; shift
  printf '      <class name="x" filename="%s" line-rate="0" branch-rate="0" complexity="0">\n        <methods/>\n        <lines>\n' "$f"
  for p in "$@"; do printf '          <line number="%s" hits="%s" branch="false"/>\n' "${p%%:*}" "${p#*:}"; done
  printf '        </lines>\n      </class>\n'
}
# cob <source or -> <classes...> -- a whole Cobertura report.
cob() {
  local src="$1"; shift
  printf '<?xml version="1.0" ?>\n<!DOCTYPE coverage SYSTEM "http://cobertura.sourceforge.net/xml/coverage-04.dtd">\n'
  printf '<coverage version="7.4" timestamp="1" lines-valid="0" lines-covered="0" line-rate="0" branch-rate="0" complexity="0">\n'
  [ "$src" = - ] || printf '  <sources>\n    <source>%s</source>\n  </sources>\n' "$src"
  printf '  <packages>\n    <package name="p" line-rate="0" branch-rate="0" complexity="0">\n      <classes>\n'
  printf '%s\n' "$@"
  printf '      </classes>\n    </package>\n  </packages>\n</coverage>\n'
}

# run_dc <args...> -- run the script from R; sets OUTPUT, STATUS and LAST (its last line).
run_dc() {
  OUTPUT=$(cd "$R" && bash "$DC" "$@" 2>&1); STATUS=$?
  LAST=$(printf '%s\n' "$OUTPUT" | tr -d '\r' | grep . | tail -n 1)
}
expect_last() {
  [ "$LAST" = "$1" ] && _ok || _no "last line" "want: $1
got:  $LAST
$OUTPUT"
}

# Changes most cases make: line 2 and 5 of src/a.py rewritten.
change_a() {
  printf 'def a():\n    return 10\n\ndef b():\n    return 20\n# end\n' > "$R/src/a.py"
}

# ---------------------------------------------------------------------------
# LCOV
# ---------------------------------------------------------------------------

t "lcov: one of two changed executable lines covered reads 0.5"
  mk_crepo; change_a
  lcov src/a.py 1,1 2,1 4,1 5,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 0
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: every changed executable line covered reads 1"
  mk_crepo; change_a
  lcov src/a.py 2,3 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "lcov: unchanged lines are not counted, covered or not"
  mk_crepo; change_a
  lcov src/a.py 1,0 2,1 4,0 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "lcov: a partial reading is floored to four places, never rounded up"
  mk_crepo
  printf 'x = 1\ny = 2\nz = 3\n' > "$R/src/b.py"
  lcov src/b.py 1,1 2,1 3,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.6666 (2 of 3 changed executable lines covered)"

t "lcov: a new untracked file counts every line it has"
  mk_crepo
  printf 'x = 1\n# note\ny = 2\n' > "$R/src/b.py"
  lcov src/b.py 1,1 3,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: an added line and a modified line both count"
  mk_crepo
  printf 'def a():\n    return 10\n    pass\n\ndef b():\n    return 2\n# end\n' > "$R/src/a.py"
  lcov src/a.py 2,1 3,0 6,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: a changed line the report does not list is not executable, and is not counted"
  mk_crepo
  printf 'def a():\n    return 1\n# a comment\ndef b():\n    return 20\n# end\n' > "$R/src/a.py"
  lcov src/a.py 1,1 2,1 4,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 1 (1 of 1 changed executable lines covered)"

t "lcov: only non-executable lines changed is skipped"
  mk_crepo
  printf 'def a():\n    return 1\n# a comment\ndef b():\n    return 2\n# end\n' > "$R/src/a.py"
  lcov src/a.py 1,1 2,1 4,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 0
  expect_last "coverage: skipped — no executable line changed"

t "lcov: a pure deletion changes no line, and is skipped"
  mk_crepo
  printf 'def a():\n    return 1\n\ndef b():\n    return 2\n' > "$R/src/a.py"
  lcov src/a.py 1,1 2,1 4,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: skipped — no executable line changed"

t "lcov: a line listed twice is covered when any count is above zero"
  mk_crepo; change_a
  { lcov src/a.py 2,0 5,0; lcov src/a.py 2,4; } > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: an absolute path inside the repo matches"
  mk_crepo; change_a
  lcov "$R/src/a.py" 2,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "lcov: a Windows path from another machine matches by its tail"
  mk_crepo; change_a
  lcov 'D:\ci\work\proj\src\a.py' 2,1 5,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: a report written with CRLF line endings reads the same"
  mk_crepo; change_a
  lcov src/a.py 2,1 5,0 | sed 's/$/\r/' > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "lcov: an optional checksum on a DA line is accepted"
  mk_crepo; change_a
  lcov src/a.py 2,1,abc 5,0,,5 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

# ---------------------------------------------------------------------------
# Cobertura
# ---------------------------------------------------------------------------

t "cobertura: a filename relative to the repo root matches"
  mk_crepo; change_a
  cob - "$(cob_class src/a.py 1:1 2:1 5:0)" > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_exit 0
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "cobertura: a bare filename under a <source> outside the repo matches by its tail"
  mk_crepo; change_a
  cob /home/ci/proj/src "$(cob_class a.py 2:0 5:0)" > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_last "coverage: 0 (0 of 2 changed executable lines covered)"

t "cobertura: a bare filename under a <source> inside the repo matches"
  mk_crepo; change_a
  cob "$R/src" "$(cob_class a.py 2:2 5:1)" > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "cobertura: a bare filename is read under its <source>, not matched to a same-named file elsewhere"
  mk_crepo; change_a
  mkdir -p "$R/lib"; printf 'v = 1\nw = 2\n' > "$R/lib/a.py"
  cob /home/ci/proj/src "$(cob_class a.py 2:1 5:1)" > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_out "not in report: lib/a.py"
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "match: a changed file that two report files match by their tail is left out and named"
  mk_crepo; change_a
  { lcov /ci/one/src/a.py 2,1 5,1; lcov /ci/two/src/a.py 2,0 5,0; } > "$R/lcov.info"
  run_dc --report lcov.info
  expect_out "ambiguous in report: src/a.py"
  expect_exit 1
  expect_last "coverage: not covered — the report lists none of the 1 changed source file(s): src/a.py"

t "cobertura: method <lines> repeating a class's lines do not count twice"
  mk_crepo; change_a
  cat > "$R/coverage.xml" <<'X'
<?xml version="1.0" ?>
<coverage line-rate="0" branch-rate="0" version="1" timestamp="1">
<packages><package name="p" line-rate="0" branch-rate="0" complexity="0"><classes>
<class name="a" filename="src/a.py" line-rate="0" branch-rate="0" complexity="0">
<methods><method name="b" signature="" line-rate="0" branch-rate="0"><lines><line hits="0" number="5"/></lines></method></methods>
<lines><line number="2" hits="1"/><line
   number="5" hits="0" branch="true" condition-coverage="50% (1/2)"><conditions><condition number="0" type="jump" coverage="50%"/></conditions></line></lines>
</class></classes></package></packages>
</coverage>
X
  run_dc --report coverage.xml
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

# ---------------------------------------------------------------------------
# Files the report does not list
# ---------------------------------------------------------------------------

t "absent: a changed source file the report does not list is named, and its lines are left out"
  mk_crepo; change_a
  printf 'z = 1\n' > "$R/src/c.py"
  lcov src/a.py 2,1 5,0 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 0
  expect_out "not in report: src/c.py"
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "absent: when the report lists none of the changed source files, it is not covered"
  mk_crepo; change_a
  lcov src/other.py 1,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 1
  expect_last "coverage: not covered — the report lists none of the 1 changed source file(s): src/a.py"

t "absent: a changed file of a kind the report never lists is not a source file, and is not named"
  mk_crepo; change_a
  printf '# Readme\nmore\n' > "$R/README.md"
  lcov src/a.py 2,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_no_out "README.md"
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "absent: only files of a kind the report never lists changed is skipped"
  mk_crepo
  printf '# Readme\nmore\n' > "$R/README.md"
  lcov src/a.py 2,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 0
  expect_last "coverage: skipped — no executable line changed"

t "absent: a changed file under .sparkle/ is never counted or named"
  mk_crepo; change_a
  mkdir -p "$R/.sparkle/tasks"; printf 'x = 1\n' > "$R/.sparkle/tasks/t.py"
  lcov src/a.py 2,1 5,1 > "$R/lcov.info"
  run_dc --report lcov.info
  expect_no_out ".sparkle"
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

# ---------------------------------------------------------------------------
# No report, or one that is not a report
# ---------------------------------------------------------------------------

t "broken: no report at the path is not covered"
  mk_crepo; change_a
  run_dc --report coverage.xml
  expect_exit 1
  expect_last "coverage: not covered — no report at coverage.xml"

t "broken: a file that is neither LCOV nor Cobertura is not covered"
  mk_crepo; change_a
  printf 'hello\nworld\n' > "$R/coverage.txt"
  run_dc --report coverage.txt
  expect_exit 1
  expect_last "coverage: not covered — coverage.txt is neither an LCOV tracefile nor a Cobertura XML report"

t "broken: an empty report is not covered"
  mk_crepo; change_a
  : > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 1
  expect_out "coverage: not covered — lcov.info"

t "broken: an LCOV section with no end_of_record is truncated, not read"
  mk_crepo; change_a
  printf 'SF:src/a.py\nDA:2,1\nDA:5,1\n' > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 1
  expect_last "coverage: not covered — lcov.info is not a readable LCOV tracefile: a section has no end_of_record (truncated?)"

t "broken: an LCOV DA line that is not numbers is refused"
  mk_crepo; change_a
  printf 'SF:src/a.py\nDA:two,1\nend_of_record\n' > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 1
  expect_out "is not a readable LCOV tracefile: line 2: DA:two,1"

t "broken: a DA line outside any section is refused"
  mk_crepo; change_a
  printf 'DA:2,1\nSF:src/a.py\nend_of_record\n' > "$R/lcov.info"
  run_dc --report lcov.info
  expect_exit 1
  expect_out "not a readable LCOV tracefile: line 1: DA outside an SF section"

t "broken: a Cobertura report with no closing </coverage> is truncated, not read"
  mk_crepo; change_a
  cob - "$(cob_class src/a.py 2:1 5:1)" | sed '/<\/coverage>/d' > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_exit 1
  expect_last "coverage: not covered — coverage.xml is not a readable Cobertura report: no closing </coverage> (truncated?)"

t "broken: a Cobertura <line> with no hits is refused"
  mk_crepo; change_a
  cob - "$(cob_class src/a.py 2:1 5:x)" > "$R/coverage.xml"
  run_dc --report coverage.xml
  expect_exit 1
  expect_out "is not a readable Cobertura report: a <line> in src/a.py has no whole-number number and hits"

t "usage: no --report is a usage error"
  mk_crepo
  run_dc
  expect_exit 2

# ---------------------------------------------------------------------------
# --run and --kept: the verifier runs the coverage command through the script
# ---------------------------------------------------------------------------

t "run: the command's pass is the exit code, the reading is kept, and --kept prints it"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,0\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "echo 3 passed; cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  expect_exit 0
  expect_out "3 passed"
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"
  run_dc --kept
  expect_exit 0
  expect_last "coverage: 0.5 (1 of 2 changed executable lines covered)"

t "run: a failing command's exit code is the exit code, and the reading is not covered"
  mk_crepo; change_a
  run_dc --run "lcov_fake() { return 3; }; lcov_fake" --report lcov.info
  expect_exit 3
  expect_last "coverage: not covered — the coverage command failed (exit 3)"
  run_dc --kept
  expect_exit 1
  expect_last "coverage: not covered — the coverage command failed (exit 3)"

t "run: an old report the command did not rewrite is not read"
  mk_crepo; change_a
  lcov src/a.py 2,1 5,1 > "$R/lcov.info"
  run_dc --run "true" --report lcov.info
  expect_exit 0
  expect_last "coverage: not covered — the coverage command did not write lcov.info"

t "kept: nothing kept is not covered"
  mk_crepo; change_a
  run_dc --kept
  expect_exit 1
  expect_last "coverage: not covered — no coverage run was kept since HEAD (the verifier ran no coverage command: .sparkle/profile.md § Commands § Coverage)"

t "kept: a run kept before the last commit is not this phase's"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,1\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  gc "$R" add -A && gc "$R" commit -qm phase
  run_dc --kept
  expect_exit 1
  expect_last "coverage: not covered — no coverage run was kept since HEAD (the verifier ran no coverage command: .sparkle/profile.md § Commands § Coverage)"

t "kept: the run's reading is printed while the code is what it ran on"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,1\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  run_dc --kept
  expect_exit 0
  expect_last "coverage: 1 (2 of 2 changed executable lines covered)"

t "kept: code changed after the run (HEAD has not moved) is not covered, never the old reading"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,1\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  printf 'def c():\n    return 3\n' >> "$R/src/a.py"
  run_dc --kept
  expect_exit 1
  expect_last "coverage: not covered — the code changed after the coverage run the verifier kept; run the verifier again"

t "kept: a record whose code hash could not be taken (unknown) is never accepted"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,1\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  keepfile="$(git -C "$R" rev-parse --absolute-git-dir)/sparkle-coverage"
  sed 's/^code: .*/code: unknown/' "$keepfile" > "$keepfile.new" && mv "$keepfile.new" "$keepfile"
  run_dc --kept
  expect_exit 1
  expect_out "the code changed after the coverage run"

t "kept: a change under .sparkle/ after the run does not stale it"
  mk_crepo; change_a
  printf 'TN:\nSF:src/a.py\nDA:2,1\nDA:5,1\nend_of_record\n' > "$TEST_TMP/rep.info"
  run_dc --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info
  mkdir -p "$R/.sparkle/tasks"; printf '# t\n' > "$R/.sparkle/tasks/t.md"
  run_dc --kept
  expect_exit 0

# ---------------------------------------------------------------------------
# The evidence line (scripts/quality-evidence.sh)
# ---------------------------------------------------------------------------

# mk_qtask [<verifier line>] -- a task that drops spec file in R; sets T.
mk_qtask() {
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/g.md"
  printf -- '---\nslug: g\n---\n# Task: g\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  local ver='  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'
  printf -- '%s\n' "${1:-$ver}" >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}
# mk_q <mode> [<threshold>] -- a quality.md naming diff-coverage; sets Q.
mk_q() {
  Q="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  { printf '# Quality\n\n## Topology\n\n```yaml\ndimensions:\n  - id: diff-coverage\n    mode: %s\n' "$1"
    [ -z "${2:-}" ] || printf '    threshold: "%s"\n' "$2"
    printf '```\n'; } > "$Q"
}
# keep_run <DA lines...> -- the verifier's run through the script, writing an LCOV report for src/a.py.
keep_run() {
  { printf 'TN:\nSF:src/a.py\n'; for d in "$@"; do printf 'DA:%s\n' "$d"; done; printf 'end_of_record\n'; } > "$TEST_TMP/rep.info"
  (cd "$R" && bash "$DC" --run "cp '$TEST_TMP/rep.info' lcov.info" --report lcov.info > /dev/null 2>&1)
}
run_qe() {
  OUTPUT=$(cd "$R" && bash "$QE" "$@" 2>&1); STATUS=$?
  DCL=$(grep 'diff-coverage |' "$T" | tr -d '\r')
}
expect_dcl() {
  [ "$DCL" = "$1" ] && _ok || _no "diff-coverage line" "want: $1
got:  $DCL
$OUTPUT"
}

t "evidence: a kept reading below the 0.8 default fails, named for diff-coverage.sh"
  mk_crepo; change_a; mk_qtask; mk_q enforce
  keep_run 2,1 5,0
  run_qe --quality "$Q" "$T" -
  expect_exit 0
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | 0.5 | 0.8 | fail"

t "evidence: a kept reading at or above the threshold passes"
  mk_crepo; change_a; mk_qtask; mk_q enforce
  keep_run 2,1 5,1
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | 1 | 0.8 | pass"

t "evidence: quality.md's threshold is the one compared, and advise is kept as the mode"
  mk_crepo; change_a; mk_qtask; mk_q advise 0.5
  keep_run 2,1 5,0
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | advise | scripts/diff-coverage.sh | 0.5 | 0.5 | pass"

t "evidence: a reading just below the threshold fails"
  mk_crepo; mk_qtask; mk_q enforce 0.67
  printf 'def a():\n    return 10\n\ndef b():\n    return 20\n# changed\n' > "$R/src/a.py"
  keep_run 2,1 5,1 6,0
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | 0.6666 | 0.67 | fail"

t "evidence: no coverage run kept is not covered, never a pass"
  mk_crepo; change_a; mk_qtask; mk_q enforce
  run_qe --quality "$Q" "$T" -
  expect_exit 0
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | - | 0.8 | not covered — no coverage run was kept since HEAD (the verifier ran no coverage command: .sparkle/profile.md § Commands § Coverage)"

t "evidence: a skipped reading is skipped"
  mk_crepo; mk_qtask; mk_q enforce
  printf '# Readme\nmore\n' > "$R/README.md"
  keep_run 2,1
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | - | 0.8 | skipped — no executable line changed"

t "evidence: the files left out of the reading are named on a note line"
  mk_crepo; change_a; mk_qtask; mk_q enforce
  printf 'z = 1\n' > "$R/src/c.py"
  keep_run 2,1 5,1
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | 1 | 0.8 | pass"
  grep -qF -- '  quality_note: diff-coverage — not in the coverage report, so not counted: src/c.py' "$T" \
    && _ok || _no "note line" "$(cat "$T")"

t "evidence: Scout dropping the verifier skips it"
  mk_crepo; change_a; mk_qtask '  verifier: skipped — docs only'; mk_q enforce
  # The drop is approved where commit-guard's workers-dispatched check reads it: no graph has the task, so its dropped: line (BUG-270).
  sed -i 's/^slug: g$/slug: g\ndropped: [verifier: docs only]/' "$T"
  keep_run 2,1 5,1
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | - | 0.8 | skipped — verifier dropped: docs only"

t "BUG-270: a verifier step the task file calls skipped, with no drop approved, is not covered"
  mk_crepo; change_a; mk_qtask '  verifier: skipped — docs only'; mk_q enforce
  keep_run 2,1 5,1
  run_qe --quality "$Q" "$T" -
  expect_dcl "    - diff-coverage | enforce | scripts/diff-coverage.sh | - | 0.8 | not covered — verifier was not run and Scout did not drop it"

t "evidence: off by default, diff-coverage has no line and nothing runs"
  mk_crepo; change_a; mk_qtask
  keep_run 2,1 5,0
  run_qe "$T" -
  expect_exit 0
  expect_dcl ""

t "evidence: the lines it writes pass --render's checks"
  mk_crepo; change_a; mk_qtask; mk_q enforce
  printf 'z = 1\n' > "$R/src/c.py"
  keep_run 2,1 5,0
  run_qe --quality "$Q" "$T" -
  run_qe --render "$T"
  expect_exit 0
  expect_out '`diff-coverage` (enforce) — scripts/diff-coverage.sh — 0.5 vs 0.8: fail'
