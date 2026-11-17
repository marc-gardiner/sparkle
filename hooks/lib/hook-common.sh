# shellcheck shell=bash
# Shared input handling for the tool hooks in hooks/.
#
# Sourced by protected-branch-guard.sh, secrets-scan-guard.sh, learned-rules-guard.sh and
# task-commit-guard.sh, and by dispatch-record.sh and test-run-record.sh (which use only the
# payload read). The two guards, and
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
# § The standards report is kept): HOOK_MESSAGE (a SubagentHandback call's tool_input.message), HOOK_AGENT_ID and
# HOOK_AGENT_TYPE (the subagent a hook fired inside), HOOK_RESP_AGENT_ID and HOOK_RESP_TEXT (an
# Agent call's tool_response.agentId, and its content's text blocks joined by newlines),
# HOOK_RESP_STATUS (its tool_response.status: `completed`, or `async_launched` for a background
# launch), HOOK_LAST_MESSAGE (a SubagentStop's last_assistant_message) and HOOK_AGENT_TRANSCRIPT
# (its agent_transcript_path, the subagent's own transcript). A
# tool_response that is not an object gives those empty, never a jq error: an error
# here would empty every field, and the guards would allow on a payload they could have read.
# For hooks/test-run-record.sh: HOOK_EVENT (hook_event_name), HOOK_ERROR (the first line of a
# PostToolUseFailure's `error`, `Exit code N` for a Bash command that exited non-zero),
# HOOK_INTERRUPT (`true` when is_interrupt or tool_response.interrupted says the run was cut
# short) and HOOK_BACKGROUND (`true` for a Bash call with run_in_background).
# One jq process for all of them: @sh emits each value as a single-quoted shell
# word, so eval assigns it verbatim whatever it contains. On a payload jq cannot
# parse, every field is empty — the hooks then allow: a hook that cannot read its
# input must not block on a guess.
#
# WITHOUT jq (hook_no_jq). Every field would be empty, so the protected-branch, secrets and
# commit guards would allow everything, silently. Instead, a PreToolUse Bash call whose command
# could run `git commit` or `git push` is blocked with an "install jq" message, and every other
# call goes ahead: a commit or a push is the moment the guards exist for, and blocking every
# Bash call would stop the session that has to install jq.
# shellcheck disable=SC2034  # the HOOK_* fields it sets are read by the hooks that source this file
hook_read_input() {
  HOOK_INPUT=$(cat)
  HOOK_TOOL=""; HOOK_COMMAND=""; HOOK_FILE_PATH=""; HOOK_SUBAGENT=""; HOOK_PROMPT=""; HOOK_CWD=""; HOOK_SESSION=""
  HOOK_MESSAGE=""; HOOK_AGENT_ID=""; HOOK_AGENT_TYPE=""; HOOK_RESP_AGENT_ID=""; HOOK_RESP_TEXT=""
  HOOK_RESP_STATUS=""; HOOK_LAST_MESSAGE=""; HOOK_AGENT_TRANSCRIPT=""
  HOOK_EVENT=""; HOOK_ERROR=""; HOOK_INTERRUPT=""; HOOK_BACKGROUND=""
  command -v jq >/dev/null 2>&1 || { hook_no_jq; return 0; }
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
      else "" end)",
    @sh "HOOK_RESP_STATUS=\(.tool_response | if type == "object" then (.status // "" | tostring) else "" end)",
    @sh "HOOK_LAST_MESSAGE=\(.last_assistant_message // "" | tostring)",
    @sh "HOOK_AGENT_TRANSCRIPT=\(.agent_transcript_path // "" | tostring)",
    @sh "HOOK_EVENT=\(.hook_event_name // "" | tostring)",
    @sh "HOOK_ERROR=\(.error // "" | tostring | split("\n") | .[0] // "")",
    @sh "HOOK_INTERRUPT=\(if (.is_interrupt == true) or ((.tool_response | type) == "object" and .tool_response.interrupted == true) then "true" else "" end)",
    @sh "HOOK_BACKGROUND=\(if .tool_input.run_in_background == true then "true" else "" end)"' 2>/dev/null) || assign=""
  [ -n "$assign" ] && eval "$assign"
  # BUG-404: a backslash at the end of a line continues the command on the next one, and bash
  # joins the two. Every reader below works line by line, so `git -C <dir> \` then `commit -m x`
  # on the next line had no line holding `git … commit`: the fast path let it through, and the
  # walk read the verb as `\`. Joined once here, every reader sees the command bash runs.
  HOOK_COMMAND=${HOOK_COMMAND//$'\\\r\n'/ }
  HOOK_COMMAND=${HOOK_COMMAND//$'\\\n'/ }
  # Claude Code on Windows reports a file path with backslashes
  # (C:\Users\x\.sparkle\tasks\y.md). Every path match in the hooks is written
  # with forward slashes, so a backslash path never matched `*/.sparkle/*` and the
  # workflow guard waved the write through. Git Bash reads either spelling.
  HOOK_FILE_PATH=${HOOK_FILE_PATH//'\'//}
  return 0
}

# hook_no_jq — called by hook_read_input when jq is not on PATH. Reads the raw payload with
# bash alone, so it can only look, not parse: when it is a PreToolUse event for Bash and the
# text could run `git commit` or `git push` (a superset: `git` then any words then the verb), it
# prints how to install jq and exits 2, which blocks the call
# (https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event). Anything else returns,
# with every field empty, and the hook allows it as before.
_HOOK_NOJQ_GIT='(^|[^[:alnum:]_.-])git([[:space:]]+[^[:space:]]+)*[[:space:]]+(commit|push)([^[:alnum:]_-]|$)'
hook_no_jq() {
  local one=${HOOK_INPUT//$'\n'/ }
  one=${one//$'\r'/ }
  case $one in *'"PreToolUse"'*) ;; *) return 0 ;; esac
  case $one in *'"Bash"'*) ;; *) return 0 ;; esac
  [[ $one =~ $_HOOK_NOJQ_GIT ]] || return 0
  {
    echo "Sparkle: blocked a git commit or push -- jq is not installed, so Sparkle's hooks cannot read this command to check it (protected branches, secrets, the commit guard)."
    echo "Install jq, then run the command again: winget install jqlang.jq (Windows), brew install jq (macOS), sudo apt-get install jq (Debian, Ubuntu) -- https://jqlang.org/download/"
  } >&2
  exit 2
}

