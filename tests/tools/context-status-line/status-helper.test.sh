#!/usr/bin/env bash
# Tests for tools/context-status-line/status-helper.sh.
#
# Claude Code passes the session's data to a status line command as JSON on stdin
# (https://code.claude.com/docs/en/statusline), so the helper prints from stdin (and the
# folder's git branch) and touches nothing else: no session files, no cache, no `claude` call.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

# run_helper <json> -- feeds <json> to the helper on stdin, in UTC. Sets STATUS, RAW (with the
# color codes) and OUTPUT (without them).
run_helper() {
  local json="$1" out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  printf '%s' "$json" | TZ=UTC bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  STATUS=$?
  RAW=$(cat "$out")
  OUTPUT=$(printf '%s' "$RAW" | sed 's/\x1b\[[0-9;]*m//g')
  rm -f "$out"
}

# raw_has <text> -- the output with its color codes, ESC written as "ESC", contains <text>.
raw_has() {
  case "$(printf '%s' "$RAW" | sed 's/\x1b/ESC/g')" in
    *"$1"*) _ok ;;
    *) _no "expected the raw output to contain '$1'" ;;
  esac
}

# Each clock case reads the time just before it runs (NOW=$(date +%s) under its t line): read
# once at the top, a case run late on a busy machine (the Windows half runs files side by side)
# was off by a minute.
NOW=$(date +%s)

t "prints the folder, model and effort, and context used"
  run_helper '{"workspace":{"current_dir":"/nowhere/myproj"},"model":{"display_name":"Opus"},"effort":{"level":"high"},"context_window":{"used_percentage":42.4}}'
  expect_exit 0
  expect_out "myproj | Opus (high) | 42% ctx"

t "a missing field leaves its segment out"
  run_helper '{"workspace":{"current_dir":"/nowhere/myproj"},"model":{"display_name":"Sonnet"}}'
  expect_exit 0
  expect_out "myproj | Sonnet"
  expect_no_out "ctx"
  expect_no_out "session:"
  expect_no_out "("

t "a Windows path gives its last folder"
  run_helper '{"workspace":{"current_dir":"D:\\work\\myproj"},"model":{"display_name":"Opus"}}'
  run_cmd test "$OUTPUT" = "myproj | Opus"
  expect_exit 0

t "the folder's git branch shows after its name"
  repo=$(mktemp -d "$TEST_TMP/repo.XXXXXX")
  git -C "$repo" init -q -b trunk
  run_helper "{\"workspace\":{\"current_dir\":\"$repo\"},\"model\":{\"display_name\":\"Opus\"}}"
  expect_out "$(basename "$repo") (trunk) | Opus"

t "context is green below 70%, amber from 70%, red from 90%"
  run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":69}}'
  raw_has "ESC[38;5;114m69% ctx"
  run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":70}}'
  raw_has "ESC[38;5;215m70% ctx"
  run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":90}}'
  raw_has "ESC[38;5;203m90% ctx"

t "session use shows the reset's clock time when it is under 5 hours away"
  NOW=$(date +%s)
  reset=$((NOW + 3600))
  want=$(TZ=UTC date -d "@$reset" +"%l:%M %p" 2>/dev/null | sed 's/^ *//')
  run_helper "{\"rate_limits\":{\"five_hour\":{\"used_percentage\":31,\"resets_at\":$reset}}}"
  expect_out "session: 31% (at $want)"

t "a reset 5 hours or more away shows as a duration"
  NOW=$(date +%s)
  run_helper "{\"rate_limits\":{\"five_hour\":{\"used_percentage\":5,\"resets_at\":$((NOW + 2*86400 + 1800 + 30))}}}"
  expect_out "session: 5% (2d 0h 30m)"

t "a reset already past shows as now"
  NOW=$(date +%s)
  run_helper "{\"rate_limits\":{\"five_hour\":{\"used_percentage\":99,\"resets_at\":$((NOW - 10))}}}"
  expect_out "session: 99% (now)"

t "weekly pace: right after a reset, any use is over budget (red, minus)"
  NOW=$(date +%s)
  run_helper "{\"rate_limits\":{\"seven_day\":{\"used_percentage\":20,\"resets_at\":$((NOW + 604800))}}}"
  expect_out "weekly: 20% (-20%)"
  raw_has "ESC[38;5;203m(-20%)"

t "weekly pace: a full week elapsed, use under 100% is under budget (green, plus)"
  NOW=$(date +%s)
  run_helper "{\"rate_limits\":{\"seven_day\":{\"used_percentage\":30,\"resets_at\":$NOW}}}"
  expect_out "weekly: 30% (+70%)"
  raw_has "ESC[38;5;114m(+70%)"

t "weekly pace: exactly on budget has no sign and shows blue"
  NOW=$(date +%s)
  run_helper "{\"rate_limits\":{\"seven_day\":{\"used_percentage\":0,\"resets_at\":$((NOW + 604800))}}}"
  expect_out "weekly: 0% (0%)"
  raw_has "ESC[38;5;75m(0%)"

t "empty or malformed stdin still exits 0"
  run_helper ''
  expect_exit 0
  run_helper 'not json'
  expect_exit 0
  expect_no_out "ctx"

t "it reads nothing but stdin: no session files, no cache, no claude call"
  home=$(mktemp -d "$TEST_TMP/home.XXXXXX")
  mkdir -p "$home/.claude/sessions" "$home/bin"
  printf '{"pid":%s,"sessionId":"other"}' "$$" > "$home/.claude/sessions/s.json"
  printf '#!/bin/sh\ntouch "%s/claude-was-called"\n' "$home" > "$home/bin/claude"
  chmod +x "$home/bin/claude"
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  printf '%s' '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":5}}' \
    | HOME="$home" TMPDIR="$home" PATH="$home/bin:$PATH" bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  OUTPUT=$(sed 's/\x1b\[[0-9;]*m//g' "$out")
  expect_out "Opus | 5% ctx"
  [ -f "$home/claude-was-called" ] && _no "the helper called claude" || _ok

# --- Windows jq writes CRLF --------------------------------------------------
# Windows builds of jq end every line with \r\n. A wrapper that adds the CR makes the case
# fail on every OS, not only under Git Bash.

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

t "CRLF from jq: no field carries a carriage return"
  PATH="$(crlf_jq_dir):$PATH" run_helper '{"workspace":{"current_dir":"/nowhere/myproj"},"model":{"display_name":"Opus"},"effort":{"level":"high"},"context_window":{"used_percentage":42}}'
  expect_out "myproj | Opus (high) | 42% ctx"
  run_cmd test "$(printf '%s' "$OUTPUT" | tr -d '\n' | tr '\r' '#')" = "$(printf '%s' "$OUTPUT" | tr -d '\n')"
  expect_exit 0
