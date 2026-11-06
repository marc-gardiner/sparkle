# shellcheck shell=bash
# Shared input handling for the tool hooks in hooks/.
#
# Sourced by protected-branch-guard.sh, secrets-scan-guard.sh and
# dispatch-record.sh (which uses only the payload read). The two guards, and
# workflow-transition-guard.sh until ROADMAP.md Phase 97 removed it, used to carry
# their own copy of two pieces of logic, and the copies were wrong in the same ways:
#
#   1. READING THE PAYLOAD. Two to five separate `jq` processes per hook call,
#      on the hottest path Claude Code has (every Bash call runs the guards).
#      hook_read_input parses it once.
#
#   2. FINDING THE GIT INVOCATION. Each hook matched its verb against the WHOLE
#      command string and resolved the repo from the first `-C` anywhere in it,
#      falling back to the payload's cwd. A compound command is the normal
#      shape of agent-written shell, and it broke all three:
#        * `git commit -m x && git push` was typed as a PUSH (verb precedence),
#          so the protected-branch check and the staged-content secret scan
#          never ran for the commit it carries.
#        * `cd <worktree> && git commit` was judged against the directory the
#          hook runs in, not the one the commit lands in.
#      hook_segments splits the command into its simple commands, and
#      hook_git_verb / hook_target_dir judge each one on its own, with `cd`
#      tracked from segment to segment the way the shell itself would.
#
# Splitting is a lexical approximation, not a shell parser: a `;` or `&&` inside
# a quoted commit message yields an extra segment. That only ever produces MORE
# segments to inspect, never fewer, and a fragment of a message does not start
# with `git`, so it is inspected and ignored.

# hook_read_input — reads a PreToolUse or PostToolUse payload from stdin, once, and sets
# HOOK_INPUT, HOOK_TOOL, HOOK_COMMAND, HOOK_FILE_PATH, HOOK_SUBAGENT, HOOK_PROMPT, HOOK_CWD,
# HOOK_SESSION, and for dispatch-record.sh's standards report (docs/quality-programme-design.md
# § 28): HOOK_MESSAGE (a SubagentHandback call's tool_input.message), HOOK_AGENT_ID and
# HOOK_AGENT_TYPE (the subagent a hook fired inside), HOOK_RESP_AGENT_ID and HOOK_RESP_TEXT (an
# Agent call's tool_response.agentId, and its content's text blocks joined by newlines). A
# tool_response that is not an object gives both of those empty, never a jq error: an error
# here would empty every field, and the guards would allow on a payload they could have read.
# One jq process for all of them: @sh emits each value as a single-quoted shell
# word, so eval assigns it verbatim whatever it contains. Without jq, or on a
# payload jq cannot parse, every field is empty — the hooks then allow, as they
# always have: a hook that cannot read its input must not block on a guess.
# shellcheck disable=SC2034  # the HOOK_* fields it sets are read by the hooks that source this file
hook_read_input() {
  HOOK_INPUT=$(cat)
  HOOK_TOOL=""; HOOK_COMMAND=""; HOOK_FILE_PATH=""; HOOK_SUBAGENT=""; HOOK_PROMPT=""; HOOK_CWD=""; HOOK_SESSION=""
  HOOK_MESSAGE=""; HOOK_AGENT_ID=""; HOOK_AGENT_TYPE=""; HOOK_RESP_AGENT_ID=""; HOOK_RESP_TEXT=""
  local assign
  assign=$(printf '%s' "$HOOK_INPUT" | jq -r '
    @sh "HOOK_TOOL=\(.tool_name // "" | tostring)",
    @sh "HOOK_COMMAND=\(.tool_input.command // "" | tostring)",
    @sh "HOOK_FILE_PATH=\(.tool_input.file_path // "" | tostring)",
    @sh "HOOK_SUBAGENT=\(.tool_input.subagent_type // "" | tostring)",
    @sh "HOOK_PROMPT=\(.tool_input.prompt // "" | tostring)",
    @sh "HOOK_CWD=\(.cwd // "" | tostring)",
    @sh "HOOK_SESSION=\(.session_id // "" | tostring)",
    @sh "HOOK_MESSAGE=\(.tool_input.message // "" | tostring)",
    @sh "HOOK_AGENT_ID=\(.agent_id // "" | tostring)",
    @sh "HOOK_AGENT_TYPE=\(.agent_type // "" | tostring)",
    @sh "HOOK_RESP_AGENT_ID=\(.tool_response | if type == "object" then (.agentId // "" | tostring) else "" end)",
    @sh "HOOK_RESP_TEXT=\(.tool_response | if type == "object" and (.content | type) == "array"
      then [.content[] | select(type == "object" and .type == "text") | .text | tostring] | join("\n")
      else "" end)"' 2>/dev/null) || assign=""
  [ -n "$assign" ] && eval "$assign"
  # Claude Code on Windows reports a file path with backslashes
  # (C:\Users\x\.sparkle\tasks\y.md). Every path match in the hooks is written
  # with forward slashes, so a backslash path never matched `*/.sparkle/*` and the
  # workflow guard waved the write through. Git Bash reads either spelling.
  HOOK_FILE_PATH=${HOOK_FILE_PATH//'\'//}
  return 0
}

# hook_segments <command> — the command's simple commands, one per line: split
# on `&&`, `||`, `;`, `|` and newlines. Empty segments are dropped.
hook_segments() {
  printf '%s\n' "$1" | sed -E 's/(&&|\|\||;|\|)/\
/g' | grep -v '^[[:space:]]*$'
}

# The token group tolerates ANY global git flag between `git` and the
# subcommand — `-C <path>` (quoted or not), `-c key=val`, `--git-dir=`,
# `--no-pager` (bug hunt 2026-09-26, BUG-31).
HOOK_GIT_TOKENS='git([[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]]+))*[[:space:]]+'

# hook_git_verb <segment> <verb-alternation> — the git subcommand this segment
# runs, if it is one of the given verbs (e.g. "commit|push"); empty otherwise.
# The verb is the LAST word of the match, never any verb-shaped word elsewhere
# in it: a `-C` path such as .sparkle/worktrees/task-add-push-notifications must
# not type a commit as a push (bug hunt 2026-08-28, BUG-01/BUG-02).
hook_git_verb() {
  local m
  m=$(printf '%s' "$1" | grep -oE "(^|[[:space:]])${HOOK_GIT_TOKENS}($2)([[:space:]]|\$)" | head -1)
  [ -n "$m" ] || return 0
  printf '%s' "$m" | grep -oE "($2)[[:space:]]?\$" | tr -d '[:space:]'
}

# _hook_unquote <word> — strips one layer of matching quotes and expands a
# leading `~`.
_hook_unquote() {
  local w="$1"
  case "$w" in
    \"*\") w=${w#\"}; w=${w%\"} ;;
    \'*\') w=${w#\'}; w=${w%\'} ;;
  esac
  # shellcheck disable=SC2088  # matching a literal "~" token, to expand it
  case "$w" in
    "~") w="$HOME" ;;
    "~/"*) w="$HOME/${w#\~/}" ;;
  esac
  printf '%s' "$w"
}

