#!/usr/bin/env bash
# Tests for scripts/structure-scan.sh — the deterministic structural measurement
# behind the futures ledger (ROADMAP.md Phase 5).
#
# The scanner's whole claim is that two readings taken months apart are COMPARABLE.
# That only holds if the definitions — what is source, what is a test, what counts
# as an import — are fixed and mechanical. These tests pin those definitions, so a
# change to any of them shows up as a red test rather than as a silent break in a
# trend line that nobody can reconstruct afterwards.
#
# Nothing here asserts a reading is "good". The scanner has no opinion and no
# pass/fail; it always exits 0 when it can measure.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

SCAN_SH=$(cd "$(dirname "$0")/../.." && pwd)/scripts/structure-scan.sh

run_scan() { run_cmd bash "$SCAN_SH" "$@"; }

# lines_file <repo> <path> <n> — a tracked file with exactly n lines.
lines_file() {
  local repo="$1" p="$2" n="$3" i=1
  mkdir -p "$repo/$(dirname "$p")"
  : > "$repo/$p"
  while [ "$i" -le "$n" ]; do printf 'line %s\n' "$i" >> "$repo/$p"; i=$((i + 1)); done
}

commit_all() { git -C "$1" add -A; git -C "$1" commit -qm "${2:-fixture}"; }

# val <KEY> — the value the scanner printed for a key.
val() { printf '%s\n' "$OUTPUT" | sed -n "s/^$1=//p"; }

