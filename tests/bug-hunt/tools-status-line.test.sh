#!/usr/bin/env bash
# Repro tests for tools/context-status-line/. See .untracked/bug-hunt-2026-08-28.md.

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-16  install.sh:66
#
# --help prints the header block with
#   sed -n '2,/^# ===========$/p' "$0"
# but the file's separator is `# ` followed by SIXTY '=' characters, not
# eleven. The range terminator therefore never matches, sed runs to EOF, and
# `--help` dumps the entire installer -- ANSI colour definitions, jq
# invocations and all -- instead of the usage block.
# ---------------------------------------------------------------------------

t "BUG-16: --help prints the usage block, not the whole script"
if ! bug_gate BUG-16; then
  script_lines=$(wc -l < "$CSL_INSTALL")
  run_cmd bash "$CSL_INSTALL" --help
  help_lines=$(printf '%s\n' "$OUTPUT" | wc -l)
  # The header block is ~25 lines; the file is >100. Half the file is a
  # generous ceiling that still separates "the usage block" from "everything".
  if [ "$help_lines" -lt $((script_lines / 2)) ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="help printed $help_lines of the script's $script_lines lines"
  expect_exit 0
fi

t "BUG-16: --help does not leak the script's implementation"
if ! bug_gate BUG-16; then
  run_cmd bash "$CSL_INSTALL" --help
  expect_no_out "jq '.statusLine"
fi

# ---------------------------------------------------------------------------
# BUG-17  context-poller.sh:41
#
#   trap "rm -f $LOCK_FILE" EXIT
#
# The expansion is inside DOUBLE quotes, so the path is baked into the trap
# body unquoted. $TMPDIR containing a space -- the ordinary Windows case, and
# the reason tests/lib/assert.sh ships mk_repo_spacey at all -- splits it into
# separate arguments: the lock is never removed, and `rm -f` is pointed at
# whatever the fragments happen to name.
#
# The poller exits 1 immediately when given no session id, which is after the
# lock is taken and the trap installed -- so this needs no `claude` binary.
# ---------------------------------------------------------------------------

t "BUG-17: the poller removes its own lock when TMPDIR contains a space"
if ! bug_gate BUG-17; then
  spacey=$(mktemp -d "$TEST_TMP/tmp dir.XXXXXX")
  lock="$spacey/claude-context-poller.lock"
  rm -f "$lock"
  OUTPUT=$(TMPDIR="$spacey" bash "$CSL_CONTEXT_POLLER" 2>&1)
  if [ -f "$lock" ]; then
    STATUS=1
    OUTPUT="lock still present after the poller exited: $lock"
  else
    STATUS=0
  fi
  expect_exit 0
fi

t "BUG-17 control: with a space-free TMPDIR the lock is removed"
if ! bug_gate BUG-17; then
  plain=$(mktemp -d "$TEST_TMP/tmpdir.XXXXXX")
  lock="$plain/claude-context-poller.lock"
  rm -f "$lock"
  OUTPUT=$(TMPDIR="$plain" bash "$CSL_CONTEXT_POLLER" 2>&1)
  if [ -f "$lock" ]; then STATUS=1; else STATUS=0; fi
  OUTPUT="lock present after exit: $([ -f "$lock" ] && echo yes || echo no)"
  expect_exit 0
fi