# hook_strip_heredocs <command> — the command without the text of its here-documents. A
# `<<EOF` body is data handed to a command, not commands: a note appended to a file, or a
# commit message, that names `git merge` was read as a merge and blocked. The line carrying
# `<<EOF` stays, so the command before it is still read; the body and its closing line go.
# A body is kept, and read as before, when it can run:
#   * the command line feeds a shell (`bash <<EOF`, `cat <<EOF | sh`, `. /dev/stdin`,
#     `eval`, `source`, `xargs`);
#   * its delimiter is unquoted and the body holds `$(` or a backtick, which the shell
#     expands (https://www.gnu.org/software/bash/manual/html_node/Here-Documents.html);
#   * it has no closing line, so where it ends is a guess.
# A `<<` inside quotes, after a `#`, or in `<<<` (a here-string, which has no word to close
# on) is not a here-document. Quote and `$(` state carries across lines, so a multi-line
# quoted message cannot hide a command.
hook_strip_heredocs() {
  case $1 in *'<<'*) ;; *) printf '%s' "$1"; return 0 ;; esac
  printf '%s\n' "$1" | awk '
    function shellish(s) {
      return (s ~ /(^|[^[:alnum:]_.\/-])(bash|sh|zsh|dash|ksh|eval|source|xargs)([^[:alnum:]_-]|$)/ \
        || s ~ /\/dev\/(stdin|fd)/ || s ~ /(^|[[:space:];&|(])\.[[:space:]]/)
    }
    { line[NR] = $0 }
    END {
      n = NR; sp = 1; stk[1] = "c"; i = 1
      while (i <= n) {
        L = line[i]; len = length(L); nd = 0; k = 1
        while (k <= len) {
          ch = substr(L, k, 1); top = stk[sp]
          if (top == "s") { if (ch == "\047") sp--; k++; continue }
          if (ch == "\\") { k += 2; continue }
          if (top == "d") {
            if (ch == "\"") sp--
            else if (ch == "$" && substr(L, k + 1, 1) == "(") { stk[++sp] = "p"; k++ }
            k++; continue
          }
          if (ch == "\047") { stk[++sp] = "s"; k++; continue }
          if (ch == "\"") { stk[++sp] = "d"; k++; continue }
          if (ch == "(") { stk[++sp] = "p"; k++; continue }
          if (ch == ")") { if (sp > 1) sp--; k++; continue }
          if (ch == "#" && (k == 1 || substr(L, k - 1, 1) ~ /[[:space:];&|(]/)) break
          if (ch == "<" && substr(L, k + 1, 1) == "<") {
            k += 2; strip = 0
            if (substr(L, k, 1) == "-") { strip = 1; k++ }
            while (substr(L, k, 1) ~ /[ \t]/) k++
            w = ""; q = 0
            while (k <= len) {
              c2 = substr(L, k, 1)
              if (c2 == "\047" || c2 == "\"") {
                e = index(substr(L, k + 1), c2); if (e == 0) break
                w = w substr(L, k + 1, e - 1); k += e + 1; q = 1
              } else if (c2 == "\\") { q = 1; k++; w = w substr(L, k, 1); k++ }
              else if (c2 ~ /[ \t\r;&|()<>]/) break
              else { w = w c2; k++ }
            }
            if (w != "") { nd++; dw[nd] = w; dq[nd] = q; ds[nd] = strip }
            continue
          }
          k++
        }
        print L
        i++
        sh = shellish(L)
        for (d = 1; d <= nd; d++) {
          j = i; found = 0; body = ""
          while (j <= n) {
            t = line[j]; sub(/\r$/, "", t); if (ds[d]) sub(/^\t+/, "", t)
            if (t == dw[d]) { found = 1; break }
            body = body "\n" line[j]; j++
          }
          keep = (!found || sh || (!dq[d] && body ~ /\$\(|`/))
          if (keep) { for (m = i; m <= (found ? j : n); m++) print line[m]; i = (found ? j + 1 : n + 1) }
          else i = j + 1
        }
      }
    }'
}

# hook_segments <command> — the command's simple commands, one per line: split
# on `&&`, `||`, `;`, `|`, backticks, newlines and a `{` or `}` standing alone as
# a word. A subshell's `(` (or a `$(`) and its `)` come out as lines of their
# own, so hook_each_git_segment can undo a `cd` made inside one. Empty segments
# are dropped. The text of a here-document is not a command (hook_strip_heredocs).
#
# A `bash -c '<script>'` (or sh, zsh, dash, ksh, with any `-<flags>c`) is opened
# up into `( <script> )`, and an `eval '<script>'` into `<script>`, first: the git
# command inside is then a segment like any other. Both guards used to see only
# `bash` and let `bash -c 'git commit -m x'` through, and a subshell's
# `(git commit -m x)` too, because `git` had to follow a space (bug hunt
# 2026-11-06, BUG-103).
_HOOK_SHELL_C='(^|[[:space:];&|(])(bash|sh|zsh|dash|ksh)([[:space:]]+-[a-zA-Z]+)*[[:space:]]+-[a-zA-Z]*c[[:space:]]+'
_HOOK_EVAL='(^|[[:space:];&|(])eval[[:space:]]+'
hook_segments() {
  printf '%s\n' "$(hook_strip_heredocs "$1")" | sed -E \
      -e "s/${_HOOK_SHELL_C}'([^']*)'/\\1 ( \\4 ) /g" \
      -e "s/${_HOOK_SHELL_C}\"([^\"]*)\"/\\1 ( \\4 ) /g" \
      -e "s/${_HOOK_EVAL}'([^']*)'/\\1 \\2 /g" \
      -e "s/${_HOOK_EVAL}\"([^\"]*)\"/\\1 \\2 /g" \
    | sed -E 's/(&&|\|\||;|\|)/\
/g' | sed -E \
      -e 's/`/\
/g' \
      -e 's/\$?\(/\
(\
/g' \
      -e 's/\)/\
)\
/g' \
      -e 's/(^|[[:space:]])[{}]([[:space:]]|$)/\1\
\2/g' \
    | grep -v '^[[:space:]]*$'
}

# The token group tolerates ANY global git flag between `git` and the
# subcommand — `-C <path>` (quoted or not), `-c key=val`, `--git-dir=`,
# `--no-pager` (bug hunt 2026-09-26, BUG-31). Used only by hook_mentions_git,
# the cheap first look: which word is the subcommand is hook_git_parse's job.
HOOK_GIT_TOKENS='git([[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]]+))*[[:space:]]+'

# hook_mentions_git <verb-alternation> — true when HOOK_COMMAND could run one of
# the verbs at all. The guards' fast path: no I/O and no word walk below it for
# the overwhelming majority of Bash calls. A superset, never the verdict:
# `git` may follow a space, the start, a `;`, `&`, `|`, `(`, `{`, a backtick or
# a `/`, or the quote that opens a `bash -c`/`eval` script (BUG-103).
#
# A git alias runs a verb under another name, and the name is all the command shows
# (BUG-403), so it is also true when any git invocation's subcommand is not one of git's
# own (_hook_maybe_alias): the walk then reads the alias (_hook_resolve_alias).
# A `\git` (bash's way past a shell alias) is git too.
hook_mentions_git() {
  printf '%s' "$HOOK_COMMAND" | grep -qE \
    "(^|[;&|({\`/\\\\]|[[:space:]]|-[a-zA-Z]*c[[:space:]]+[\"']|eval[[:space:]]+[\"'])${HOOK_GIT_TOKENS}($1)([[:space:];&|)\`'\"]|\$)" \
    && return 0
  _hook_maybe_alias
}

# _hook_git_own <word> — true when <word> is one of git's own commands. Git never lets an
# alias hide one of them (https://git-scm.com/docs/git-config#Documentation/git-config.txt-alias),
# so its name is the verb as written. A subset of `git --list-cmds=builtins`: a command left
# out only costs one `git config` read.
_hook_git_own() {
  case $1 in
    add|am|apply|archive|bisect|blame|branch|bundle|cat-file|check-ignore|checkout|cherry|\
    cherry-pick|clean|clone|commit|config|describe|diff|diff-tree|fetch|for-each-ref|\
    format-patch|fsck|gc|grep|hash-object|help|init|log|ls-files|ls-remote|ls-tree|merge|\
    merge-base|mv|notes|pull|push|range-diff|rebase|reflog|remote|replay|reset|restore|\
    rev-list|rev-parse|revert|rm|shortlog|show|show-ref|sparse-checkout|stage|stash|status|\
    switch|symbolic-ref|tag|update-index|update-ref|var|version|worktree) return 0 ;;
  esac
  return 1
}

# _hook_maybe_alias — true when HOOK_COMMAND has a git invocation whose subcommand is not
# one of git's own (_hook_git_own): it may be an alias for a guarded verb. Pure bash, a
# superset: quotes become spaces (so a `bash -c 'git ci'` script is read too) and the shell's
# separators become line breaks. A command that never names git returns at the first test.
_hook_maybe_alias() {
  local s=$HOOK_COMMAND line
  [[ $s =~ (^|[^[:alnum:]_.-])git([^[:alnum:]_.-]|$) ]] || return 1
  s=${s//[\"\']/ }
  s=${s//[;&|()\`\{\}]/$'\n'}
  while IFS= read -r line; do
    case $line in *git*) ;; *) continue ;; esac
    hook_git_parse "$line" || continue
    [ -n "$HG_VERB" ] && ! _hook_git_own "$HG_VERB" && return 0
  done <<< "$s"
  return 1
}

# _hook_resolve_alias <dir> — after hook_git_parse, when HG_VERB is not one of git's own
# commands, reads it as git would an alias: the last `-c alias.<verb>=…` of the segment,
# else `git config --get alias.<verb>` in <dir>, each also in the `alias.<verb>.command`
# spelling (https://git-scm.com/docs/git-config#Documentation/git-config.txt-alias, which
# also says an alias may start with options such as `-c`). The alias's first word that is not an
# option becomes HG_VERB, and its other words go in front of HG_ARGS; an alias of an alias is
# followed too. An alias that starts with `!` runs a shell command, not a git verb, and is
# left as it is (BUG-403).
_hook_resolve_alias() {
  local k=0 a v w take=""
  local -a rest
  while [ "$k" -lt 5 ] && [ -n "$HG_VERB" ] && ! _hook_git_own "$HG_VERB"; do
    v=""
    for a in ${HG_CFGS[@]+"${HG_CFGS[@]}"}; do
      case $a in
        "alias.$HG_VERB="*) v=${a#"alias.$HG_VERB="} ;;
        "alias.$HG_VERB.command="*) v=${a#"alias.$HG_VERB.command="} ;;
      esac
    done
    [ -n "$v" ] || v=$(git -C "$1" config --get "alias.$HG_VERB" 2>/dev/null)
    [ -n "$v" ] || v=$(git -C "$1" config --get "alias.$HG_VERB.command" 2>/dev/null)
    case $v in ""|'!'*) return 0 ;; esac
    hook_words "$v"
    HG_VERB=""; rest=()
    for w in "${HOOK_WORDS[@]}"; do
      if [ -n "$HG_VERB" ]; then rest+=("$w"); continue; fi
      if [ -n "$take" ]; then take=""; continue; fi
      case $w in
        -c|-C|--git-dir|--work-tree|--namespace|--config-env) take=yes ;;
        -*) ;;
        *) HG_VERB=$w ;;
      esac
    done
    HG_ARGS=(${rest[@]+"${rest[@]}"} ${HG_ARGS[@]+"${HG_ARGS[@]}"})
    k=$((k + 1))
  done
  return 0
}

# hook_words <segment> — the segment's shell words, quotes removed, into the
# array HOOK_WORDS. A quoted span is part of the word it touches
# (`--message="a b"` is one word), and an unmatched quote is a word of its own.
# Pure bash: it runs on every segment of every git command, and a fork per
# word costs real time on Windows.
hook_words() {
  local s="$1" w out
  local re='^[[:space:]]*(([^[:space:]"'"'"']|"[^"]*"|'"'"'[^'"'"']*'"'"')+|["'"'"'])'
  local qre='^([^"'"'"']*)("([^"]*)"|'"'"'([^'"'"']*)'"'"')(.*)$'
  HOOK_WORDS=()
  while [[ $s =~ $re ]]; do
    w=${BASH_REMATCH[1]}
    s=${s:${#BASH_REMATCH[0]}}
    out=""
    while [[ $w =~ $qre ]]; do
      out+="${BASH_REMATCH[1]}${BASH_REMATCH[3]}${BASH_REMATCH[4]}"
      w=${BASH_REMATCH[5]}
    done
    HOOK_WORDS+=("$out$w")
  done
}

# hook_git_parse <segment> — reads the segment's git invocation the way git reads
# its own command line, and sets:
#   HG_VERB   the subcommand: the first word after `git` that is not one of git's
#             global options or the value of one (https://git-scm.com/docs/git#_options).
#             Never a later word.
#   HG_DASHC  the directory the global `-C` options name, each relative to the one
#             before, as git joins them; empty when there is none
#   HG_ARGS   the words after the subcommand
#   HG_CFGS   the values of the global `-c` options, in order (an alias may be one)
#   HG_GITDIR / HG_WORKTREE  the repository and work tree the segment names some
#             other way: a `GIT_DIR=`/`GIT_WORK_TREE=` word before `git` (also
#             after `env`), then `--git-dir`/`--work-tree`, which win, as git's
#             own options override its environment. Unresolved; empty when none.
# Returns 1 when no word of the segment is `git`.
#
# It used to be a regex, `git (<any token>)* <verb>`, taking the verb as the last
# word of grep's leftmost-LONGEST match. Every word of a quoted message is a token
# too, so `git commit -m "fix the push step"` was typed as a push, and the
# protected-branch check and the staged-content secret scan never ran; and the
# first `-C` anywhere in the segment was taken as the directory, so
# `git commit -C HEAD` (reuse a message) was judged in `<cwd>/HEAD`, not a repo,
# and allowed (bug hunt 2026-11-06, BUG-100 and BUG-102). `--git-dir` and
# `--work-tree` were skipped with their values and never used, and a `GIT_DIR=`
# prefix was never read, so `git --git-dir=<main>/.git --work-tree=<main> commit`
# from a feature worktree was judged on the feature branch (bug hunt 2026-11-07,
# BUG-273).
hook_git_parse() {
  local i=0 n w v
  HG_VERB=""; HG_DASHC=""; HG_ARGS=(); HG_GITDIR=""; HG_WORKTREE=""; HG_CFGS=()
  hook_words "$1"
  n=${#HOOK_WORDS[@]}
  while [ "$i" -lt "$n" ]; do
    case ${HOOK_WORDS[$i]} in
      git|*/git|git.exe|*/git.exe|'\git'|'\git.exe') break ;;
      GIT_DIR=*) HG_GITDIR=${HOOK_WORDS[$i]#GIT_DIR=} ;;
      GIT_WORK_TREE=*) HG_WORKTREE=${HOOK_WORDS[$i]#GIT_WORK_TREE=} ;;
    esac
    i=$((i + 1))
  done
  [ "$i" -lt "$n" ] || return 1
  i=$((i + 1))
  while [ "$i" -lt "$n" ]; do
    w=${HOOK_WORDS[$i]}
    case $w in
      -C)
        i=$((i + 1)); v=${HOOK_WORDS[$i]-}
        # shellcheck disable=SC2088  # matching a literal "~" word, to expand it
        case $v in "~") v=$HOME ;; "~/"*) v="$HOME/${v#\~/}" ;; esac
        case $v in
          "") ;;
          /*|[A-Za-z]:[\\/]*) HG_DASHC=$v ;;
          *) HG_DASHC=${HG_DASHC:+${HG_DASHC%/}/}$v ;;
        esac ;;
      --git-dir) i=$((i + 1)); HG_GITDIR=${HOOK_WORDS[$i]-} ;;
      --git-dir=*) HG_GITDIR=${w#--git-dir=} ;;
      --work-tree) i=$((i + 1)); HG_WORKTREE=${HOOK_WORDS[$i]-} ;;
      --work-tree=*) HG_WORKTREE=${w#--work-tree=} ;;
      -c) i=$((i + 1)); HG_CFGS+=("${HOOK_WORDS[$i]-}") ;;
      --namespace|--super-prefix|--config-env|--attr-source) i=$((i + 1)) ;;
      -*) ;;
      *) HG_VERB=$w; HG_ARGS=("${HOOK_WORDS[@]:$((i + 1))}"); return 0 ;;
    esac
    i=$((i + 1))
  done
  return 0
}

# hook_git_verb <segment> <verb-alternation> — the git subcommand this segment
# runs, if it is one of the given verbs (e.g. "commit|push"); empty otherwise.
hook_git_verb() {
  local re="^($2)\$"
  hook_git_parse "$1" || return 0
  [[ $HG_VERB =~ $re ]] && printf '%s' "$HG_VERB"
  return 0
}

# _hook_join <base> <path> — <path> resolved against <base>.
_hook_join() {
  case "$2" in
    /*|[A-Za-z]:[\\/]*) printf '%s' "$2" ;;
    *) printf '%s/%s' "${1%/}" "$2" ;;
  esac
}

# _hook_tilde <path> — <path> with a leading `~` or `~/` expanded, as the shell would.
_hook_tilde() {
  # shellcheck disable=SC2088  # matching a literal "~" word, to expand it
  case $1 in "~") printf '%s' "$HOME" ;; "~/"*) printf '%s/%s' "$HOME" "${1#\~/}" ;; *) printf '%s' "$1" ;; esac
}

# _hook_repo_env <dir> — after hook_git_parse read a segment run from <dir>, the
# repository it really acts on, into HG_ENV_GITDIR and HG_ENV_WORKTREE (absolute,
# or empty): HG_GITDIR and HG_WORKTREE resolved against <dir>, as git resolves
# them after its `-C`. A work tree with no git dir keeps the repository git would
# find from <dir>. A path that does not exist is dropped, and the segment is
# judged where it runs, as the hook always did (bug hunt 2026-11-07, BUG-273).
_hook_repo_env() {
  HG_ENV_GITDIR=""; HG_ENV_WORKTREE=""
  if [ -n "$HG_GITDIR" ]; then
    HG_ENV_GITDIR=$(_hook_join "$1" "$(_hook_tilde "$HG_GITDIR")")
    [ -e "$HG_ENV_GITDIR" ] || HG_ENV_GITDIR=""
  fi
  if [ -n "$HG_WORKTREE" ]; then
    HG_ENV_WORKTREE=$(_hook_join "$1" "$(_hook_tilde "$HG_WORKTREE")")
    [ -d "$HG_ENV_WORKTREE" ] || HG_ENV_WORKTREE=""
  fi
  if [ -z "$HG_ENV_GITDIR" ] && [ -n "$HG_ENV_WORKTREE" ]; then
    HG_ENV_GITDIR=$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null)
    [ -n "$HG_ENV_GITDIR" ] || HG_ENV_WORKTREE=""
  fi
  return 0
}

# hook_in_repo <command>... — runs <command> with GIT_DIR and GIT_WORK_TREE set
# to the repository _hook_repo_env found, so every git call inside it (HEAD, the
# index, the config) reads the repository the segment acts on. Without one it
# runs <command> as it is.
hook_in_repo() {
  if [ -z "${HG_ENV_GITDIR:-}" ]; then "$@"
  elif [ -z "${HG_ENV_WORKTREE:-}" ]; then GIT_DIR=$HG_ENV_GITDIR "$@"
  else GIT_DIR=$HG_ENV_GITDIR GIT_WORK_TREE=$HG_ENV_WORKTREE "$@"
  fi
}

# hook_cd_target <segment> — the directory a bare `cd <dir>` segment moves to,
# or nothing when the segment is not a cd.
hook_cd_target() {
  local n i=0 w
  hook_words "$1"
  n=${#HOOK_WORDS[@]}
  [ "$n" -gt 0 ] && [ "${HOOK_WORDS[0]}" = builtin ] && i=1
  [ $((n - i)) -eq 2 ] || return 0
  case ${HOOK_WORDS[$i]} in cd|pushd) ;; *) return 0 ;; esac
  w=${HOOK_WORDS[$((i + 1))]}
  # shellcheck disable=SC2088  # matching a literal "~" word, to expand it
  case $w in "~") w=$HOME ;; "~/"*) w="$HOME/${w#\~/}" ;; esac
  printf '%s' "$w"
}

# hook_dash_c <segment> — the directory the segment's global `git -C` options
# name, if any (hook_git_parse).
hook_dash_c() {
  hook_git_parse "$1" && printf '%s' "$HG_DASHC"
  return 0
}

# hook_unquoted <segment> — the segment with every quoted span removed, so a
# flag test reads the command's own flags and never the text of a message
# (`git merge -m 'no --abort needed' x` is a merge, not an abort).
hook_unquoted() {
  printf '%s' "$1" | sed -E 's/"[^"]*"//g; s/'"'"'[^'"'"']*'"'"'//g'
}

# _hook_switch_target <dir> — after hook_git_parse read a `git checkout` or
# `git switch` (HG_ARGS), the branch it leaves HEAD on in <dir>: the new branch of
# `-b`/`-B`/`-c`/`-C`/`--orphan`, else the first plain word when it names a local
# branch, or a remote one that checkout/switch would create it from. Nothing when
# HEAD does not move to a branch it can name: `checkout <ref> -- <paths>`,
# `--detach`, a commit, a path, a word in a variable.
_hook_switch_target() {
  local a take="" new="" first="" detach=""
  for a in "${HG_ARGS[@]}"; do
    if [ -n "$take" ]; then new=$a; take=""; continue; fi
    case $a in
      -b|-B|-c|-C|--orphan|--create|--force-create) take=yes ;;
      --) [ -n "$new" ] || return 0; break ;;
      -d|--detach) detach=yes ;;
      -*) ;;
      *) [ -n "$first" ] || first=$a ;;
    esac
  done
  if [ -n "$new" ]; then printf '%s' "$new"; return 0; fi
  [ -z "$detach" ] && [ -n "$first" ] || return 0
  if git -C "$1" rev-parse --verify --quiet "refs/heads/$first" >/dev/null 2>&1 \
     || git -C "$1" for-each-ref --format='%(refname)' refs/remotes/ 2>/dev/null \
        | awk -v c="$first" '{ sub(/^refs\/remotes\/[^\/]+\//, "") } $0 == c { f = 1 } END { exit !f }'; then
    printf '%s' "$first"
  fi
}

# hook_each_git_segment <verb-alternation> <callback> — calls
# `<callback> <verb> <dir> <segment>` for every segment of HOOK_COMMAND that runs
# one of the given git verbs, where <dir> is the repository it acts on: its own
# global `-C`, resolved against whatever directory the preceding `cd` segments
# moved to, starting from the payload's cwd (else the hook's own). A `( ... )`
# subshell's cd ends with it. While the callback runs:
#   HG_ARGS      the words after the subcommand (hook_git_parse)
#   HOOK_BRANCH  the branch an earlier `git checkout`/`git switch` in the same
#                command left that repository on, or empty: read HEAD. A
#                PreToolUse hook runs BEFORE the command, so HEAD names the branch
#                the command STARTS on, and `git checkout main && git commit`
#                from a feature branch was judged on the feature branch
#                (bug hunt 2026-11-06, BUG-101).
#   GIT_DIR / GIT_WORK_TREE  exported to the callback when the segment names its
#                repository with `--git-dir`, `--work-tree` or a `GIT_DIR=` prefix
#                (hook_in_repo), so its `git -C <dir>` calls read that repository
#                and not the one the command was typed in (BUG-273).
# Sets HOOK_GIT_SEEN to the number of segments that ran git at all, whatever the
# subcommand. Stops early, with the callback's status, if a callback returns
# non-zero.
hook_each_git_segment() {
  local verbs="$1" cb="$2" base seg dir c rc k re btop="" br=""
  local -a s_base=() s_btop=() s_br=()
  re="^($verbs)\$"
  base="${HOOK_CWD:-.}"
  HOOK_GIT_SEEN=0
  while IFS= read -r seg; do
    case $seg in
      "(") s_base+=("$base"); s_btop+=("$btop"); s_br+=("$br"); continue ;;
      ")") k=${#s_base[@]}
           if [ "$k" -gt 0 ]; then
             k=$((k - 1)); base=${s_base[$k]}; btop=${s_btop[$k]}; br=${s_br[$k]}
             unset "s_base[$k]" "s_btop[$k]" "s_br[$k]"
           fi
           continue ;;
    esac
    c=""
    case $seg in *cd*|*pushd*) c=$(hook_cd_target "$seg") ;; esac
    if [ -n "$c" ]; then base=$(_hook_join "$base" "$c"); continue; fi
    case $seg in *git*) ;; *) continue ;; esac
    hook_git_parse "$seg" || continue
    HOOK_GIT_SEEN=$((HOOK_GIT_SEEN + 1))
    dir="$base"
    [ -n "$HG_DASHC" ] && dir=$(_hook_join "$base" "$HG_DASHC")
    HG_ENV_GITDIR=""; HG_ENV_WORKTREE=""
    if [ -n "$HG_GITDIR$HG_WORKTREE" ]; then
      _hook_repo_env "$dir"
      [ -n "$HG_ENV_WORKTREE" ] && dir=$HG_ENV_WORKTREE
    fi
    hook_in_repo _hook_resolve_alias "$dir"
    case $HG_VERB in
      checkout|switch)
        c=$(hook_in_repo _hook_switch_target "$dir")
        if [ -n "$c" ]; then
          k=$(hook_in_repo git -C "$dir" rev-parse --show-toplevel 2>/dev/null)
          [ -n "$k" ] && { btop=$k; br=$c; }
        fi ;;
    esac
    [[ $HG_VERB =~ $re ]] || continue
    HOOK_BRANCH=""
    if [ -n "$br" ] && [ "$(hook_in_repo git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" = "$btop" ]; then
      HOOK_BRANCH=$br
    fi
    hook_in_repo "$cb" "$HG_VERB" "$dir" "$seg"; rc=$?
    [ "$rc" -eq 0 ] || return "$rc"
  done < <(hook_segments "$HOOK_COMMAND")
  return 0
}