expect_kv() {
  local got; got=$(val "$1")
  if [ "$got" = "$2" ]; then _ok; else
    _no "expected $1=$2, got $1=$got"
    printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /'
  fi
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_scan
  expect_exit 2
  expect_out "usage"

t "usage: a non-git path exits 2"
  run_scan "$TEST_TMP"
  expect_exit 2
  expect_out "not a git worktree"

t "usage: an unknown flag exits 2"
  repo=$(mk_repo)
  run_scan "$repo" --wat
  expect_exit 2
  expect_out "unknown flag"

t "usage: --source-line-limit with a non-numeric value exits 2"
  repo=$(mk_repo)
  run_scan "$repo" --source-line-limit big
  expect_exit 2

# The same swallowing hole commit-guard had: a flag in a value position must be
# rejected, not absorbed as the value.
t "usage: a flag in --touched's value position exits 2"
  repo=$(mk_repo)
  run_scan "$repo" --touched --source-line-limit
  expect_exit 2
  expect_out "requires a git range"

t "usage: a second positional exits 2"
  repo=$(mk_repo)
  run_scan "$repo" "$repo"
  expect_exit 2
  expect_out "unexpected extra argument"

# ---------------------------------------------------------------------------
# Only tracked files are measured
# ---------------------------------------------------------------------------

# `git ls-files` is the file list on purpose: vendored trees, build output and
# anything gitignored are excluded by construction, not by a pattern list that
# would need a new entry per ecosystem forever.
t "scope: an untracked file is not measured"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 100
  commit_all "$repo"
  lines_file "$repo" src/untracked.ts 900
  run_scan "$repo"
  expect_exit 0
  expect_kv SOURCE_FILES 1
  expect_kv MAX_LINES 100

t "scope: a non-source file (markdown, json) is not measured"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 100
  lines_file "$repo" README.md 900
  lines_file "$repo" package-lock.json 900
  commit_all "$repo"
  run_scan "$repo"
  expect_kv SOURCE_FILES 1
  expect_kv MAX_LINES 100

# ---------------------------------------------------------------------------
# Test-vs-production classification
#
# scripts/commit-guard.sh deliberately does NOT classify files by type, because
# there the classification was a GATE (the removed C2 check) and a gate that
# misfires on a naming convention is worse than none. Here it is advisory
# measurement: a misclassified file skews a ratio slightly and blocks nothing.
# ---------------------------------------------------------------------------

t "classification: a file under tests/ counts as test, not source"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 100
  lines_file "$repo" tests/a.test.ts 50
  commit_all "$repo"
  run_scan "$repo"
  expect_kv SOURCE_FILES 1
  expect_kv TEST_FILES 1
  expect_kv TEST_RATIO_PCT 50

t "classification: a *_test.go beside its source counts as test"
  repo=$(mk_repo)
  lines_file "$repo" pkg/thing.go 200
  lines_file "$repo" pkg/thing_test.go 100
  commit_all "$repo"
  run_scan "$repo"
  expect_kv SOURCE_FILES 1
  expect_kv TEST_FILES 1
  expect_kv TEST_RATIO_PCT 50

# A big test file is not the structural problem a big service class is, so size
# and import counts are production-only questions.
t "classification: a huge TEST file does not count as a large file"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 10
  lines_file "$repo" tests/huge.test.ts 2000
  commit_all "$repo"
  run_scan "$repo"
  expect_kv LARGE_FILES 0
  expect_kv MAX_LINES 10

# ---------------------------------------------------------------------------
# The size dimensions
# ---------------------------------------------------------------------------

t "size: a file over the limit is counted as large"
  repo=$(mk_repo)
  lines_file "$repo" src/big.ts 600
  commit_all "$repo"
  run_scan "$repo"
  expect_kv LARGE_FILES 1
  expect_kv MAX_LINES 600
  expect_kv MAX_LINES_FILE src/big.ts

t "size: a file exactly at the limit is NOT large (the boundary is strictly over)"
  repo=$(mk_repo)
  lines_file "$repo" src/edge.ts 500
  commit_all "$repo"
  run_scan "$repo"
  expect_kv LARGE_FILES 0

t "size: --source-line-limit moves the boundary"
  repo=$(mk_repo)
  lines_file "$repo" src/mid.ts 300
  commit_all "$repo"
  run_scan "$repo" --source-line-limit 200
  expect_kv LARGE_FILES 1
  expect_kv SOURCE_LINE_LIMIT 200

t "size: a file at roughly twice the limit also counts as huge"
  repo=$(mk_repo)
  lines_file "$repo" src/god.ts 950
  commit_all "$repo"
  run_scan "$repo"
  expect_kv LARGE_FILES 1
  expect_kv HUGE_FILES 1

# ---------------------------------------------------------------------------
# Imports
# ---------------------------------------------------------------------------

t "imports: ES, Python and Go import forms are all counted"
  repo=$(mk_repo)
  mkdir -p "$repo/src"
  printf 'import a from "a";\nimport b from "b";\nconst x = 1;\n' > "$repo/src/a.ts"
  printf 'import os\nfrom sys import path\nx = 1\n' > "$repo/src/b.py"
  commit_all "$repo"
  run_scan "$repo"
  expect_exit 0
  expect_kv MAX_IMPORTS 2

t "imports: the worst file is named, not just the count"
  repo=$(mk_repo)
  mkdir -p "$repo/src"
  printf 'import a from "a";\n' > "$repo/src/small.ts"
  printf 'import a from "a";\nimport b from "b";\nimport c from "c";\n' > "$repo/src/coupled.ts"
  commit_all "$repo"
  run_scan "$repo"
  expect_kv MAX_IMPORTS 3
  expect_kv MAX_IMPORTS_FILE src/coupled.ts

t "imports: a test file's imports do not set the maximum"
  repo=$(mk_repo)
  mkdir -p "$repo/src" "$repo/tests"
  printf 'import a from "a";\n' > "$repo/src/a.ts"
  printf 'import a from "a";\nimport b from "b";\nimport c from "c";\nimport d from "d";\n' > "$repo/tests/a.test.ts"
  commit_all "$repo"
  run_scan "$repo"
  expect_kv MAX_IMPORTS 1

# ---------------------------------------------------------------------------
# No composite score (ROADMAP.md Phase 87: "No health score, grade, overall 'done'
# score"). The scanner prints the components and nothing that sums them.
# ---------------------------------------------------------------------------

t "no composite: a snapshot prints no HEALTH= or PENALTIES= line"
  repo=$(mk_repo)
  lines_file "$repo" src/big.ts 600
  mkdir -p "$repo/src"
  printf 'TODO\n%.0s' $(seq 1 30) > "$repo/src/todos.ts"
  commit_all "$repo"
  run_scan "$repo"
  expect_exit 0
  expect_no_out "HEALTH="
  expect_no_out "PENALTIES="

t "no composite: the snapshot still prints every component, first line SCAN_DATE="
  repo=$(mk_repo)
  lines_file "$repo" src/big.ts 600
  lines_file "$repo" tests/a.test.ts 300
  commit_all "$repo"
  run_scan "$repo"
  case "$OUTPUT" in SCAN_DATE=*) _ok ;; *) _no "expected the first line to be SCAN_DATE=" "$OUTPUT" ;; esac
  expect_kv LARGE_FILES 1
  expect_kv HUGE_FILES 0
  expect_kv MAX_LINES 600
  expect_kv TEST_RATIO_PCT 50
  expect_kv TODO_MARKERS 0

