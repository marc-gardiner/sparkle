#!/usr/bin/env bash
# Tests for scripts/docs-review-scan.sh --coverage <report>: every doc the scan lists is in the
# report's `## Checked` or `## Not checked` list exactly once. The `missing` lines are the
# subtraction that makes "what was not read" worked out and never typed.
#
# Each problem has a control beside it: a report that is right, which must pass.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/docs-review-scan.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }
mk_d() { D=$(mktemp -d "$TEST_TMP/d.XXXXXX"); git -C "$D" init -q; git -C "$D" config core.autocrlf false; }
put() { mkdir -p "$(dirname "$D/$1")"; printf '%s\n' "$2" > "$D/$1"; }
base() { gc "$D" add -A && gc "$D" commit -qm base; }
# report <text> -- the review report, in R.
report() { R="$TEST_TMP/report.$RANDOM.md"; printf '%s\n' "$1" > "$R"; }
run_cov() { OUTPUT=$(cd "$D" && bash "$SCAN" --coverage "$R" "$@" 2>&1); STATUS=$?; }

mk_three() { mk_d; put README.md '# R'; put docs/a.md '# a'; put docs/b.md '# b'; base; }

t "coverage: a report that lists every doc once passes"
  mk_three
  report '# Docs review 2026-11-17
## Scope
- docs/zzz.md is named here and is not a checked doc
## Checked
- README.md — 3 claim(s) read
- `docs/a.md`
## Not checked
- docs/b.md — too large for one pass
## Decisions
- docs/zzz.md again'
  run_cov
  expect_exit 0
  expect_out "coverage: 3 doc(s) scanned, 2 checked, 1 not checked"
  expect_out "coverage: PASS"
  expect_no_out "coverage: missing"

t "coverage: a doc in neither list is missing, and the report fails"
  mk_three
  report '## Checked
- README.md
## Not checked
- docs/a.md'
  run_cov
  expect_exit 1
  expect_out "coverage: 3 doc(s) scanned, 1 checked, 1 not checked"
  expect_out "coverage: missing docs/b.md"
  expect_out "coverage: FAIL (1 problem(s))"
  expect_no_out "coverage: PASS"

t "coverage: a doc in both lists, or twice in one, is named once"
  mk_three
  report '## Checked
- README.md
- docs/a.md
- docs/a.md
## Not checked
- docs/b.md
- README.md'
  run_cov
  expect_exit 1
  expect_out "coverage: twice README.md"
  expect_out "coverage: twice docs/a.md"
  expect_no_out "coverage: twice docs/b.md"
  expect_out "coverage: FAIL (2 problem(s))"

t "coverage: a path the scan did not list is unknown"
  mk_three
  report '## Checked
- README.md
- docs/a.md
- docs/ghost.md
## Not checked
- docs/b.md'
  run_cov
  expect_exit 1
  expect_out "coverage: unknown docs/ghost.md"
  expect_out "coverage: FAIL (1 problem(s))"

t "coverage: every kind of problem is counted, in the order missing, twice, unknown"
  mk_three
  report '## Checked
- README.md
- README.md
- docs/ghost.md'
  run_cov
  expect_exit 1
  expect_out "coverage: 3 doc(s) scanned, 3 checked, 0 not checked
coverage: missing docs/a.md
coverage: missing docs/b.md
coverage: twice README.md
coverage: unknown docs/ghost.md
coverage: FAIL (4 problem(s))"

t "coverage: the summary line is the first line of output"
  mk_three
  report '## Checked
- README.md'
  run_cov
  FIRST=$(printf '%s\n' "$OUTPUT" | head -n 1)
  case "$FIRST" in "coverage: 3 doc(s) scanned"*) _ok ;; *) _no "the first line is not the summary" "$FIRST" ;; esac

t "coverage: only the Checked and Not checked sections count, and a sub-heading stays in its section"
  mk_three
  report '## Loaded every session
- README.md — 100 bytes
## Checked every doc
- docs/a.md
## Checked
- README.md
### Larger docs
- docs/a.md
## Not checked
- docs/b.md
### Why
- docs/ghost.md is only a note under a sub-heading of Not checked'
  run_cov
  expect_exit 1
  expect_out "coverage: unknown docs/ghost.md"
  expect_no_out "coverage: missing"
  expect_no_out "coverage: twice"
  expect_out "coverage: 3 doc(s) scanned, 2 checked, 2 not checked"

t "coverage: a section name is read whatever its case, and * and + bullets count"
  mk_three
  report '## CHECKED
* README.md
+ docs/a.md
## not checked
- docs/b.md'
  run_cov
  expect_exit 0
  expect_out "coverage: PASS"

t "coverage: a leading ./ on a path is the same path"
  mk_three
  report '## Checked
- ./README.md
- ./docs/a.md
## Not checked
- ./docs/b.md'
  run_cov
  expect_exit 0

t "coverage: a note after an em dash is not part of the path, and a path with a space is whole"
  mk_d; put "my docs/a b.md" '# a'; put README.md '# R'; base
  report '## Checked
- my docs/a b.md — 4 claim(s) read, 1 wrong
- README.md — none'
  run_cov
  expect_exit 0
  expect_out "coverage: PASS"

t "coverage: --scope limits the docs the report is held to"
  mk_three
  report '## Checked
- docs/a.md
## Not checked
- docs/b.md'
  run_cov --scope docs
  expect_exit 0
  expect_out "coverage: 2 doc(s) scanned, 1 checked, 1 not checked"
  report '## Checked
- docs/a.md
- README.md
## Not checked
- docs/b.md'
  run_cov --scope docs
  expect_exit 1
  expect_out "coverage: unknown README.md"

t "coverage: a repo with no docs and an empty list passes"
  mk_d; put src/a.py 'x'; base
  report '# Docs review
## Checked
## Not checked'
  run_cov
  expect_exit 0
  expect_out "coverage: 0 doc(s) scanned, 0 checked, 0 not checked"

t "coverage: a missing report exits 2"
  mk_three
  OUTPUT=$(cd "$D" && bash "$SCAN" --coverage "$TEST_TMP/no-such-report.md" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "no such report"
  expect_no_out "coverage: PASS"

t "coverage: an empty report exits 2"
  mk_three
  : > "$TEST_TMP/empty-report.md"; printf '\n  \n' >> "$TEST_TMP/empty-report.md"
  OUTPUT=$(cd "$D" && bash "$SCAN" --coverage "$TEST_TMP/empty-report.md" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "the report is empty"

t "coverage: --role and --drift do not go with --coverage"
  mk_three
  report '## Checked
- README.md'
  run_cov --role forward=README.md
  expect_exit 2
  expect_out "--coverage takes only --root and --scope"
  run_cov --drift "$R"
  expect_exit 2

t "coverage: a report with neither section lists every doc as missing"
  mk_three
  report '# Docs review
## Findings
- README.md is wrong somewhere'
  run_cov
  expect_exit 1
  expect_out "coverage: missing README.md"
  expect_out "coverage: missing docs/a.md"
  expect_out "coverage: missing docs/b.md"
  expect_out "coverage: FAIL (3 problem(s))"
