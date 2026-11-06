#!/usr/bin/env bash
# Smoke tests for tools/context-status-line/context-poller.sh (ROADMAP.md Phase 13).
#
# The one script in this tool that would otherwise need a live Claude Code
# session: it shells out to `claude --resume <id> --fork-session --print`.
# Fixtured here with a stub `claude` on PATH instead — a synthetic session
# reading, not a real one, matching the fixture design this phase item asked
# for. PATH is pinned to a minimal set (stub bin + /usr/bin + /bin) so the
# real `claude` CLI, if present on the host, is never reachable from these
# cases; every case besides the stub ones needs no `claude` at all — the
# bail/cache/lock branches are deterministic and return before ever shelling out.
#
# `jq` is appended to that pin rather than assumed to be in /usr/bin — the
# poller writes its cache with `jq -n`, and on a Git Bash layout jq is not on
# the pinned path. See bin_dir_of() in tests/lib/assert.sh.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

JQ_DIR=$(bin_dir_of jq)

mk_cache_dir() { mktemp -d "$TEST_TMP/tmp.XXXXXX"; }

# A stub `claude` standing in for a live session. STUB_MODE picks its script:
#   session  - always returns a parseable Tokens/Model block (both --resume and plain)
#   fallback - --resume returns nothing (dead session); the plain call succeeds
#   empty    - never returns anything (both calls fail)
#   garbage  - returns text with no parseable "Tokens:" line
#   marker   - records every invocation to $STUB_LOG and returns nothing
# Prints the bin dir; callers put it first on PATH.
mk_claude_stub() {
  local bin
  bin=$(mktemp -d "$TEST_TMP/bin.XXXXXX")
  cat > "$bin/claude" <<'EOF'
#!/usr/bin/env bash
[ -n "${STUB_LOG:-}" ] && printf '%s\n' "$*" >> "$STUB_LOG"
case "${STUB_MODE:-empty}" in
  session)
    printf '**Model:** claude-sonnet-4-6\n\nTokens: 35.5k/200k (18%%)\n'
    ;;
  fallback)
    case "$*" in
      *--resume*) : ;;
      *) printf '**Model:** claude-sonnet-4-6\n\nTokens: 12k/200k (6%%)\n' ;;
    esac
    ;;
  garbage)
    printf 'no usable data here\n'
    ;;
  marker|empty) : ;;
esac
exit 0
EOF
  chmod +x "$bin/claude"
  printf '%s' "$bin"
}

run_poller() {
  local tmp="$1" bin="$2"; shift 2
  local out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  TMPDIR="$tmp" PATH="$bin:/usr/bin:/bin${JQ_DIR:+:$JQ_DIR}" bash "$CSL_CONTEXT_POLLER" "$@" > "$out" 2>&1
  STATUS=$?
  OUTPUT=$(cat "$out")
  rm -f "$out"
}

t "no session id argument: exits 1, writes no cache"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=marker run_poller "$tmp" "$bin"
  expect_exit 1

t "session id 'null': exits 1, writes no cache"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=marker run_poller "$tmp" "$bin" "null"
  expect_exit 1

t "fresh cache already present: exits 0 and never shells out to claude"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  sid="sess-fresh"
  jq -n --arg ts "$(date +%s)" '{timestamp: ($ts|tonumber), percent: 5, tokens_used: "1k", tokens_total: "200k", model: "x", source: "session"}' \
    > "$tmp/claude-ctx-${sid}.json"
  log=$(mktemp "$TEST_TMP/log.XXXXXX"); rm -f "$log"
  STUB_MODE=marker STUB_LOG="$log" run_poller "$tmp" "$bin" "$sid"
  expect_exit 0
  if [ -f "$log" ]; then _no "claude stub was invoked despite a fresh cache"; else _ok; fi

t "held lock (<25s old): exits 0 immediately, never shells out to claude"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  touch "$tmp/claude-context-poller.lock"
  log=$(mktemp "$TEST_TMP/log.XXXXXX"); rm -f "$log"
  STUB_MODE=marker STUB_LOG="$log" run_poller "$tmp" "$bin" "sess-locked"
  expect_exit 0
  if [ -f "$log" ]; then _no "claude stub was invoked despite a held lock"; else _ok; fi
  if [ -f "$tmp/claude-ctx-sess-locked.json" ]; then _no "cache was written despite a held lock"; else _ok; fi

t "stale lock (>25s old) is discarded and the poller proceeds"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  touch "$tmp/claude-context-poller.lock"
  touch -d "@$(( $(date +%s) - 60 ))" "$tmp/claude-context-poller.lock"
  STUB_MODE=session run_poller "$tmp" "$bin" "sess-stale-lock"
  expect_exit 0
  if [ -f "$tmp/claude-ctx-sess-stale-lock.json" ]; then _ok; else _no "expected a cache file once the stale lock was cleared"; fi

t "a successful --resume call parses Tokens/Model and writes source=session"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=session run_poller "$tmp" "$bin" "sess-ok"
  expect_exit 0
  cache="$tmp/claude-ctx-sess-ok.json"
  [ -f "$cache" ] || { _no "expected $cache to exist"; }
  [ "$(jq -r '.percent'      "$cache" 2>/dev/null)" = "18"              ] && _ok || _no "percent: got $(jq -r '.percent' "$cache" 2>/dev/null)"
  [ "$(jq -r '.tokens_used'  "$cache" 2>/dev/null)" = "35.5k"           ] && _ok || _no "tokens_used: got $(jq -r '.tokens_used' "$cache" 2>/dev/null)"
  [ "$(jq -r '.tokens_total' "$cache" 2>/dev/null)" = "200k"            ] && _ok || _no "tokens_total: got $(jq -r '.tokens_total' "$cache" 2>/dev/null)"
  [ "$(jq -r '.model'        "$cache" 2>/dev/null)" = "claude-sonnet-4-6" ] && _ok || _no "model: got $(jq -r '.model' "$cache" 2>/dev/null)"
  [ "$(jq -r '.source'       "$cache" 2>/dev/null)" = "session"        ] && _ok || _no "source: got $(jq -r '.source' "$cache" 2>/dev/null)"

