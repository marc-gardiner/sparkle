#!/bin/bash
# PostToolUse hook: record every subagent dispatch that ran (ROADMAP.md Phase 96).
#
# One line per dispatch, `<epoch> TAB <agent> TAB <slug> TAB <session>`, appended to
# <git common dir>/sparkle-dispatches.log. scripts/commit-guard.sh C6 reads it, so
# "the TDD agent ran" is something a hook saw, not something the model claims. The
# first live --full run (E1a, 2026-10-28) had the build orchestrator do the TDD,
# verify, standards and adversarial steps itself and write a record saying they ran,
# down to invented timestamps. A record the model writes cannot prove the model did
# the work; this hook sees the dispatch, so it can.
#
# WHY PostToolUse. It fires only after a tool call succeeds, so a dispatch that was
# blocked or failed is never recorded -- the line means the agent ran and returned.
# It also fires for tool calls made inside subagents, which is where the build
# orchestrator dispatches its workers (https://code.claude.com/docs/en/hooks#hook-lifecycle,
# #hook-locations). Sparkle dispatch is synchronous (context/subagent-dispatch.md),
# so "returned" is "finished". Until ROADMAP.md Phase 97 this lived in
# workflow-transition-guard.sh on PreToolUse, which recorded the dispatch before it ran.
#
# WHERE. Inside .git, so it is never committed or diffed, and shared by every
# worktree of the repo. Nested workers do not always inherit the orchestrator's
# worktree cwd, which is why the log is keyed to the common dir and not to a worktree.
#
# WHICH SLUG. The cwd's branch when it is feature/* or task/*; otherwise the slug
# the dispatch prompt names (`slug: <slug>`, or a feature/ or task/ branch name). A
# dispatch that names neither is recorded with no slug and counts for nothing -- an
# unattributed record must not satisfy anyone's check.
#
# WHICH SESSION. The payload's session_id, which is the main session's even for a
# dispatch made inside a subagent (its transcript sits under that session's
# directory, https://code.claude.com/docs/en/sub-agents). scripts/closeout-usage.sh
# reads it to find which sessions worked on a task, so the close-out can sum their
# tokens (ROADMAP.md Phase 97). The session's own branch cannot say that: Sparkle
# builds in a worktree, so the session usually sits on another branch. An id with
# anything but letters, digits, `-` or `_` is left out, for the same reason as the
# agent name below. Lines written before this column have three fields.
#
# It never blocks. Failing to write is silent on purpose: this is evidence-gathering,
# and a hook that blocks real work because a log was unwritable would be disabled.
# C6 is the side that fails closed when the record is missing.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input

case "$HOOK_TOOL" in
  # `Agent` is the subagent tool's current name; `Task` stays for a host still on
  # the old one (https://code.claude.com/docs/en/hooks#pretooluse).
  Task|Agent) ;;
  *) exit 0 ;;
esac

AGENT="${HOOK_SUBAGENT#sparkle:}"
[ -n "$AGENT" ] || exit 0
# An agent name is [a-z0-9-] by convention (scripts/agent-registry-guard.sh A1 pins
# it to the filename). Anything else is not a Sparkle agent, and a tab or newline in
# it would let one dispatch write a second, made-up record.
case "$AGENT" in *[!a-z0-9-]*) exit 0 ;; esac

cwd="${HOOK_CWD:-.}"
common=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null) || exit 0
case "$common" in /*|[A-Za-z]:*) ;; *) common="$cwd/$common" ;; esac

slug=""
branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
case "$branch" in feature/*|task/*) slug="${branch#*/}" ;; esac
if [ -z "$slug" ]; then
  slug=$(printf '%s\n' "$HOOK_PROMPT" \
    | sed -nE 's/.*(^|[^A-Za-z0-9_-])(slug:[[:space:]]*|feature\/|task\/)([a-z0-9][a-z0-9-]*).*/\3/p' \
    | head -1)
fi

session="$HOOK_SESSION"
case "$session" in *[!A-Za-z0-9_-]*) session="" ;; esac

printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$AGENT" "$slug" "$session" >> "$common/sparkle-dispatches.log" 2>/dev/null
exit 0
