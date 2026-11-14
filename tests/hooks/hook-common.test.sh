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

t "the test-run fields: the event, an error's first line, an interrupt, a background run"
  J='{"hook_event_name":"PostToolUseFailure","tool_name":"Bash","tool_input":{"command":"npm test","run_in_background":true},"error":"Exit code 1\nFAIL x","is_interrupt":true}'
  OUTPUT="$(read_field "$J" HOOK_EVENT)|$(read_field "$J" HOOK_ERROR)|$(read_field "$J" HOOK_INTERRUPT)|$(read_field "$J" HOOK_BACKGROUND)"
  expect_out "PostToolUseFailure|Exit code 1|true|true"
  J='{"hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"npm test"},"tool_response":{"interrupted":false}}'
  OUTPUT="[$(read_field "$J" HOOK_ERROR)][$(read_field "$J" HOOK_INTERRUPT)][$(read_field "$J" HOOK_BACKGROUND)]"
  expect_out "[][][]"
  J='{"hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"npm test"},"tool_response":{"interrupted":true}}'
  OUTPUT=$(read_field "$J" HOOK_INTERRUPT)
  expect_out "true"

# no_jq <json> -- hook_read_input with no jq on PATH (only cat), then "read" when it returned.
NOJQ="$TEST_TMP/nojq-bin"; mkdir -p "$NOJQ"
printf '#!/bin/sh\nexec %s "$@"\n' "$(command -v cat)" > "$NOJQ/cat"; chmod +x "$NOJQ/cat"
no_jq() {
  OUTPUT=$(printf '%s' "$1" | PATH="$NOJQ" "$BASH" -c '. "$1"; hook_read_input; echo read' _ "$LIB" 2>&1)
  STATUS=$?
}

t "without jq: a PreToolUse Bash git commit or push is blocked (exit 2) with the install hint"
  for c in 'git commit -m x' 'git -C /w push -u origin feat/x' 'cd /w && git add -A && git commit -m \"a b\"'; do
    no_jq "{\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$c\"}}"
    expect_exit 2
    expect_out "jq is not installed"
    expect_out "https://jqlang.org/download/"
  done

t "without jq: anything else returns with every field empty -- other Bash commands, other events, other tools"
  for J in '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git status"}}' \
           '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo committed"}}' \
           '{"hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"git commit -m x"}}' \
           '{"hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{"file_path":"/w/git commit"}}'; do
    no_jq "$J"
    expect_exit 0
    expect_out "read"
  done

