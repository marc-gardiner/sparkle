#!/usr/bin/env bash
# Repro tests for the lint and structural-measurement scripts.
# See .untracked/bug-hunt-2026-08-28.md.

. "$(dirname "$0")/gate.sh"

STRUCTURE_SCAN="$BUGHUNT_ROOT/scripts/structure-scan.sh"
FUTURES_LEDGER="$BUGHUNT_ROOT/scripts/futures-ledger.sh"

# ---------------------------------------------------------------------------
# BUG-27  scripts/taxonomy-lint.sh:266,271-273
#
# T-003 finds the Priority with `^\*\*Priority\*\*:` and T-004 finds
# Given/When/Then with `^(\*\*Given\*\*|Given)` — both anchored at column 0, so
# the ordinary markdown form `- **Priority**: MUST` inside an AC block is not
# seen. T-003 is ERROR severity and gates /sparkle:plan and /sparkle:build, so a
# correctly-specified AC is rejected for its bullet.
#
# T-005 in the SAME file already tolerates the bulleted form
# (`^[[:space:]]*[-*]?[[:space:]]*\*\*"$field"\*\*:`, line 325) — the fix landed
# on one rule and not on its siblings.
# ---------------------------------------------------------------------------

write_task() { # write_task <file> <priority-line> <given-line>
  cat > "$1" <<EOF
---
slug: demo
---

# Demo

## Specification

**Feature Type**: End-User Feature

### Acceptance Criteria

#### AC-HAPPY-1: the thing works

$2
$3
**When** the user clicks it
**Then** it works
EOF
}

t "BUG-27: a bulleted '- **Priority**: MUST' satisfies T-003"
if ! bug_gate BUG-27; then
  write_task "$TEST_TMP/bulleted.md" '- **Priority**: MUST' '- **Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/bulleted.md"
  expect_exit 0
  expect_no_out "T-003"
fi

t "BUG-27 control: the column-0 form passes"
if ! bug_gate BUG-27; then
  write_task "$TEST_TMP/plainac.md" '**Priority**: MUST' '**Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/plainac.md"
  expect_exit 0
fi

t "BUG-27 control: a genuinely missing Priority is still an error"
if ! bug_gate BUG-27; then
  write_task "$TEST_TMP/noprio.md" '' '**Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/noprio.md"
  expect_out "T-003"
fi

