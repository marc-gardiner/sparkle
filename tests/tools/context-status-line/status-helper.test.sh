#!/usr/bin/env bash
# Smoke tests for tools/context-status-line/status-helper.sh (ROADMAP.md Phase 13).
#
# Reads $HOME/.claude/sessions/*.json to find the calling session (by walking
# the process tree) and $TMPDIR/claude-ctx-<id>.json for its cached usage, and
# prints one "Context: ..." line. Never touches a live Claude Code session —
# fixtured entirely under a scratch $HOME/$TMPDIR, per the smoke bar this
# phase set for the rest of the shell surface (runs, exits 0, emits the
# expected shape).

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

# A scratch $HOME with an empty .claude/ tree, and a scratch $TMPDIR sibling
# to it so cache files never leak into the real /tmp. Printed as "home tmp".
mk_home() {
  local h
  h=$(mktemp -d "$TEST_TMP/home.XXXXXX")
  mkdir -p "$h/.claude/sessions"
  mkdir -p "$h/tmp"
  printf '%s %s' "$h" "$h/tmp"
}

# Registers the CALLING TEST FILE's own PID as the session's owning process.
# status-helper.sh walks $PPID looking for a session file matching that PID;
# `bash "$CSL_STATUS_HELPER" > out` (no command substitution) forks status-helper
# directly off this script, so $PPID inside it equals this file's own $$ —
# unlike `$(...)`, which would insert an extra subshell PID in between.
register_session() {
  local home="$1" sid="$2"
  printf '{"pid":%s,"sessionId":"%s"}' "$$" "$sid" > "$home/.claude/sessions/test-session.json"
}

# Runs status-helper.sh with HOME/TMPDIR set, via redirection (not `$(...)`)
# so the PID chain register_session relies on holds. Sets STATUS and OUTPUT.
run_status_helper() {
  local home="$1" tmp="$2"
  local out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  HOME="$home" TMPDIR="$tmp" bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  STATUS=$?
  OUTPUT=$(cat "$out")
  rm -f "$out"
}

t "no matching session and no cache: falls back to the time-based estimate, exits 0"
  read -r home tmp <<< "$(mk_home)"
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: ~"
  expect_out "?/200k"
  expect_out "⏱️"

t "settings.json model is reflected in the display name"
  read -r home tmp <<< "$(mk_home)"
  printf '{"model":"claude-sonnet-4-6"}' > "$home/.claude/settings.json"
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Sonnet 4.6"

t "malformed settings.json does not crash the helper"
  read -r home tmp <<< "$(mk_home)"
  printf 'not json' > "$home/.claude/settings.json"
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: "

t "a matched session with a fresh session-sourced cache shows the real reading and the fresh indicator"
  read -r home tmp <<< "$(mk_home)"
  sid="sess-fresh-abc"
  register_session "$home" "$sid"
  jq -n --arg ts "$(date +%s)" \
    '{timestamp: ($ts|tonumber), percent: 42, tokens_used: "50k", tokens_total: "200k", model: "claude-sonnet-4-6", source: "session"}' \
    > "$tmp/claude-ctx-${sid}.json"
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: 42% | 50k/200k |"
  expect_out "🎯"

t "a matched session with a slightly-stale cache shows the slightly-stale indicator"
  read -r home tmp <<< "$(mk_home)"
  sid="sess-stale-abc"
  register_session "$home" "$sid"
  jq -n --arg ts "$(( $(date +%s) - 60 ))" \
    '{timestamp: ($ts|tonumber), percent: 10, tokens_used: "5k", tokens_total: "200k", model: "claude-sonnet-4-6", source: "session"}' \
    > "$tmp/claude-ctx-${sid}.json"
  touch -d "@$(( $(date +%s) - 60 ))" "$tmp/claude-ctx-${sid}.json" 2>/dev/null \
    || touch -t "$(date -v-60S +%Y%m%d%H%M.%S 2>/dev/null)" "$tmp/claude-ctx-${sid}.json" 2>/dev/null
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: 10% | 5k/200k |"
  expect_out "📍"

t "no sessions directory at all does not crash the helper"
  read -r home tmp <<< "$(mk_home)"
  rm -rf "$home/.claude/sessions"
  run_status_helper "$home" "$tmp"
  expect_exit 0
  expect_out "Context: "

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86): ENH-08, one jq per refresh ----

t "ENH-08: fields read in one jq call keep their order and the fresh indicator"
  read -r home tmp <<< "$(mk_home)"
  sid="sess-enh08"
  register_session "$home" "$sid"
  jq -n --arg ts "$(date +%s)" \
    '{timestamp: ($ts|tonumber), percent: 7, tokens_used: "14.2k", tokens_total: "1000k", model: "m", source: "session"}' \
    > "$tmp/claude-ctx-${sid}.json"
  run_status_helper "$home" "$tmp"
  expect_out "Context: 7% | 14.2k/1000k |"
  expect_out "🎯"

t "ENH-08: a field missing from the cache still prints as 'null', as four separate reads did"
  read -r home tmp <<< "$(mk_home)"
  sid="sess-enh08b"
  register_session "$home" "$sid"
  jq -n --arg ts "$(date +%s)" '{timestamp: ($ts|tonumber), percent: 9, tokens_total: "200k", source: "approximate"}' \
    > "$tmp/claude-ctx-${sid}.json"
  run_status_helper "$home" "$tmp"
  expect_out "Context: 9% | null/200k |"
  expect_no_out "🎯"

# --- Windows jq writes CRLF --------------------------------------------------
# Windows builds of jq end every line with \r\n. The last field `read` took
# from it was "session\r", so a Windows status line never showed 🎯. A wrapper
# that adds the CR makes the case fail on every OS, not only under Git Bash.

crlf_jq_dir() {
  local d
  d=$(mktemp -d "$TEST_TMP/crlfjq.XXXXXX")
  cat > "$d/jq" <<EOF
#!/usr/bin/env bash
"$(command -v jq)" "\$@" | awk '{ printf "%s\r\n", \$0 }'
EOF
  chmod +x "$d/jq"
  printf '%s' "$d"
}

t "CRLF from jq: a fresh session-sourced cache still shows the fresh indicator"
  read -r home tmp <<< "$(mk_home)"
  sid="sess-crlf"
  register_session "$home" "$sid"
  printf '{"model":"claude-sonnet-4-6"}' > "$home/.claude/settings.json"
  jq -n --arg ts "$(date +%s)" \
    '{timestamp: ($ts|tonumber), percent: 42, tokens_used: "50k", tokens_total: "200k", model: "m", source: "session"}' \
    > "$tmp/claude-ctx-${sid}.json"
  PATH="$(crlf_jq_dir):$PATH" run_status_helper "$home" "$tmp"
  expect_out "Context: 42% | 50k/200k | Sonnet 4.6 🎯"

t "CRLF from jq: an unrecognised model name is printed without a carriage return"
  read -r home tmp <<< "$(mk_home)"
  printf '{"model":"custom-model"}' > "$home/.claude/settings.json"
  PATH="$(crlf_jq_dir):$PATH" run_status_helper "$home" "$tmp"
  run_cmd test "$(printf '%s' "$OUTPUT" | tr -d '\n' | tr '\r' '#')" = "$(printf '%s' "$OUTPUT" | tr -d '\n')"
  expect_exit 0

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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
# own $$ — the same PID chain this file's own cases use.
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
