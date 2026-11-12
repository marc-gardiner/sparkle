#!/usr/bin/env bash
# Tests for tools/context-status-line/status-helper.sh.
#
# Claude Code passes the session's data to a status line command as JSON on stdin
# (https://code.claude.com/docs/en/statusline), so the helper prints from stdin and
# touches nothing else: no session files, no cache, no `claude` call.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

# run_helper <json> [PATH-prefix] -- feeds <json> to the helper on stdin. Sets STATUS and OUTPUT.
run_helper() {
  local json="$1" out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  printf '%s' "$json" | bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  STATUS=$?
  OUTPUT=$(cat "$out")
  rm -f "$out"
}

t "prints percent, tokens used, window size and model from stdin"
  run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":42.7,"total_input_tokens":50000,"context_window_size":200000}}'
  expect_exit 0
  expect_out "Context: 42% | 50k/200k | Opus"

t "token counts print to one decimal in thousands"
  run_helper '{"model":{"display_name":"Sonnet"},"context_window":{"used_percentage":18,"total_input_tokens":35500,"context_window_size":1000000}}'
  expect_out "Context: 18% | 35.5k/1000k | Sonnet"

t "a null percentage early in a session prints as ?"
  run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":null,"total_input_tokens":null,"context_window_size":200000}}'
  expect_exit 0
  expect_out "Context: ?% | ?/200k | Opus"

t "empty or malformed stdin still prints a line and exits 0"
  run_helper ''
  expect_exit 0
  expect_out "Context: ?%"
  run_helper 'not json'
  expect_exit 0
  expect_out "Context: ?%"

t "it reads nothing but stdin: no session files, no cache, no claude call"
  home=$(mktemp -d "$TEST_TMP/home.XXXXXX")
  mkdir -p "$home/.claude/sessions" "$home/bin"
  printf '{"pid":%s,"sessionId":"other"}' "$$" > "$home/.claude/sessions/s.json"
  printf '{"percent":99,"tokens_used":"1k","tokens_total":"2k","source":"session"}' > "$home/claude-ctx-other.json"
  printf '#!/bin/sh\ntouch "%s/claude-was-called"\n' "$home" > "$home/bin/claude"
  chmod +x "$home/bin/claude"
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  printf '%s' '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":5,"total_input_tokens":10000,"context_window_size":200000}}' \
    | HOME="$home" TMPDIR="$home" PATH="$home/bin:$PATH" bash "$CSL_STATUS_HELPER" > "$out" 2>&1
  OUTPUT=$(cat "$out")
  expect_out "Context: 5% | 10k/200k | Opus"
  [ -f "$home/claude-was-called" ] && _no "the helper called claude" || _ok

# --- Windows jq writes CRLF --------------------------------------------------
# Windows builds of jq end every line with \r\n; the model name is the last field, so
# without the trim it printed with a carriage return. A wrapper that adds the CR makes
# the case fail on every OS, not only under Git Bash.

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

t "CRLF from jq: the model name is printed without a carriage return"
  PATH="$(crlf_jq_dir):$PATH" run_helper '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":42,"total_input_tokens":50000,"context_window_size":200000}}'
  expect_out "Context: 42% | 50k/200k | Opus"
  run_cmd test "$(printf '%s' "$OUTPUT" | tr -d '\n' | tr '\r' '#')" = "$(printf '%s' "$OUTPUT" | tr -d '\n')"
  expect_exit 0