# ---------------------------------------------------------------------------
# BUG-28  scripts/structure-scan.sh:122
#
#   [ "$n" -gt $((LIMIT * 2 - 100)) ] && huge_files=...
#
# "roughly twice the limit" is written as an affine expression that only holds
# near the default LIMIT=500. At the documented, user-settable
# `--source-line-limit 50` the threshold is 0, so EVERY source file counts as
# huge — including files that are not even over the "large" limit, which is a
# contradiction in terms. HUGE_FILES feeds the health score at -3 apiece.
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
if ! bug_gate BUG-28; then
  repo=$(mk_small_repo)
  out=$(bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 50 2>&1)
  large=$(printf '%s\n' "$out" | sed -n 's/^LARGE_FILES=//p')
  huge=$(printf '%s\n' "$out" | sed -n 's/^HUGE_FILES=//p')
  # HUGE is a strict subset of LARGE by definition: twice a limit exceeds it.
  if [ "${huge:-0}" -le "${large:-0}" ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="LARGE_FILES=$large HUGE_FILES=$huge (three 10-line files, limit 50)"
  expect_exit 0
fi

t "BUG-28 control: at the default limit the same repo reports no huge files"
if ! bug_gate BUG-28; then
  repo=$(mk_small_repo)
  run_cmd bash "$STRUCTURE_SCAN" "$repo"
  expect_out "HUGE_FILES=0"
fi

# ---------------------------------------------------------------------------
# BUG-29  scripts/structure-scan.sh:105,109
#
# The file list is `git ls-files`, which C-quotes a non-ASCII path, and the
# quoted string then fails `[ -f "$REPO/$f" ]` and is skipped by `continue`.
# The file contributes to NO measurement: not SOURCE_FILES, not SOURCE_LINES,
# not LARGE_FILES, not MAX_LINES, not TODO_MARKERS.
#
# This is the third instance of the git-quoting shape in this repo (see BUG-04
# in commit-guard and BUG-05 in glossary-hash); it is listed separately because
# it is a separate fix in a separate file, and here the consequence is a ledger
# whose numbers are quietly wrong rather than a gate that fails loudly.
# ---------------------------------------------------------------------------

t "BUG-29: a non-ASCII production file is included in the measurement"
if ! bug_gate BUG-29; then
  repo=$(mktemp -d "$TEST_TMP/scan2.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 10); do echo "x = $n"; done > "$repo/src/plain.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1
  before=$(bash "$STRUCTURE_SCAN" "$repo" 2>&1 | sed -n 's/^SOURCE_LINES=//p')

  for n in $(seq 200); do echo "y = $n"; done > "$repo/src/café.py"
  { git -C "$repo" add -A; git -C "$repo" commit -qm accented; } >/dev/null 2>&1
  after=$(bash "$STRUCTURE_SCAN" "$repo" 2>&1 | sed -n 's/^SOURCE_LINES=//p')

  if [ "${after:-0}" -gt "${before:-0}" ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="SOURCE_LINES before=$before after=$after (a 200-line file was added)"
  expect_exit 0
fi

# ---------------------------------------------------------------------------
# BUG-30  scripts/futures-ledger.sh:163 vs scripts/structure-scan.sh:122
#
# structure-scan already answers "is a file at roughly twice the limit?" and
# publishes it as HUGE_FILES=, derived from the run's own --source-line-limit.
# futures-ledger parses that key into SCAN_HUGE_FILES (line 62) and then never
# reads it: T2 is re-derived from MAX_LINES against a hardcoded 900.
#
# So for any project whose line limit is not the default 500, T2 — described in
# its own comment as "the leverage point the phase is built around" — cannot
# fire. Verified: a 400-line file under a 200-line limit gives HUGE_FILES=1 and
# no threshold at all.
# ---------------------------------------------------------------------------

t "BUG-30: T2 fires when the scanner itself reports a file at twice the limit"
if ! bug_gate BUG-30; then
  repo=$(mktemp -d "$TEST_TMP/scan3.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 400); do echo "x = $n"; done > "$repo/src/big.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1

  scan="$TEST_TMP/scan-out.txt"
  bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 200 > "$scan" 2>&1
  # Precondition: the scanner agrees the file is huge for THIS project's limit.
  huge=$(sed -n 's/^HUGE_FILES=//p' "$scan")
  if [ "${huge:-0}" -lt 1 ]; then
    STATUS=1; OUTPUT="fixture no longer reproduces: HUGE_FILES=$huge"
    expect_exit 0
  else
    OUTPUT=$(bash "$FUTURES_LEDGER" "$TEST_TMP/ledger.md" check "$scan" 2>&1)
    STATUS=$?
    expect_out "T2-file-at-leverage-size"
  fi
fi

t "BUG-30 control: at the default limit a 1000-line file does fire T2"
if ! bug_gate BUG-30; then
  repo=$(mktemp -d "$TEST_TMP/scan4.XXXXXX")
  mkdir -p "$repo/src"
  for n in $(seq 1000); do echo "x = $n"; done > "$repo/src/big.py"
  {
    git -C "$repo" init -q -b main
    git -C "$repo" config user.email "test@example.invalid"
    git -C "$repo" config user.name "Sparkle Test"
    git -C "$repo" add -A
    git -C "$repo" commit -qm baseline
  } >/dev/null 2>&1
  scan="$TEST_TMP/scan-out2.txt"
  bash "$STRUCTURE_SCAN" "$repo" > "$scan" 2>&1
  run_cmd bash "$FUTURES_LEDGER" "$TEST_TMP/ledger2.md" check "$scan"
  expect_out "T2-file-at-leverage-size"
fi
