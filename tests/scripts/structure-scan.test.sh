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
# Nothing here asserts a health score is "good". The scanner has no opinion and no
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
# Health score — a headline over the components, reproducible from them
# ---------------------------------------------------------------------------

t "health: a clean repo with tests scores 100"
  repo=$(mk_repo)
  lines_file "$repo" src/a.ts 100
  lines_file "$repo" tests/a.test.ts 100
  commit_all "$repo"
  run_scan "$repo"
  expect_kv HEALTH 100
  expect_kv PENALTIES "large:0 huge:0 imports:0 tests:0 todo:0"

t "health: every penalty term is reported separately so the drifting dimension is visible"
  repo=$(mk_repo)
  lines_file "$repo" src/big.ts 600
  commit_all "$repo"
  run_scan "$repo"
  expect_out "PENALTIES=large:2"
  expect_out "tests:20"        # no tests at all: the ratio floor

t "health: the score is the components — 100 minus the printed penalties"
  repo=$(mk_repo)
  lines_file "$repo" src/big.ts 600
  lines_file "$repo" tests/a.test.ts 300
  commit_all "$repo"
  run_scan "$repo"
  # large:2 (one file over 500), tests:0 (300/600 = 50%), everything else 0
  expect_kv HEALTH 98

t "health: never goes below zero"
  repo=$(mk_repo)
  n=1
  while [ "$n" -le 12 ]; do lines_file "$repo" "src/big$n.ts" 1000; n=$((n + 1)); done
  mkdir -p "$repo/src"
  printf 'TODO\n%.0s' $(seq 1 200) > "$repo/src/todos.ts"
  commit_all "$repo"
  run_scan "$repo"
  expect_exit 0
  expect_out "HEALTH=3"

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
