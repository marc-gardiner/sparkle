#!/bin/bash
# UserPromptSubmit and PostModelSwitch hook: two warnings, one line each, never a block.
#
#   1. A reused session. A Sparkle command starts in a session that already ran one. The
#      context the first command filled is carried, and paid for, on every call of the second:
#      one run that stayed in a single session spent most of its cost there. `go` and `doctor`
#      only read the state of the work, so they neither count nor warn.
#   2. A model that differs. The command's recommended model is not the session's. The
#      recommendation (context/model-selection-strategy.md, Command-Level Model Selection):
#      `spec` Opus; `reflect`, `roadmap`, `ignite`, `c4`, `bug-hunt` and `docs-review` Sonnet; `build`, `verify` and `close` the task's
#      `model` in Scout's graph, read with scripts/task-model.sh. A command's frontmatter
#      cannot carry it, because a pin forces the model for the turn.
#
# It warns and carries on: exit 0 on every path, and a message only when it is sure.
#
# WHAT CLAUDE CODE SENDS (probed on 2.1.325, headless; field names only).
#   UserPromptSubmit: session_id, transcript_path, cwd, prompt_id, permission_mode,
#     hook_event_name, prompt. `prompt` is the line as typed, `/sparkle:build <slug>`
#     (https://code.claude.com/docs/en/hooks#userpromptsubmit: "the hook receives that line as
#     you typed it rather than the expanded skill content"). It holds no model.
#   PostModelSwitch: the common fields plus from_model, to_model, requested_model, source,
#     context_tokens. to_model is a full id such as claude-sonnet-5-5
#     (https://code.claude.com/docs/en/hooks#common-input-fields: "use a PostModelSwitch hook to
#     follow the model as it changes during a session").
#   SessionStart carried no model in the probe (the docs: "Claude Code doesn't always include
#   it"), so it has no entry here.
# THE SESSION'S MODEL, in order: the newest PostModelSwitch record for the session; else the
# last assistant message's `message.model` in the transcript; else unknown, and then the model
# warning is not given. The first prompt of a fresh session has neither, which is why a fresh
# session on the wrong model is not caught until its first reply.
# HOW THE USER SEES IT. A UserPromptSubmit hook's plain stdout goes to Claude, not the user
# (https://code.claude.com/docs/en/hooks#userpromptsubmit). `systemMessage` ("Warning message
# shown to the user") reached the user as a notice and not Claude's context in the probe, so
# the line goes there.
#
# THE RECORD. <git common dir>/sparkle-sessions.log, one line per event, tab separated:
#   <epoch> TAB <session id> TAB command TAB <command name> TAB <slug or ->
#   <epoch> TAB <session id> TAB model   TAB <to_model>
# scripts/scout-misses.sh reads the `command` lines: a close-out whose session ran more than
# one Sparkle command cannot have its peak compared with the task's estimate. A project outside
# a git repository has no record, so no reuse warning and no model record, never an error.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

HERE="$(cd "$(dirname "$0")" && pwd)"
INPUT=$(cat)
# Fields are joined with a unit separator, not a tab: `read` folds runs of tabs, which would
# shift every field after an empty one.
IFS=$'\x1f' read -r event session cwd transcript prompt to_model < <(
  printf '%s' "$INPUT" | jq -r '[.hook_event_name // "", .session_id // "", .cwd // "",
    .transcript_path // "", ((.prompt // "") | split("\n")[0]), .to_model // ""] | join("\u001f")' 2>/dev/null)
[ -n "$session" ] && [ -n "$cwd" ] || exit 0
case "$session" in *[!A-Za-z0-9_-]*) exit 0 ;; esac

