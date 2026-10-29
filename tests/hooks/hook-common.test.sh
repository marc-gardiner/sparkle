#!/usr/bin/env bash
# Tests for hooks/lib/hook-common.sh — the payload reader and git-segment walker
# the three PreToolUse hooks share (ROADMAP.md Phase 86, ENH-02).
#
# hook_read_input assigns the payload's fields with `eval` over jq's @sh output.
# That is only safe if @sh quoting holds for every byte a command can carry, so
# the first half of this file feeds it hostile strings and asserts they arrive
# verbatim and nothing runs.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

LIB="$(cd "$(dirname "$ASSERT")/../.." && pwd)/hooks/lib/hook-common.sh"

# read_field <json> <var> — runs hook_read_input in a clean subshell, prints <var>.
read_field() {
  printf '%s' "$1" | bash -c '. "$1"; hook_read_input; printf "%s" "${!2}"' _ "$LIB" "$2"
}

t "ENH-02: quotes, \$(...), backticks and newlines arrive verbatim — and nothing executes"
  MARK="$TEST_TMP/pwned"
  CMD=$(printf 'git commit -m "a'"'"'b" $(touch %s) `touch %s` \\n\nx;y' "$MARK" "$MARK")
  J=$(jq -n --arg c "$CMD" '{tool_name:"Bash",tool_input:{command:$c},cwd:"/tmp"}')
  OUTPUT=$(read_field "$J" HOOK_COMMAND)
  STATUS=0
  [ "$OUTPUT" = "$CMD" ] && _ok || _no "command was altered: $(printf '%q' "$OUTPUT")"
  [ ! -e "$MARK" ] && _ok || _no "a substitution in the payload EXECUTED"

t "ENH-02: every field is read from one payload"
  J=$(jq -n '{tool_name:"Agent",tool_input:{subagent_type:"sparkle:x",file_path:"/a b/c"},cwd:"/w d"}')
  OUTPUT="$(read_field "$J" HOOK_TOOL)|$(read_field "$J" HOOK_SUBAGENT)|$(read_field "$J" HOOK_FILE_PATH)|$(read_field "$J" HOOK_CWD)"
  expect_out "Agent|sparkle:x|/a b/c|/w d"

t "the payload's session_id is read into HOOK_SESSION"
  OUTPUT=$(read_field '{"tool_name":"Agent","session_id":"abc-123"}' HOOK_SESSION)
  expect_out "abc-123"

t "ENH-02: a payload jq cannot parse leaves every field empty (the hooks then allow)"
  OUTPUT="[$(read_field 'not json' HOOK_TOOL)][$(read_field 'not json' HOOK_COMMAND)]"
  expect_out "[][]"

t "segments: && || ; | and newlines each start a new simple command"
  OUTPUT=$(bash -c '. "$1"; hook_segments "a && b || c; d | e
f"' _ "$LIB")
  expect_out "$(printf 'a \n b \n c\n d \n e\nf')"

t "git verb: the LAST word of the match, never a verb-shaped -C path"
  OUTPUT=$(bash -c '. "$1"; hook_git_verb "git -C .sparkle/worktrees/task-add-push-x commit -m y" "commit|push"' _ "$LIB")
  expect_out "commit"
  expect_no_out "push"

t "cd tracking: -C resolves against the directory the preceding cd moved to"
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/base; HOOK_COMMAND="cd sub && git -C inner commit -m x"
    cb() { printf "%s|%s\n" "$1" "$2"; }; hook_each_git_segment commit cb' _ "$LIB")
  expect_out "commit|/base/sub/inner"

t "cd tracking: an absolute cd replaces the base"
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/base; HOOK_COMMAND="cd \"/abs dir\"; git commit"
    cb() { printf "%s|%s\n" "$1" "$2"; }; hook_each_git_segment commit cb' _ "$LIB")
  expect_out "commit|/abs dir"
