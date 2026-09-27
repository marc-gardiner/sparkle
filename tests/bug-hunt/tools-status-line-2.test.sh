#!/usr/bin/env bash
# Regression test for tools/context-status-line/status-helper.sh.
# Found by the 2026-09-26 hunt (ROADMAP.md Phase 85); fixed in 9.1.7.

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-39  tools/context-status-line/status-helper.sh:46
#
#   MATCH=$(grep -rl "\"pid\":$WALK" "$HOME/.claude/sessions/" 2>/dev/null | head -1)
#
# The PID lookup was an unanchored substring match: no trailing delimiter
# (',', '}') or word boundary. Since PIDs are digit strings, this was
# satisfied by any session file whose PID has $WALK as a numeric PREFIX. If
# the real ancestor PID is e.g. 12 and no session file contains exactly
# "pid":12 but one contains "pid":123 (a different, concurrent session),
# grep matched that unrelated file and the status line silently reported the
# WRONG session's context percentage / token counts as if they were its own
# — a silent cross-session data mix, not a crash, and it looks like a
# perfectly plausible (if wrong) percentage.
#
# These cases run the real script. An earlier version of this repro ran its
# own copy of the grep, so it could not tell whether the script was fixed.
# ---------------------------------------------------------------------------

# mk_csl_home <session-pid> <session-id> — a scratch $HOME holding one session
# file, plus a fresh cache for that session reporting 42%. Prints "home tmp".
mk_csl_home() {
  local h
  h=$(mktemp -d "$TEST_TMP/cslhome.XXXXXX")
  mkdir -p "$h/.claude/sessions" "$h/tmp"
  printf '{"pid":%s,"sessionId":"%s"}\n' "$1" "$2" > "$h/.claude/sessions/s.json"
  printf '{"percent":42,"tokens_used":"84k","tokens_total":"200k","source":"session"}\n' \
    > "$h/tmp/claude-ctx-$2.json"
  printf '%s %s' "$h" "$h/tmp"
}

# Run through a redirect, not `$(...)`, so the script's $PPID is this file's
# own $$ — the same PID chain tests/tools/context-status-line/status-helper.test.sh uses.
run_helper() {
  local out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  HOME="$1" TMPDIR="$2" bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  STATUS=$?
  OUTPUT=$(cat "$out")
}

t "BUG-39: an ancestor PID that is a numeric prefix of another session's PID does not match that other session"
  # The only session file belongs to PID "$$"9 — this shell's PID with one
  # more digit. The walk starts at $$, which must NOT match it.
  read -r home tmp <<< "$(mk_csl_home "${$}9" "wrong-session")"
  run_helper "$home" "$tmp"
  expect_exit 0
  expect_no_out "Context: 42%"
  expect_out "Context: ~"

t "BUG-39 control: an exact 'pid' match still finds the right session file"
  read -r home tmp <<< "$(mk_csl_home "$$" "right-session")"
  run_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: 42% | 84k/200k |"