common=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null) || common=""
case "$common" in "") ;; /*|[A-Za-z]:*) ;; *) common="$cwd/$common" ;; esac
LOG=""; [ -n "$common" ] && LOG="$common/sparkle-sessions.log"

if [ "$event" = PostModelSwitch ]; then
  to_model=$(printf '%s' "$to_model" | tr -cd 'A-Za-z0-9._[-]')
  [ -n "$to_model" ] || exit 0
  [ -n "$LOG" ] && printf '%s\t%s\tmodel\t%s\n' "$(date +%s)" "$session" "$to_model" >> "$LOG" 2>/dev/null
  exit 0
fi
[ "$event" = UserPromptSubmit ] || exit 0

# A Sparkle command: `/sparkle:<name>` then optional arguments. Anything else is not ours.
case "$prompt" in /sparkle:*) ;; *) exit 0 ;; esac
rest=${prompt#/sparkle:}
name=${rest%%[[:space:]]*}
args=""; [ "$name" != "$rest" ] && args=${rest#"$name"}
case "$name" in ""|*[!a-z0-9-]*) exit 0 ;; esac
# go and doctor only read the state of the work; the reuse warning is about the commands that
# fill a session.
case "$name" in go|doctor) exit 0 ;; esac
# The slug is the first word of the arguments, when it looks like one.
slug=""
for w in $args; do
  case "$w" in -*) continue ;; esac
  case "$w" in *[!a-z0-9-]*|"") ;; *) slug=$w ;; esac
  break
done

lines=()

# 1. A reused session: an earlier command of this session is on record.
if [ -n "$LOG" ] && [ -f "$LOG" ]; then
  prior=$(awk -F'\t' -v s="$session" '$2 == s && $3 == "command" { n = $4 } END { print n }' "$LOG" 2>/dev/null)
  if [ -n "$prior" ]; then
    lines+=("Sparkle: this session already ran /sparkle:$prior. A fresh session for /sparkle:$name keeps the context small and the cost down; you can carry on here.")
  fi
fi
[ -n "$LOG" ] && printf '%s\t%s\tcommand\t%s\t%s\n' "$(date +%s)" "$session" "$name" "${slug:--}" >> "$LOG" 2>/dev/null

# 2. A model that differs from the recommendation.
want=""
case "$name" in
  spec) want=opus ;;
  reflect|roadmap|ignite|c4|bug-hunt|docs-review) want=sonnet ;;
  build|verify|close)
    if [ -n "$slug" ]; then
      wt=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)
      # The task's own work tree, when one is checked out on <type>/<slug>.
      tw=$(git -C "$cwd" worktree list --porcelain 2>/dev/null \
        | awk -v s="$slug" '/^worktree /{ p = substr($0, 10) } /^branch /{ n = split($2, a, "/"); if (a[n] == s) { print p; exit } }')
      [ -n "$tw" ] && wt=$tw
      if [ -n "$wt" ]; then
        want=$(bash "$HERE/../scripts/task-model.sh" "$wt" "$slug" 2>/dev/null | sed -n 's/^model: //p' | head -1)
      fi
    fi ;;
esac
case "$want" in opus|sonnet|haiku) ;; *) want="" ;; esac

if [ -n "$want" ]; then
  have=""
  if [ -n "$LOG" ] && [ -f "$LOG" ]; then
    have=$(awk -F'\t' -v s="$session" '$2 == s && $3 == "model" { m = $4 } END { print m }' "$LOG" 2>/dev/null)
  fi
  if [ -z "$have" ] && [ -n "$transcript" ] && [ -f "$transcript" ]; then
    have=$(tail -n 400 "$transcript" 2>/dev/null \
      | jq -r 'select(.type == "assistant") | .message.model // empty' 2>/dev/null \
      | grep '^claude-' | tail -1)
  fi
  case "$have" in
    *opus*) family=opus ;; *sonnet*) family=sonnet ;; *haiku*) family=haiku ;; *) family="" ;;
  esac
  if [ -n "$family" ] && [ "$family" != "$want" ]; then
    lines+=("Sparkle: /sparkle:$name is recommended on $want${slug:+ for $slug}, and this session is on $family. Switch with /model $want, or carry on.")
  fi
fi

[ "${#lines[@]}" -gt 0 ] || exit 0
msg=$(printf '%s\n' "${lines[@]}")
jq -nc --arg m "${msg%$'\n'}" '{systemMessage: $m}' 2>/dev/null
exit 0
