# shellcheck shell=bash
# Sourced, not run. The code hash a kept reading carries, and the check its reader runs.
#
# Build's verifier runs a command (coverage, evals, latency) and keeps what it measured; the
# Sparkle-files update reads the record back. HEAD does not move inside a phase, so a record tied
# to HEAD alone still reads as current after code changed on disk: an adversarial-check fix, then
# the standards check, run no verifier again. The record therefore carries the code hash of the
# work tree too (scripts/lib/code-hash.sh, the value commit-guard's tests-proven compares), and its reader
# refuses a record whose hash is not the work tree's now. The hash leaves out `.sparkle/`, so the
# Sparkle-files update's own writes to the task file do not trip it.
#
# Used by scripts/diff-coverage.sh, scripts/eval-run.sh and scripts/latency-apdex.sh. A new kept
# reading writes kept_code_line and reads with kept_record_ok, so it cannot forget the check.
#
# kept_code_line <root> -- prints `code: <hash>` for <root>'s work tree, or `code: unknown` when
#   the hash cannot be taken. Unknown never matches, so a reader refuses such a record.
# kept_record_ok <record> <root> -- 0 when the `code:` line in the record's first lines is the
#   work tree's hash now; 1 otherwise (no such line, `unknown`, or another hash).

# shellcheck source=code-hash.sh
. "$(dirname "${BASH_SOURCE[0]}")/code-hash.sh"

kept_code_line() {
  local h
  h=$(code_hash_worktree "$1" 2>/dev/null) || h=""
  printf 'code: %s\n' "${h:-unknown}"
}

kept_record_ok() {
  local rec now
  rec=$(head -n 4 "$1" 2>/dev/null | sed -n 's/^code: //p' | head -n 1 | tr -d '\r')
  [ -n "$rec" ] && [ "$rec" != unknown ] || return 1
  now=$(code_hash_worktree "$2" 2>/dev/null) || return 1
  [ -n "$now" ] && [ "$rec" = "$now" ]
}
