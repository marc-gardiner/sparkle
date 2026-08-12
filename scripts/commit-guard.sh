#!/usr/bin/env bash
# Deterministic commit-integrity gate for /sparkle:build Step 11.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. The build
# orchestrator runs this and obeys the exit code; it does not decide.
#
# Usage:
#   commit-guard.sh <worktree> [ref] [--expect <file-with-newline-list>]
#     <worktree>        absolute path to the feature worktree
#     ref               commit to check (default HEAD)
#     --expect <file>   newline list of files the phase's sub-agents reported writing (C3)
#
# There is deliberately NO override/skip flag: a gate the caller can self-waive is not a gate.
#
# Checks:
#   C1 clean-tree       no uncommitted changes to TRACKED files remain (else a tracked file was
#                       modified outside the phase commit). Untracked files are ignored on purpose:
#                       pre-existing operator scratch (?? entries) is not the phase's signal, and
#                       conflating it caused a 100% false-positive rate. C3 --expect still catches
#                       an expected-but-missing (forgotten git add) file.
#   C3 reported-present every --expect file appears in the commit
#   C5 no-session-link  the commit message carries no account-gated claude.ai/code/session_
#                       link (ROADMAP.md Phase 2). scripts/pr-body-guard.sh B2 already checks PR
#                       bodies for this; a commit message is more permanent -- baked into history
#                       rather than editable after the fact -- so it gets the same check. (C2 and
#                       C4 are deliberately not reused here: C2 was the removed test-presence
#                       check, see the note below; C4 is reserved in ROADMAP.md for the
#                       not-yet-built characterization check, so this is C5 to avoid a collision.)
# Exit 0 = PASS, 1 = FAIL (prints offending files), 2 = usage/error.
#
# NOTE (2026-08-08, Marc): the prior C2 check ("any production file in the commit
# requires >=1 test file") was removed on purpose, not renumbered away. Sparkle
# trusts the TDD mandate and the quality engineering strategy
# (docs/quality-engineering-strategy.md) to keep tests paired with code, backed by
# a human watching the work rather than a script classifying file types. C1 and C3
# keep their original labels — there is deliberately no "C2" here now, so the gap
# in the numbering isn't mistaken for a bug.

set -o pipefail

WT=""; REF="HEAD"; EXPECT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --expect) EXPECT="${2:-}"; shift ;;
    -*) echo "commit-guard: unknown flag $1" >&2; exit 2 ;;
    *) if [ -z "$WT" ]; then WT="$1"; else REF="$1"; fi ;;
  esac
  shift
done
[ -z "$WT" ] && { echo "commit-guard: usage: commit-guard.sh <worktree> [ref] [--expect <file>]" >&2; exit 2; }

changed=$(git -C "$WT" diff-tree --no-commit-id --name-only -r "$REF" 2>/dev/null) || { echo "commit-guard: cannot read commit $REF in $WT" >&2; exit 2; }
# --untracked-files=no: C1 fails only on uncommitted changes to TRACKED files. Pre-existing untracked
# scratch (?? entries) is unrelated operator noise, not the phase's signal, and was a 100% false-positive.
dirty=$(git -C "$WT" status --porcelain --untracked-files=no 2>/dev/null)

fail=0; reasons=""
add_fail() { fail=1; reasons="$reasons
  - $1"; }

[ -n "$dirty" ] && add_fail "C1 clean-tree: uncommitted changes to tracked files remain after the phase commit (modified outside the phase commit?): $(printf '%s' "$dirty" | tr '\n' ' ' | cut -c1-200)"

if [ -n "$EXPECT" ] && [ -f "$EXPECT" ]; then
  while IFS= read -r ef; do
    [ -z "$ef" ] && continue
    printf '%s\n' "$changed" | grep -Fxq "$ef" || add_fail "C3 reported-present: expected file not in commit: $ef"
  done < "$EXPECT"
fi

commit_msg=$(git -C "$WT" log -1 --format=%B "$REF" 2>/dev/null)
case "$commit_msg" in
  *"claude.ai/code/session_"*) add_fail "C5 no-session-link: commit message contains an account-gated claude.ai/code/session_ link -- dead for every reviewer but the author, and permanent once merged" ;;
esac

echo "commit-guard: ref=$REF"
if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  printf '%s\n' "$reasons" | sed '/^$/d'
  exit 1
fi
echo "VERDICT: PASS"
exit 0
