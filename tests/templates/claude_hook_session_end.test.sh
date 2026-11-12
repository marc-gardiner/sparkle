#!/usr/bin/env bash
# Smoke tests for templates/claude_hook_session_end.sh (ROADMAP.md Phase 13).
#
# The SessionEnd wrapper: reads hook JSON once from stdin, feeds a copy to
# both Python consumers (claude_transcript_to_md.py, claude_telemetry.py),
# and must never exit non-zero — a failure in either consumer must not break
# the hook chain.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

t "runs to completion and always exits 0, even with a nonsense transcript_path"
  repo=$(mk_repo)
  OUTPUT=$(cd "$repo" && printf '%s' '{"session_id":"s1","transcript_path":"/does/not/exist.jsonl"}' | bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0

t "with a real minimal transcript, generates a Markdown log under .untracked/"
  repo=$(mk_repo)
  transcript="$repo/fake-transcript.jsonl"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  OUTPUT=$(cd "$repo" && printf '%s' "{\"session_id\":\"s2\",\"transcript_path\":\"$transcript\"}" | SPARKLE_SESSION_LOGS=1 bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s2*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "expected a generated .md log under .untracked/agent-logs/claude/"; fi

t "missing transcript_path in hook JSON still exits 0 (never breaks the hook chain)"
  repo=$(mk_repo)
  OUTPUT=$(cd "$repo" && printf '%s' '{"session_id":"s3"}' | bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0

t "malformed hook JSON still exits 0"
  repo=$(mk_repo)
  OUTPUT=$(cd "$repo" && printf '%s' 'not json' | bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0

t "without SPARKLE_SESSION_LOGS=1, writes nothing and exits 0"
  repo=$(mk_repo)
  transcript="$repo/fake-transcript.jsonl"
  printf '%s
' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  OUTPUT=$(cd "$repo" && printf '%s' "{\"session_id\":\"s5\",\"transcript_path\":\"$transcript\"}" | env -u SPARKLE_SESSION_LOGS bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  if [ -d "$repo/.untracked/agent-logs" ]; then _no "expected no .untracked/agent-logs when opt-in flag is unset"; else _ok; fi

t "without SPARKLE_SESSION_LOGS=1 it exits at once, without waiting for stdin to close"
  # Claude Code's SessionEnd hooks share a 1.5 second budget and are cancelled at its end
  # (https://code.claude.com/docs/en/hooks#sessionend). Here the writer holds the pipe open for 4
  # seconds; a hook that reads stdin before checking the opt-in flag waits all of them.
  repo=$(mk_repo)
  start=$SECONDS
  OUTPUT=$(cd "$repo" && env -u SPARKLE_SESSION_LOGS bash "$SESSION_END_HOOK" < <(sleep 4 2>/dev/null) 2>&1)
  STATUS=$?
  elapsed=$((SECONDS - start))
  expect_exit 0
  if [ "$elapsed" -lt 3 ]; then _ok; else _no "the opted-out hook waited ${elapsed}s for stdin"; fi

# === Bug-hunt regression cases (bug hunt 2026-11-06, area D) ==============
# Each case asserted the correct behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id and a control.

# ---------------------------------------------------------------------------
# BUG-256  templates/claude_hook_session_end.sh lines 24-31 pick `python3` whenever
# `command -v python3` finds one; only the `python` branch checks the interpreter is
# Python 3. On Windows `python3` is often the Microsoft Store alias (tests/README.md,
# "Platforms"): with no Store Python it prints "Python was not found" and exits 9009.
# Both consumers then fail behind `|| true`, so with SPARKLE_SESSION_LOGS=1 no session
# log and no telemetry is ever written, silently, although a working `python` is on
# PATH. The same mechanism as area C's BUG-204 (scripts/closeout-usage.sh). Correct:
# choose the first of python3/python that actually runs as Python 3.

# real_python -- the path of an interpreter that runs as Python 3, before any stub.
real_python() {
  local c
  for c in python3 python; do
    if "$c" -c 'import sys; assert sys.version_info[0] == 3' >/dev/null 2>&1; then
      command -v "$c"; return 0
    fi
  done
  return 1
}

# stub_bin <dir> <name> <body> -- an executable shell script <dir>/<name>.
stub_bin() {
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

run_session_end() {  # <repo> <session-id> [PATH prefix]
  local transcript="$1/fake-transcript.jsonl"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  OUTPUT=$(cd "$1" && printf '%s' "{\"session_id\":\"$2\",\"transcript_path\":\"$transcript\"}" \
    | PATH="${3:+$3:}$PATH" SPARKLE_SESSION_LOGS=1 bash "$SESSION_END_HOOK" 2>&1)
  STATUS=$?
}

t "BUG-256: a python3 that is the Store alias still writes the session log"
  repo=$(mk_repo)
  real=$(real_python)
  sb="$TEST_TMP/storealias-d"
  stub_bin "$sb" python3 'echo "Python was not found; run without arguments to install from the Microsoft Store" >&2; exit 9009'
  stub_bin "$sb" python "exec \"$real\" \"\$@\""
  run_session_end "$repo" s256 "$sb"
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s256*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "no session log: the hook ran the Store-alias python3 and gave up ($OUTPUT)"; fi

t "BUG-256 control: with a working interpreter the session log is written"
  repo=$(mk_repo)
  run_session_end "$repo" s256c
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s256c*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "expected a session log ($OUTPUT)"; fi
