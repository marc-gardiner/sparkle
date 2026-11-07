# shellcheck shell=bash
# Shared prologue for the 2026-11-07 bug-hunt repro suite (tests/bug-hunt/*.test.sh).
#
# Every gated case here asserts the CORRECT behaviour of a defect that is still
# unfixed, so every gated case is RED. That would turn the build red for
# everyone, so each one is gated behind one environment variable:
#
#   bash tests/run.sh bug-hunt                     # gate off: every case skips, green
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt   # gate on: the repros run, red
#
# The remediation document (docs/bug-hunt-2026-11-07.md) has one section per BUG
# id. As each bug is fixed, delete that case's `bug_gate` line so it runs
# unconditionally, then move it beside its siblings in tests/hooks/ or
# tests/scripts/ under a "Bug-hunt regression cases" heading (tests/README.md).
# When the last case is un-gated, delete this folder.
#
# Controls (cases named "... control") are NOT gated: they assert neighbouring
# behaviour that is correct today, so a fix that turns one red is too broad.
#
# Sourced instead of $ASSERT: it sources $ASSERT itself and adds the fixtures
# these repros need.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

BUGHUNT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

# bug_gate <BUG-id> -- call as the condition of a case's `if !`. With the gate
# off it records one passing assertion naming the skip (the runner fails a file
# that asserts nothing) and returns 0, so `if ! bug_gate X; then ...; fi` skips
# the body. With SPARKLE_BUGHUNT=1 it returns 1 and the body runs.
bug_gate() {
  if [ "${SPARKLE_BUGHUNT:-0}" = "1" ]; then
    return 1
  fi
  STATUS=0 OUTPUT="skipped $1 (set SPARKLE_BUGHUNT=1 to run the repros)"
  expect_out "skipped $1"
  return 0
}

# A fake AWS key, assembled so this file never carries the credential shape
# itself (the secrets hook must not fire on the test suite's own commits).
FAKE_AWS_KEY="AKIA""ABCDEFGHIJKLMNOP"

# run_hook <hook-path> <command-string> <cwd> -- the PreToolUse payload Claude
# Code sends for a Bash call (https://code.claude.com/docs/en/hooks), built with
# jq so quoting inside <command-string> is never a shell problem. Sets STATUS
# and OUTPUT (stdout and stderr merged).
run_hook() {
  local hook="$1" cmd="$2" cwd="$3" json
  json=$(jq -n --arg cmd "$cmd" --arg cwd "$cwd" \
    '{tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')
  OUTPUT=$(printf '%s' "$json" | bash "$hook" 2>&1)
  STATUS=$?
}