t "a dead --resume session falls back to the plain call and writes source=approximate"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=fallback run_poller "$tmp" "$bin" "sess-fallback"
  expect_exit 0
  cache="$tmp/claude-ctx-sess-fallback.json"
  [ "$(jq -r '.source' "$cache" 2>/dev/null)" = "approximate" ] && _ok || _no "source: got $(jq -r '.source' "$cache" 2>/dev/null)"
  [ "$(jq -r '.percent' "$cache" 2>/dev/null)" = "6" ] && _ok || _no "percent: got $(jq -r '.percent' "$cache" 2>/dev/null)"

t "no usable output from claude at all: exits 1, writes no cache"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=empty run_poller "$tmp" "$bin" "sess-empty"
  expect_exit 1
  if [ -f "$tmp/claude-ctx-sess-empty.json" ]; then _no "cache written despite no claude output"; else _ok; fi

t "output with no parseable Tokens line: exits 1, writes no cache"
  tmp=$(mk_cache_dir); bin=$(mk_claude_stub)
  STUB_MODE=garbage run_poller "$tmp" "$bin" "sess-garbage"
  expect_exit 1
  if [ -f "$tmp/claude-ctx-sess-garbage.json" ]; then _no "cache written despite unparseable output"; else _ok; fi

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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

t "BUG-17 control: with a space-free TMPDIR the lock is removed"
  plain=$(mktemp -d "$TEST_TMP/tmpdir.XXXXXX")
  lock="$plain/claude-context-poller.lock"
  rm -f "$lock"
  OUTPUT=$(TMPDIR="$plain" bash "$CSL_CONTEXT_POLLER" 2>&1)
  if [ -f "$lock" ]; then STATUS=1; else STATUS=0; fi
  OUTPUT="lock present after exit: $([ -f "$lock" ] && echo yes || echo no)"
  expect_exit 0

# === Bug-hunt regression cases (bug hunt 2026-11-06, area D) ==============
# Each case asserted the correct behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id and a control.

# ---------------------------------------------------------------------------
# BUG-266  tools/context-status-line/context-poller.sh lines 28-32 delete every
# `claude-session-*` file in $TMPDIR older than 120 minutes. That file is
# status-helper.sh's fallback start time (lines 101-103): written once when the session
# is first seen, never touched again. So two hours into any session whose polls are not
# landing, the poller deletes the live session's start file, the helper writes a new one
# with "now", and the estimate drops back to ~0%. The helper's >60-minute branch
# (`20 + (MINS - 60) / 10`, capped at 85) can never show more than 26%. Correct: the
# estimate keeps counting from the session's real start (do not GC a live session's
# start file, or touch it on each read and GC on a longer horizon).

csl_estimate() {  # prints N from "Context: ~N% | ..." for the given TMPDIR
  local out
  out=$(TMPDIR="$1" HOME="$TEST_TMP/csl-home" bash "$CSL_STATUS_HELPER" 2>/dev/null)
  printf '%s' "$out" | sed -nE 's/.*~([0-9]+)%.*/\1/p'
}

started_ago() {  # <tmpdir> <minutes> -- a fallback start file from <minutes> ago
  mkdir -p "$1" "$TEST_TMP/csl-home"
  printf '%s\n' "$(( $(date +%s) - $2 * 60 ))" > "$1/claude-session-default"
  touch -d "@$(( $(date +%s) - $2 * 60 ))" "$1/claude-session-default"
}

t "BUG-266: three hours in, the fallback estimate does not reset after the poller's GC"
  d="$TEST_TMP/csl-180"
  started_ago "$d" 180
  TMPDIR="$d" HOME="$TEST_TMP/csl-home" bash "$CSL_CONTEXT_POLLER" "" >/dev/null 2>&1
  est=$(csl_estimate "$d")
  STATUS=0 OUTPUT="estimate ~${est}%"
  if [ -n "$est" ] && [ "$est" -ge 20 ]; then _ok; else _no "a 3-hour session reads ~${est:-?}% (the 3-hour value is ~32%)"; fi

t "BUG-266 control: thirty minutes in, the estimate counts from the start file"
  d="$TEST_TMP/csl-30"
  started_ago "$d" 30
  TMPDIR="$d" HOME="$TEST_TMP/csl-home" bash "$CSL_CONTEXT_POLLER" "" >/dev/null 2>&1
  est=$(csl_estimate "$d")
  STATUS=0 OUTPUT="estimate ~${est}%"
  expect_out "estimate ~10%"

t "BUG-266 control: the GC still collects a stale cache, and a session file past a day"
  d="$TEST_TMP/csl-gc"
  mkdir -p "$d"
  : > "$d/claude-ctx-old.json"
  touch -d "@$(( $(date +%s) - 180 * 60 ))" "$d/claude-ctx-old.json"
  started_ago "$d" 1500
  TMPDIR="$d" HOME="$TEST_TMP/csl-home" bash "$CSL_CONTEXT_POLLER" "" >/dev/null 2>&1
  left=$(cd "$d" && ls claude-ctx-old.json claude-session-default 2>/dev/null)
  STATUS=0 OUTPUT="left: ${left:-(none)}"
  expect_out "left: (none)"