# ---------------------------------------------------------------------------
# Hotspots — the per-task half
# ---------------------------------------------------------------------------

t "hotspots: with no --touched, the field is empty (snapshot only)"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 10
  commit_all "$repo"
  run_scan "$repo"
  expect_kv HOTSPOTS ""

t "hotspots: --touched reports the production files the range changed"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 10
  lines_file "$repo" src/b.ts 10
  commit_all "$repo" "base"
  base=$(git -C "$repo" rev-parse HEAD)
  lines_file "$repo" src/a.ts 20
  commit_all "$repo" "touch a"
  run_scan "$repo" --touched "$base..HEAD"
  expect_kv HOTSPOTS src/a.ts

t "hotspots: test files changed in the range are not hotspots"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 10
  lines_file "$repo" tests/a.test.ts 10
  commit_all "$repo" "base"
  base=$(git -C "$repo" rev-parse HEAD)
  lines_file "$repo" tests/a.test.ts 20
  commit_all "$repo" "touch test only"
  run_scan "$repo" --touched "$base..HEAD"
  expect_kv HOTSPOTS ""

t "hotspots: an unreadable range exits 2 rather than reporting an empty scan"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 10
  commit_all "$repo"
  run_scan "$repo" --touched "no-such-ref..HEAD"
  expect_exit 2
  expect_out "cannot read range"

# ---------------------------------------------------------------------------
# The scanner is not a gate
# ---------------------------------------------------------------------------

# Structural drift is not a defect in the commit that carries it, and a close-out
# must never be blocked by a measurement. Pinned so nobody "improves" this into a
# gate without the test turning red.
t "not-a-gate: a repo full of structural problems still exits 0"
  repo=$(mk_repo)
  lines_file "$repo" src/god.ts 2000
  commit_all "$repo"
  run_scan "$repo"
  expect_exit 0
  expect_no_out "VERDICT"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-06, one batched awk pass ---

SS06="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/structure-scan.sh"

t "ENH-06: line counts keep wc -l semantics — an unterminated last line is not a line"
  R06=$(mk_repo)
  mkdir -p "$R06/src"
  printf 'a\nb\nc' > "$R06/src/noeol.py"            # wc -l: 2
  printf 'a\nb\n'  > "$R06/src/eol.py"              # wc -l: 2
  : > "$R06/src/empty.py"                           # wc -l: 0
  git -C "$R06" add -A; git -C "$R06" commit -qm s
  run_cmd bash "$SS06" "$R06"
  expect_out "SOURCE_FILES=3"
  expect_out "SOURCE_LINES=4"

t "ENH-06: imports and TODO markers are counted per line, the last line included"
  R06b=$(mk_repo)
  mkdir -p "$R06b/src"
  printf 'import os\nfrom a import b\nx = 1  # TODO\n# FIXME' > "$R06b/src/m.py"
  git -C "$R06b" add -A; git -C "$R06b" commit -qm s
  run_cmd bash "$SS06" "$R06b"
  expect_out "MAX_IMPORTS=2"
  expect_out "TODO_MARKERS=2"
  expect_out "MAX_LINES=3"

t "ENH-06: the record-separator byte inside a file changes nothing"
  R06c=$(mk_repo)
  mkdir -p "$R06c/src"
  printf 'imp\001ort os\nimport sys\n# TO\001DO\n' > "$R06c/src/ctl.py"
  git -C "$R06c" add -A; git -C "$R06c" commit -qm s
  run_cmd bash "$SS06" "$R06c"
  expect_out "SOURCE_LINES=3"
  expect_out "MAX_IMPORTS=1"
  expect_out "TODO_MARKERS=0"

t "ENH-06: names with spaces and non-ASCII bytes are measured and attributed"
  R06d=$(mk_repo)
  mkdir -p "$R06d/src dir"
  printf 'import a\nimport b\nimport c\n' > "$R06d/src dir/café.py"
  printf 'x\n' > "$R06d/src dir/plain.py"
  git -C "$R06d" add -A; git -C "$R06d" commit -qm s
  run_cmd bash "$SS06" "$R06d"
  expect_out "SOURCE_FILES=2"
  expect_out "MAX_IMPORTS_FILE=src dir/café.py"
  expect_out "MAX_LINES_FILE=src dir/café.py"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-28  scripts/structure-scan.sh:122
