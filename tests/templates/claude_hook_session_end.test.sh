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
  cd "$repo" && OUTPUT=$(printf '%s' '{"session_id":"s1","transcript_path":"/does/not/exist.jsonl"}' | bash "$SESSION_END_HOOK" 2>&1); cd - >/dev/null
  STATUS=$?
  expect_exit 0

t "with a real minimal transcript, generates a Markdown log under .untracked/"
  repo=$(mk_repo)
  transcript="$repo/fake-transcript.jsonl"
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  cd "$repo" && OUTPUT=$(printf '%s' "{\"session_id\":\"s2\",\"transcript_path\":\"$transcript\"}" | SPARKLE_SESSION_LOGS=1 bash "$SESSION_END_HOOK" 2>&1); cd - >/dev/null
  STATUS=$?
  expect_exit 0
  found=$(find "$repo/.untracked/agent-logs/claude" -name '*s2*.md' 2>/dev/null | head -1)
  if [ -n "$found" ]; then _ok; else _no "expected a generated .md log under .untracked/agent-logs/claude/"; fi

t "missing transcript_path in hook JSON still exits 0 (never breaks the hook chain)"
  repo=$(mk_repo)
  cd "$repo" && OUTPUT=$(printf '%s' '{"session_id":"s3"}' | bash "$SESSION_END_HOOK" 2>&1); cd - >/dev/null
  STATUS=$?
  expect_exit 0

t "malformed hook JSON still exits 0"
  repo=$(mk_repo)
  cd "$repo" && OUTPUT=$(printf '%s' 'not json' | bash "$SESSION_END_HOOK" 2>&1); cd - >/dev/null
  STATUS=$?
  expect_exit 0

t "without SPARKLE_SESSION_LOGS=1, writes nothing and exits 0"
  repo=$(mk_repo)
  transcript="$repo/fake-transcript.jsonl"
  printf '%s
' '{"type":"user","message":{"role":"user","content":"hello"}}' > "$transcript"
  cd "$repo" && OUTPUT=$(printf '%s' "{\"session_id\":\"s5\",\"transcript_path\":\"$transcript\"}" | env -u SPARKLE_SESSION_LOGS bash "$SESSION_END_HOOK" 2>&1); cd - >/dev/null
  STATUS=$?
  expect_exit 0
  if [ -d "$repo/.untracked/agent-logs" ]; then _no "expected no .untracked/agent-logs when opt-in flag is unset"; else _ok; fi