t "segments: && || ; | and newlines each start a new simple command"
  OUTPUT=$(bash -c '. "$1"; hook_segments "a && b || c; d | e
f"' _ "$LIB")
  expect_out "$(printf 'a \n b \n c\n d \n e\nf')"

t "git verb: the subcommand word, never a verb-shaped -C path"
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

# --- bug hunt 2026-11-06 ------------------------------------------------------------------

t "BUG-100: the subcommand is the first word after git's global options, never a word of the message"
  OUTPUT=$(bash -c '. "$1"; hook_git_verb "git --no-pager -c a=b commit -m \"fix the push step\"" "commit|push"' _ "$LIB")
  expect_out "commit"
  expect_no_out "push"

t "BUG-100 control: a push is still a push"
  OUTPUT=$(bash -c '. "$1"; hook_git_verb "git -C x push origin y" "commit|push"' _ "$LIB")
  expect_out "push"

t "BUG-102: -C after the subcommand is the command's own flag, not a directory"
  OUTPUT="[$(bash -c '. "$1"; hook_dash_c "git commit -C HEAD"' _ "$LIB")]"
  expect_out "[]"

t "BUG-102: successive global -C options join the way git joins them"
  OUTPUT=$(bash -c '. "$1"; hook_dash_c "git -C a -C b commit"; echo; hook_dash_c "git -C a -C /abs commit"' _ "$LIB")
  expect_out "a/b"
  expect_out "/abs"

t "BUG-103: a subshell's parentheses come out as segments of their own"
  OUTPUT=$(bash -c '. "$1"; hook_segments "(cd x && git commit -m y)"' _ "$LIB")
  expect_out "$(printf '(\ncd x \n git commit -m y\n)')"

t "BUG-103: a bash -c script is opened up into its own segments"
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/base; HOOK_COMMAND="bash -c '"'"'cd sub && git commit -m x'"'"'"
    cb() { printf "%s|%s\n" "$1" "$2"; }; hook_each_git_segment commit cb' _ "$LIB")
  expect_out "commit|/base/sub"

t "BUG-101: a checkout earlier in the command names the branch the commit lands on"
  R=$(mk_repo)
  git -C "$R" branch other
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD="$2"; HOOK_COMMAND="git checkout other && git commit -m x"
    cb() { printf "%s|%s\n" "$1" "$HOOK_BRANCH"; }; hook_each_git_segment commit cb' _ "$LIB" "$R")
  expect_out "commit|other"

t "BUG-101 control: with no checkout, the branch is left to HEAD (empty)"
  R=$(mk_repo)
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD="$2"; HOOK_COMMAND="git commit -m x"
    cb() { printf "%s|[%s]\n" "$1" "$HOOK_BRANCH"; }; hook_each_git_segment commit cb' _ "$LIB" "$R")
  expect_out "commit|[]"

# --- bug hunt 2026-11-07 ------------------------------------------------------------------

t "BUG-273: --git-dir and --work-tree are read in both spellings, never taken as the verb"
  OUTPUT=$(bash -c '. "$1"; hook_git_parse "git --git-dir=/r/.git --work-tree /r commit -m x"
    printf "%s|%s|%s" "$HG_VERB" "$HG_GITDIR" "$HG_WORKTREE"' _ "$LIB")
  expect_out "commit|/r/.git|/r"

t "BUG-273: a GIT_DIR / GIT_WORK_TREE prefix is read, also after env; the flag wins over it"
  OUTPUT=$(bash -c '. "$1"; hook_git_parse "env GIT_DIR=/a/.git GIT_WORK_TREE=/a git commit"
    printf "%s|%s|%s\n" "$HG_VERB" "$HG_GITDIR" "$HG_WORKTREE"
    hook_git_parse "GIT_DIR=/a/.git git --git-dir=/b/.git commit"; printf "%s\n" "$HG_GITDIR"' _ "$LIB")
  expect_out "commit|/a/.git|/a"
  expect_out "/b/.git"

t "BUG-273: the callback runs with GIT_DIR and GIT_WORK_TREE set to the repository the segment names"
  R=$(mk_repo)
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/elsewhere; HOOK_COMMAND="git --git-dir=$2/.git --work-tree=$2 commit -m x"
    cb() { printf "%s|%s|%s|%s\n" "$1" "$2" "$GIT_DIR" "$GIT_WORK_TREE"; }; hook_each_git_segment commit cb' _ "$LIB" "$R")
  expect_out "commit|$R|$R/.git|$R"

t "BUG-273 control: with no --git-dir, the callback sees no GIT_DIR"
  R=$(mk_repo)
  OUTPUT=$(bash -c '. "$1"; unset GIT_DIR GIT_WORK_TREE; HOOK_CWD="$2"; HOOK_COMMAND="git commit -m x"
    cb() { printf "%s|[%s]\n" "$1" "${GIT_DIR-}"; }; hook_each_git_segment commit cb' _ "$LIB" "$R")
  expect_out "commit|[]"

# --- bug hunt 2026-11-13 ------------------------------------------------------------------

t "BUG-404: a backslash at the end of a line joins it to the next, LF or CRLF, as bash does"
  J=$(jq -n --arg c "git -C x "$'\\\n'"  commit -m y" '{tool_input:{command:$c}}')
  OUTPUT="[$(read_field "$J" HOOK_COMMAND)]"
  expect_out "[git -C x    commit -m y]"
  J=$(jq -n --arg c "git -C x "$'\\\r\n'"commit" '{tool_input:{command:$c}}')
  OUTPUT="[$(read_field "$J" HOOK_COMMAND)]"
  expect_out "[git -C x  commit]"

t "BUG-404 control: a line break with no backslash still splits the command"
  J=$(jq -n --arg c $'git status\ngit commit -m y' '{tool_input:{command:$c}}')
  OUTPUT="[$(read_field "$J" HOOK_COMMAND)]"
  expect_out "$(printf '[git status\ngit commit -m y]')"

t "BUG-403: an alias is read as its verb, with its own words in front of the command's"
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/base; HOOK_COMMAND="git -c '"'"'alias.ci=commit -v'"'"' ci -m x"
    cb() { printf "%s|%s\n" "$1" "${HG_ARGS[*]}"; }; hook_each_git_segment commit cb' _ "$LIB")
  expect_out "commit|-v -m x"

t "BUG-403: an alias in the repo config is read, and the fast path lets it through to the walk"
  R=$(mk_repo)
  git -C "$R" config alias.co checkout
  git -C "$R" config alias.ci commit
  git -C "$R" branch other
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD="$2"; HOOK_COMMAND="git co other && git ci -m x"
    hook_mentions_git commit && echo fast-yes
    cb() { printf "%s|%s\n" "$1" "$HOOK_BRANCH"; }; hook_each_git_segment commit cb' _ "$LIB" "$R")
  expect_out "fast-yes"
  expect_out "commit|other"

t "BUG-403: a \\git word is git, so its -C is read (every guard's no-git fallback judges the cwd instead)"
  OUTPUT=$(bash -c '. "$1"; hook_git_parse "\\git -C inner commit -m x"; printf "%s|%s" "$HG_VERB" "$HG_DASHC"' _ "$LIB")
  expect_out "commit|inner"

t "BUG-403 control: git's own command is never read as an alias, and a shell alias is left as it is"
  OUTPUT=$(bash -c '. "$1"; HOOK_CWD=/base; HOOK_COMMAND="git -c alias.status=commit status; git -c alias.sh=\"!git commit\" sh"
    cb() { printf "%s\n" "$1"; }; hook_each_git_segment "commit|status|sh" cb' _ "$LIB")
  expect_out "$(printf 'status\nsh')"
  expect_no_out "commit"

t "BUG-403 control: the fast path stays shut for git's own commands and for text that only names git"
  OUTPUT=$(bash -c '. "$1"; for c in "git status" "git log --format=%h" "cat .github/x" "echo git"; do
    HOOK_COMMAND=$c; hook_mentions_git commit && echo "open: $c"; done; echo done' _ "$LIB")
  expect_out "done"
  expect_no_out "open:"

# --- here-documents: the text of a body is not a command (run log items 13 and 41) ---------
#
# segs <command> -- hook_segments over the command, one segment per line, into OUTPUT.
segs() {
  OUTPUT=$(bash -c '. "$1"; hook_segments "$2"' _ "$LIB" "$1")
}

t "heredoc: a quoted-delimiter body is skipped, the command before it and the lines after it are read"
  segs $'git commit -F - <<\'EOF\'\ngit merge feature\nEOF\ngit status'
  expect_out "git commit -F - <<'EOF'"
  expect_out "git status"
  expect_no_out "git merge feature"

t "heredoc: an unquoted-delimiter body with no expansion is skipped too"
  segs $'cat >> note.md <<EOF\nwe ran git merge feature\nEOF\ngit status'
  expect_no_out "git merge feature"
  expect_out "git status"

t "heredoc: <<- strips leading tabs from the closing line, and a CRLF closing line still closes"
  segs $'cat <<-\'EOF\'\n\tgit merge z\n\tEOF\ngit status'
  expect_no_out "git merge z"
  expect_out "git status"
  segs $'cat <<\'EOF\'\r\ngit merge z\r\nEOF\r\ngit status'
  expect_no_out "git merge z"
  expect_out "git status"

t "heredoc: two here-documents on one line each lose their body"
  segs $'cat <<A <<B\nx git merge\nA\ny git push\nB\ngit status'
  expect_no_out "git merge"
  expect_no_out "git push"
  expect_out "git status"

t "heredoc: a commit message in \$(cat <<'EOF') loses its body; the commit is still a segment"
  segs $'git commit -m "$(cat <<\'EOF\'\nfix: git merge words\nEOF\n)"'
  expect_out "git commit -m"
  expect_no_out "git merge words"

# Each case below keeps the body, because it can run (the refused twin of every skip above).
t "heredoc twin: a body fed to a shell is still read (bash <<EOF, cat <<EOF | sh)"
  segs $'bash <<\'EOF\'\ngit merge feature\nEOF'
  expect_out "git merge feature"
  segs $'cat <<\'EOF\' | sh\ngit merge feature\nEOF'
  expect_out "git merge feature"

t "heredoc twin: an unquoted body that expands \$(...) or a backtick is still read"
  segs $'cat <<EOF\n$(git merge feature)\nEOF'
  expect_out "git merge feature"
  segs $'cat <<EOF\n`git merge feature`\nEOF'
  expect_out "git merge feature"

t "heredoc twin: a quoted delimiter is not an expansion, so the same \$(...) body is skipped"
  segs $'cat <<\'EOF\'\n$(git merge feature)\nEOF'
  expect_no_out "git merge feature"

t "heredoc twin: a body with no closing line is read, not skipped"
  segs $'cat <<\'EOF\'\ngit merge feature'
  expect_out "git merge feature"

t "heredoc twin: a << inside quotes, after a #, or in <<< is not a here-document"
  segs $'echo "a <<EOF"\ngit merge feature\nEOF'
  expect_out "git merge feature"
  segs $'# note <<EOF\ngit merge feature\nEOF'
  expect_out "git merge feature"
  segs $'cat <<< foo\ngit merge feature'
  expect_out "git merge feature"

t "heredoc: a command with no << is returned as it was"
  segs $'git status && git log'
  expect_out "$(printf 'git status \n git log')"
