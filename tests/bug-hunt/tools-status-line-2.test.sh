#!/usr/bin/env bash
# Repro test for tools/context-status-line/status-helper.sh.
# Found by the 2026-09-26 hunt (ROADMAP.md Phase 85). Not fixed yet.
#
# Gated behind bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-39  tools/context-status-line/status-helper.sh:46
#
#   MATCH=$(grep -rl "\"pid\":$WALK" "$HOME/.claude/sessions/" 2>/dev/null | head -1)
#
# The PID lookup is an unanchored substring match: no trailing delimiter
# (',', '}') or word boundary. Since PIDs are digit strings, this is
# satisfied by any session file whose PID has $WALK as a numeric PREFIX. If
# the real ancestor PID is e.g. 12 and no session file contains exactly
# "pid":12 but one contains "pid":123 (a different, concurrent session),
# grep matches that unrelated file and the status line silently reports the
# WRONG session's context percentage / token counts as if they were its own
# — a silent cross-session data mix, not a crash, and it looks like a
# perfectly plausible (if wrong) percentage.
# ---------------------------------------------------------------------------

t "BUG-39: an ancestor PID that is a numeric prefix of another session's PID does not match that other session"
  if bug_gate "BUG-39"; then
    sessions=$(mktemp -d "$TEST_TMP/sessions.XXXXXX")
    # No session file carries exactly "pid":12 -- only one whose PID has 12
    # as a numeric prefix, which must NOT match.
    printf '{"pid":123,"sessionId":"wrong-session-should-not-match"}\n' \
      > "$sessions/other.json"
    MATCH=$(grep -rl "\"pid\":12" "$sessions/" 2>/dev/null | head -1)
    OUTPUT="MATCH=$MATCH"
    if [ -z "$MATCH" ]; then STATUS=0; else STATUS=1; fi
    expect_exit 0
  fi

t "BUG-39 control: an exact 'pid' match still finds the right session file"
  sessions=$(mktemp -d "$TEST_TMP/sessions2.XXXXXX")
  printf '{"pid":12,"sessionId":"right-session"}\n' > "$sessions/mine.json"
  # 999, not 123: a PID that does NOT carry "12" as a numeric prefix, so this
  # fixture has exactly one substring match. 123 used to sit here, which
  # itself matches "pid":12 as a substring (the same defect this file exists
  # to pin) -- `grep -rl | head -1` then picked WHICHEVER of the two matching
  # files the filesystem happened to list first, which is directory-order
  # dependent and differed between a local run and GitHub's runner (this
  # control failed in CI while passing locally, from the exact same fixture).
  printf '{"pid":999,"sessionId":"other-session"}\n' > "$sessions/other.json"
  MATCH=$(grep -rl "\"pid\":12" "$sessions/" 2>/dev/null | head -1)
  SESSION_ID=$(jq -r '.sessionId' "$MATCH" 2>/dev/null)
  OUTPUT="SESSION_ID=$SESSION_ID"
  STATUS=0
  expect_out "right-session"