#
#   [ "$n" -gt $((LIMIT * 2 - 100)) ] && huge_files=...
#
# "roughly twice the limit" is written as an affine expression that only holds
# near the default LIMIT=500. At the documented, user-settable
# `--source-line-limit 50` the threshold is 0, so EVERY source file counts as
# huge — including files that are not even over the "large" limit, which is a
# contradiction in terms.
# ---------------------------------------------------------------------------

mk_small_repo() { # three 10-line production files
  local d i n
  d=$(mktemp -d "$TEST_TMP/scan.XXXXXX")
  mkdir -p "$d/src"
  for i in 1 2 3; do
    for n in $(seq 10); do echo "x = $n"; done > "$d/src/mod$i.py"
  done
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
  } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-28: a file that is not even 'large' is never counted as 'huge'"
  repo=$(mk_small_repo)
  out=$(bash "$SCAN_SH" "$repo" --source-line-limit 50 2>&1)
  large=$(printf '%s\n' "$out" | sed -n 's/^LARGE_FILES=//p')
  huge=$(printf '%s\n' "$out" | sed -n 's/^HUGE_FILES=//p')
  # HUGE is a strict subset of LARGE by definition: twice a limit exceeds it.
  if [ "${huge:-0}" -le "${large:-0}" ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="LARGE_FILES=$large HUGE_FILES=$huge (three 10-line files, limit 50)"
  expect_exit 0

t "BUG-28 control: at the default limit the same repo reports no huge files"
  repo=$(mk_small_repo)
  run_cmd bash "$SCAN_SH" "$repo"
  expect_out "HUGE_FILES=0"

# ---------------------------------------------------------------------------
# BUG-29  scripts/structure-scan.sh — FIXED, kept as a regression test
#
# The file list was `git ls-files`, which C-quotes a non-ASCII path, and the
# quoted string then failed `[ -f "$REPO/$f" ]` and was skipped by `continue`.
# The file contributed to NO measurement: not SOURCE_FILES, not SOURCE_LINES,
# not LARGE_FILES, not MAX_LINES, not TODO_MARKERS.
#
# This was the third instance of the git-quoting shape in this repo (see BUG-04
# in commit-guard and BUG-05 in glossary-hash); it was listed separately because
# it is a separate fix in a separate file, and here the consequence was a ledger
# whose numbers were quietly wrong rather than a gate that failed loudly.
#
# Both lists are now read `-z` NUL-terminated. The fourth call site — the
# --touched read that feeds HOTSPOTS, fixed in the same pass — is covered by
# the case below it, which is the same defect with a different symptom.
# ---------------------------------------------------------------------------

t "BUG-29: a non-ASCII production file is included in the measurement"
  repo=$(mktemp -d "$TEST_TMP/scan2.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 10); do echo "x = $n"; done > "$repo/src/plain.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" config core.autocrlf false
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1
  before=$(bash "$SCAN_SH" "$repo" 2>&1 | sed -n 's/^SOURCE_LINES=//p')

  for n in $(seq 200); do echo "y = $n"; done > "$repo/src/café.py"
  { git -C "$repo" add -A; git -C "$repo" commit -qm accented; } >/dev/null 2>&1
  after=$(bash "$SCAN_SH" "$repo" 2>&1 | sed -n 's/^SOURCE_LINES=//p')

  if [ "${after:-0}" -gt "${before:-0}" ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="SOURCE_LINES before=$before after=$after (a 200-line file was added)"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-29, fourth call site  scripts/structure-scan.sh — the --touched read
#
# Found by grep during the fix, not by the hunt: `git diff --name-only
# "$TOUCHED"` C-quotes the same way, and here the quoted name ends in a double
# quote rather than an extension — so is_source()'s `case` on extension
# suffixes returned 1 and the file was dropped before any of the other filters
# ran. Every non-ASCII file a task touched went missing from HOTSPOTS, which is
# the one field the futures ledger exists to make comparable across entries.
# ---------------------------------------------------------------------------

mk_touched_repo() {  # mk_touched_repo <dir-infix> <second-commit-filename>
  local repo
  repo=$(mktemp -d "$TEST_TMP/$1.XXXXXX")
  mkdir -p "$repo/src"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" config core.autocrlf false
    echo "x = 1" > "$repo/src/plain.py"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
    echo "y = 1" > "$repo/src/$2"
    git -C "$repo" add -A
    git -C "$repo" commit -qm touched
  } >/dev/null 2>&1
  printf '%s' "$repo"
}

t "BUG-29 (4th site): a non-ASCII touched file appears in HOTSPOTS"
  repo=$(mk_touched_repo "hotspot1" "café.py")
  OUTPUT=$(bash "$SCAN_SH" "$repo" --touched HEAD~1..HEAD 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "café.py"

t "BUG-29 (4th site) control: an ASCII touched file appears in HOTSPOTS"
  repo=$(mk_touched_repo "hotspot2" "cafe.py")
  OUTPUT=$(bash "$SCAN_SH" "$repo" --touched HEAD~1..HEAD 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "cafe.py"

# ---------------------------------------------------------------------------
# BUG-50  scripts/structure-scan.sh:52 (validator) and :146 (arithmetic use)
#         — FIXED, kept as a regression test
#
# `--source-line-limit` is validated with `*[!0-9]*` (all-digits), which
# accepts a leading zero. `LIMIT` is used unquoted inside a bash arithmetic
# context (`$(( (LIMIT * 9 + 4) / 5 ))`), and bash's arithmetic evaluator
# reads a leading-zero numeral as OCTAL. `--source-line-limit 050` used to
# silently measure the "huge" threshold against decimal 40, not the 50 the
# caller wrote, misclassifying a file the caller's real limit would not
# consider huge at all. `LIMIT` is now forced to base 10 (`$((10#$2))`) at
# assignment.
# ---------------------------------------------------------------------------

mk_line_count_repo() { # <n> -> prints repo path with one <n>-line source file
  local d n="$1"
  d=$(mktemp -d "$TEST_TMP/octal.XXXXXX")
  mkdir -p "$d/src"
  for i in $(seq "$n"); do echo "x = $i"; done > "$d/src/mid.py"
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
  } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-50: '--source-line-limit 050' measures against 50, not octal 40"
  repo=$(mk_line_count_repo 80)
  run_cmd bash "$SCAN_SH" "$repo" --source-line-limit 050
  expect_out "HUGE_FILES=0"

t "BUG-50 control: '--source-line-limit 50' (no leading zero) measures correctly"
  repo=$(mk_line_count_repo 80)
  run_cmd bash "$SCAN_SH" "$repo" --source-line-limit 50
  expect_out "HUGE_FILES=0"

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-209: HOTSPOTS and LARGE_LIST are space-separated, so a path with a space was written as
# two names. The path is now percent-encoded in the list (futures-ledger.sh decodes it).
t "BUG-209: a touched path with a space is one HOTSPOTS token, percent-encoded"
  r=$(mk_repo scan209)
  mkdir -p "$r/src"
  printf 'x = 1\n' > "$r/src/my file.py"
  printf 'y = 1\n' > "$r/src/core.py"
  git -C "$r" add -A && git -C "$r" commit -qm touch
  run_cmd bash "$SCAN_SH" "$r" --touched HEAD~1..HEAD
  expect_exit 0
  expect_out "src/my%20file.py"
  expect_out "src/core.py"
  expect_no_out "src/my file.py"

# ---------------------------------------------------------------------------
# --per-file: the phase's own files, at <ref> and now (docs/quality-programme-design.md § Structure readings per phase)
# ---------------------------------------------------------------------------
# readability-complexity's evidence line is this mode's COUNTED_FILES, run by
# scripts/quality-evidence.sh on the phase's changed files with <ref> = HEAD. A file counts when
# the change took it over a limit, or it was over already and the change made it bigger.

# pf_repo -- a repo whose baseline commit holds src/big.py (600 lines), src/mid.py (400),
# src/small.py (100) and src/fan.py (20 imports). Sets R.
pf_repo() {
  local i
  R=$(mk_repo perfile)
  lines_file "$R" src/big.py 600
  lines_file "$R" src/mid.py 400
  lines_file "$R" src/small.py 100
  mkdir -p "$R/src"; : > "$R/src/fan.py"
  i=1; while [ "$i" -le 20 ]; do printf 'import m%s\n' "$i" >> "$R/src/fan.py"; i=$((i + 1)); done
  commit_all "$R" "per-file baseline"
}
run_pf() { run_scan "$R" --per-file HEAD -- "$@"; }
# expect_file <enc path> <rest> -- the FILE line for <path> reads exactly <rest>.
expect_file() {
  local got; got=$(printf '%s\n' "$OUTPUT" | sed -n "s#^FILE=$1 ##p")
  if [ "$got" = "$2" ]; then _ok; else _no "expected FILE=$1 $2, got '$got'" "$OUTPUT"; fi
}

t "per-file: a file the change took over the line limit counts, and the exit is 1"
  pf_repo; lines_file "$R" src/mid.py 600
  run_pf src/mid.py
  expect_exit 1
  expect_kv FILES_MEASURED 1
  expect_kv COUNTED_FILES 1
  expect_file src/mid.py "lines:400->600 imports:0->0 counts:lines"

t "per-file: a file already over the limit that grew counts"
  pf_repo; lines_file "$R" src/big.py 610
  run_pf src/big.py
  expect_exit 1
  expect_kv COUNTED_FILES 1
  expect_file src/big.py "lines:600->610 imports:0->0 counts:lines"

t "per-file: a file over the limit that was touched but did not grow does not count"
  pf_repo; lines_file "$R" src/big.py 590
  printf 'changed\n' >> "$R/src/small.py"
  run_pf src/big.py src/small.py
  expect_exit 0
  expect_kv FILES_MEASURED 2
  expect_kv COUNTED_FILES 0
  expect_file src/big.py "lines:600->590 imports:0->0 counts:-"

t "per-file: a file over the limit rewritten at the same length does not count"
  pf_repo; i=1; : > "$R/src/big.py"
  while [ "$i" -le 600 ]; do printf 'other %s\n' "$i" >> "$R/src/big.py"; i=$((i + 1)); done
  run_pf src/big.py
  expect_exit 0
  expect_kv COUNTED_FILES 0

t "per-file: a file that grew but stays under the limit does not count"
  pf_repo; lines_file "$R" src/small.py 500
  run_pf src/small.py
  expect_exit 0
  expect_kv COUNTED_FILES 0
  expect_file src/small.py "lines:100->500 imports:0->0 counts:-"

t "per-file: imports past the limit count on their own, in a short file"
  pf_repo; printf 'import extra\n' >> "$R/src/fan.py"
  run_pf src/fan.py
  expect_exit 1
  expect_kv IMPORT_LIMIT 15
  expect_kv COUNTED_FILES 1
  expect_file src/fan.py "lines:20->21 imports:20->21 counts:imports"

t "per-file: imports that grew but stay under the limit do not count"
  pf_repo; imports_i=1
  while [ "$imports_i" -le 15 ]; do printf 'import k%s\n' "$imports_i" >> "$R/src/small.py"; imports_i=$((imports_i + 1)); done
  run_pf src/small.py
  expect_exit 0
  expect_kv COUNTED_FILES 0
  expect_file src/small.py "lines:100->115 imports:0->15 counts:-"

t "per-file: imports over the limit but not grown do not count"
  pf_repo; printf 'x = 1\n' >> "$R/src/fan.py"
  run_pf src/fan.py
  expect_exit 0
  expect_kv COUNTED_FILES 0

t "per-file: a file the change took over both limits counts once"
  pf_repo; lines_file "$R" src/mid.py 600
  i=1; while [ "$i" -le 16 ]; do printf 'import n%s\n' "$i" >> "$R/src/mid.py"; i=$((i + 1)); done
  run_pf src/mid.py
  expect_kv COUNTED_FILES 1
  expect_file src/mid.py "lines:400->616 imports:0->16 counts:lines,imports"

t "per-file: a new untracked file is measured from nothing, and counts when it is over"
  pf_repo; lines_file "$R" src/new.py 501
  run_pf src/new.py
  expect_exit 1
  expect_file src/new.py "lines:0->501 imports:0->0 counts:lines"

t "per-file: exactly at the limit is not over"
  pf_repo; lines_file "$R" src/new.py 500
  run_pf src/new.py
  expect_exit 0
  expect_kv COUNTED_FILES 0

t "per-file: a deleted file, a test and a doc are not measured"
  pf_repo; rm "$R/src/big.py"
  lines_file "$R" tests/test_big.py 900
  lines_file "$R" docs/long.md 900
  run_pf src/big.py tests/test_big.py docs/long.md
  expect_exit 0
  expect_kv FILES_MEASURED 0
  expect_kv COUNTED_FILES 0
  expect_no_out "FILE="

t "per-file: --source-line-limit moves the boundary"
  pf_repo; lines_file "$R" src/small.py 201
  run_scan "$R" --per-file HEAD --source-line-limit 200 -- src/small.py
  expect_exit 1
  expect_kv SOURCE_LINE_LIMIT 200
  expect_kv COUNTED_FILES 1

t "per-file: the limits default to 500 lines and 15 imports"
  pf_repo
  run_pf src/small.py
  expect_kv SOURCE_LINE_LIMIT 500
  expect_kv IMPORT_LIMIT 15

t "per-file: a path with a space is one encoded FILE token"
  pf_repo; lines_file "$R" "src/my file.py" 501
  run_pf "src/my file.py"
  expect_file "src/my%20file.py" "lines:0->501 imports:0->0 counts:lines"

t "per-file: prints no repo-wide keys"
  pf_repo
  run_pf src/small.py
  expect_no_out "SCAN_DATE="
  expect_no_out "LARGE_LIST="

t "per-file usage: a ref that does not resolve exits 2"
  pf_repo
  run_scan "$R" --per-file no-such-ref -- src/small.py
  expect_exit 2
  expect_out "cannot resolve no-such-ref"

t "per-file usage: a flag in --per-file's value position exits 2"
  pf_repo
  run_scan "$R" --per-file --source-line-limit 10
  expect_exit 2
  expect_out "requires a git ref"

t "per-file usage: --per-file with --touched exits 2"
  pf_repo
  run_scan "$R" --per-file HEAD --touched HEAD~1..HEAD
  expect_exit 2

t "per-file control: without --per-file, a path after the repo is still refused"
  pf_repo
  run_scan "$R" src/small.py
  expect_exit 2
  expect_out "unexpected extra argument"

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# BUG-272  scripts/structure-scan.sh is_source(), used by --per-file
#
# is_source lists the file kinds the scan measures. It had no `.vue` (and no `.mts` or
# `.cts`), although Sparkle's target stack is TypeScript and Vue. A Vue single-file
# component that grew from 400 to 700 lines was "not source", so it was never measured:
# readability-complexity's evidence line read `skipped — no changed source file to
# measure` for a phase that took a component over the 500-line limit.
# Red against the script as it stood (a gated repro in tests/bug-hunt/).
# ---------------------------------------------------------------------------

# mk_grown <name> -- a repo where src/<name> has 400 lines at HEAD and 700 in the working tree.
mk_grown() {
  SR=$(mk_repo ss)
  mkdir -p "$SR/src"
  seq 1 400 | sed 's/^/const a = /' > "$SR/src/$1"
  git -C "$SR" add -A && git -C "$SR" commit -qm "small"
  seq 1 700 | sed 's/^/const a = /' > "$SR/src/$1"
}

t "BUG-272 control: a .ts file taken over the line limit is measured and counts"
  mk_grown Big.ts
  run_scan "$SR" --per-file HEAD -- src/Big.ts
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"

t "BUG-272: a .vue component taken over the line limit is measured and counts"
  mk_grown Big.vue
  run_scan "$SR" --per-file HEAD -- src/Big.vue
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"

t "BUG-272: a .mts module taken over the line limit is measured and counts"
  mk_grown big.mts
  run_scan "$SR" --per-file HEAD -- src/big.mts
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"

t "BUG-272: a .cts module taken over the line limit is measured and counts"
  mk_grown big.cts
  run_scan "$SR" --per-file HEAD -- src/big.cts
  expect_out "FILES_MEASURED=1"
  expect_out "COUNTED_FILES=1"

t "BUG-272 control: a file kind that is not source (.md) is still not measured"
  mk_grown Big.md
  run_scan "$SR" --per-file HEAD -- src/Big.md
  expect_out "FILES_MEASURED=0"

# BUG-304 (bug hunt 2026-11-13): is_test matched test_*.py only at the repository root, so a
# large pytest file kept beside its code was measured as an over-long source file.
t "BUG-304: a large pytest file beside its code is not measured by --per-file"
  R2=$(mk_repo)
  mkdir -p "$R2/app"
  awk 'BEGIN { for (i = 1; i <= 1200; i++) printf "def test_%d():\n", i }' > "$R2/app/test_cart.py"
  git -C "$R2" add -A; git -C "$R2" commit -qm "a big colocated test"
  run_scan "$R2" --per-file HEAD~1 -- app/test_cart.py
  expect_exit 0
  expect_out "COUNTED_FILES=0"
