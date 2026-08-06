#!/usr/bin/env bash
# Deterministic commit-integrity gate for /sparkle:build Step 11.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. (A model, even a
# dedicated one handed the rule, will emit "prod>0 test=0 -> PASS"; a script will not.)
# The build orchestrator runs this and obeys the exit code; it does not decide.
#
# Usage:
#   commit-guard.sh <worktree> [ref] [--expect <file-with-newline-list>]
#     <worktree>        absolute path to the feature worktree
#     ref               commit to check (default HEAD)
#     --expect <file>   newline list of files the phase's sub-agents reported writing (C3)
#
# There is deliberately NO override/skip flag: a gate the caller can self-waive is not a gate.
# The only override for a genuinely test-free-but-has-source phase is a HUMAN, via escalation.
#
# Checks (filenames only, no content reads):
#   C1 clean-tree       no uncommitted changes to TRACKED files remain (else a tracked file was
#                       modified outside the phase commit). Untracked files are ignored on purpose:
#                       pre-existing operator scratch (?? entries) is not the phase's signal, and
#                       conflating it caused a 100% false-positive rate. C3 --expect still catches
#                       an expected-but-missing (forgotten git add) file.
#   C2 TDD-invariant    any production file in the commit => >=1 test file in the commit (no exceptions)
#   C3 reported-present every --expect file appears in the commit
# Exit 0 = PASS, 1 = FAIL (prints counts + offending files), 2 = usage/error.

set -o pipefail

WT=""; REF="HEAD"; EXPECT=""
while [ $# -gt 0 ]; do
  case "$1" in
    # NO --test-optional / --skip / override flag: a gate the orchestrator can self-waive is not
    # a gate (it was observed re-running with --test-optional to bypass a failing frontend phase).
    # prod>0 => tests required, period. The only override is HUMAN escalation via the recovery ladder.
    --expect) EXPECT="${2:-}"; shift ;;
    -*) echo "commit-guard: unknown flag $1" >&2; exit 2 ;;
    *) if [ -z "$WT" ]; then WT="$1"; else REF="$1"; fi ;;
  esac
  shift
done
[ -z "$WT" ] && { echo "commit-guard: usage: commit-guard.sh <worktree> [ref] [--test-optional] [--expect <file>]" >&2; exit 2; }

changed=$(git -C "$WT" diff-tree --no-commit-id --name-only -r "$REF" 2>/dev/null) || { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
# --untracked-files=no: C1 fails only on uncommitted changes to TRACKED files. Pre-existing untracked
# scratch (?? entries) is unrelated operator noise, not the phase's signal, and was a 100% false-positive.
dirty=$(git -C "$WT" status --porcelain --untracked-files=no 2>/dev/null)

# NOTE: the path branch is anchored with (^|/) so it matches a repo-root-relative
# tests/ dir too. `git diff-tree --name-only` (line 39) emits paths with NO leading
# slash (e.g. "tests/unit/foo/test_bar.py"), so a bare "/tests?/" never matched a
# top-level tests/ tree and false-failed C2 on every commit whose tests live there.
TEST_RE='(\.(test|spec)\.)|(/__tests__/)|((^|/)tests?/)'
SRC_RE='\.(ts|tsx|js|jsx|mjs|cjs|py|go|rb|java|rs|kt|swift)$'

prod=0; test=0; prod_files=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if printf '%s' "$f" | grep -Eq "$TEST_RE"; then
    test=$((test + 1))
  elif printf '%s' "$f" | grep -Eq "$SRC_RE"; then
    prod=$((prod + 1)); prod_files="$prod_files $f"
  fi
done <<EOF
$changed
EOF

fail=0; reasons=""
add_fail() { fail=1; reasons="$reasons
  - $1"; }

[ -n "$dirty" ] && add_fail "C1 clean-tree: uncommitted changes to tracked files remain after the phase commit (modified outside the phase commit?): $(printf '%s' "$dirty" | tr '\n' ' ' | cut -c1-200)"

if [ "$prod" -gt 0 ] && [ "$test" -eq 0 ]; then
  add_fail "C2 TDD-invariant: $prod production file(s) committed with 0 test files —${prod_files}"
fi

if [ -n "$EXPECT" ] && [ -f "$EXPECT" ]; then
  while IFS= read -r ef; do
    [ -z "$ef" ] && continue
    printf '%s\n' "$changed" | grep -Fxq "$ef" || add_fail "C3 reported-present: expected file not in commit: $ef"
  done < "$EXPECT"
fi

echo "commit-guard: ref=$REF prod=$prod test=$test"
if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  printf '%s\n' "$reasons" | sed '/^$/d'
  exit 1
fi
echo "VERDICT: PASS"
exit 0