# _hook_join <base> <path> — <path> resolved against <base>.
_hook_join() {
  case "$2" in
    /*|[A-Za-z]:[\\/]*) printf '%s' "$2" ;;
    *) printf '%s/%s' "${1%/}" "$2" ;;
  esac
}

# hook_cd_target <segment> — the directory a bare `cd <dir>` segment moves to,
# or nothing when the segment is not a cd.
hook_cd_target() {
  local w
  w=$(printf '%s' "$1" | sed -nE 's/^[[:space:]]*(builtin[[:space:]]+)?(cd|pushd)[[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]]+)[[:space:]]*$/\3/p')
  [ -n "$w" ] && _hook_unquote "$w"
}

# hook_dash_c <segment> — the path of the segment's `git -C <path>`, if any.
hook_dash_c() {
  local w
  w=$(printf '%s' "$1" | grep -oE -- '(^|[[:space:]])-C[[:space:]]+("[^"]+"|'"'"'[^'"'"']+'"'"'|[^[:space:]]+)' | head -1 \
      | sed -E 's/^[[:space:]]*-C[[:space:]]+//')
  [ -n "$w" ] && _hook_unquote "$w"
}

# hook_unquoted <segment> — the segment with every quoted span removed, so a
# flag test reads the command's own flags and never the text of a message
# (`git merge -m 'no --abort needed' x` is a merge, not an abort).
hook_unquoted() {
  printf '%s' "$1" | sed -E 's/"[^"]*"//g; s/'"'"'[^'"'"']*'"'"'//g'
}

# hook_each_git_segment <verb-alternation> <callback> — calls
# `<callback> <verb> <dir> <segment>` for every segment of HOOK_COMMAND that runs
# one of the given git verbs, where <dir> is the repository it acts on: its own
# `-C`, resolved against whatever directory the preceding `cd` segments moved
# to, starting from the payload's cwd (else the hook's own). Stops early, with
# the callback's status, if a callback returns non-zero.
hook_each_git_segment() {
  local verbs="$1" cb="$2" base seg verb dir c rc
  base="${HOOK_CWD:-.}"
  while IFS= read -r seg; do
    c=$(hook_cd_target "$seg")
    if [ -n "$c" ]; then base=$(_hook_join "$base" "$c"); continue; fi
    verb=$(hook_git_verb "$seg" "$verbs")
    [ -n "$verb" ] || continue
    dir="$base"
    c=$(hook_dash_c "$seg")
    [ -n "$c" ] && dir=$(_hook_join "$base" "$c")
    "$cb" "$verb" "$dir" "$seg"; rc=$?
    [ "$rc" -eq 0 ] || return "$rc"
  done < <(hook_segments "$HOOK_COMMAND")
  return 0
}
