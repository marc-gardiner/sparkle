#!/bin/bash
# PostToolUse hook: record every subagent dispatch that ran (ROADMAP.md Phase 96).
#
# One line per dispatch, `<epoch> TAB <agent> TAB <slug> TAB <session>`, appended to
# <git common dir>/sparkle-dispatches.log, plus a fifth field `lenses=...` when the prompt
# carried lens blocks (WHICH LENSES, below). scripts/commit-guard.sh C6 reads it, so
# "the TDD agent ran" is something a hook saw, not something the model claims. The
# first live --full run (E1a, 2026-10-28) had the build orchestrator do the TDD,
# verify, standards and adversarial steps itself and write a record saying they ran,
# down to invented timestamps. A record the model writes cannot prove the model did
# the work; this hook sees the dispatch, so it can.
#
# WHY PostToolUse. It fires only after a tool call succeeds, so a dispatch that was
# blocked or failed is never recorded -- the line means the agent ran and returned.
# It also fires for tool calls made inside subagents, so a dispatch is recorded
# whichever context made it (https://code.claude.com/docs/en/hooks#hook-lifecycle,
# #hook-locations). Since v16.4.0 the /sparkle:build session dispatches the workers
# itself, as /sparkle:task's no-spec path always has. Sparkle dispatch is synchronous
# (context/subagent-dispatch.md), so "returned" is "finished". Before ROADMAP.md
# Phase 97 the record was kept by a PreToolUse hook (since removed), which logged the
# dispatch before it ran.
#
# WHERE. Inside .git, so it is never committed or diffed, and shared by every
# worktree of the repo. The session that dispatches usually sits in the main checkout,
# not the build's worktree (below), which is why the log is keyed to the common dir
# and not to a worktree.
#
# WHICH SLUG. First match wins, in this order:
#   1. A prompt line that is only `slug: <slug>` (leading spaces or tabs and a
#      trailing CR allowed; the first such line). Every Sparkle worker dispatch
#      carries one (commands/build.md, context/task-quality-steps.md).
#   2. The cwd's branch, when it is feature/* or task/*.
#   3. A looser match anywhere in the prompt: `slug:` mid-line, or a feature/ or
#      task/ branch name.
# A dispatch that names none of them is recorded with no slug and counts for
# nothing -- an unattributed record must not satisfy anyone's check.
#
# Why the prompt line beats the cwd (v16.4.0). The cwd is where the dispatching
# session's shell sits, and that is often not the item being built:
#   - "A subagent starts in the main conversation's current working directory."
#     (https://code.claude.com/docs/en/sub-agents, "Write subagent files")
#   - A main-session `cd` carries over only while it stays inside the project
#     directory (or an added directory); outside, "Claude Code resets to the
#     project directory" (https://code.claude.com/docs/en/tools-reference, "What
#     persists between commands").
#   - The payload's `cwd` is the "Current working directory when the hook is
#     invoked" (https://code.claude.com/docs/en/hooks, "Common input fields").
# A build worktree defaults to ~/sparkle-wt/<repo-slug>/ (context/git-operations.md
# § Worktree Location), outside the project, so the session dispatches from the main
# checkout, on whatever branch that is. If it is on another task's task/ or feature/
# branch (say, mid no-spec task), a cwd-first rule files this build's dispatches under
# the other task: this build's C6 fails, or the other task's C6 passes for work it did
# not get. The line-anchored prompt line names the item the dispatcher meant.
#
# This opens no new forgery path. The prompt line is written by a model, but so is the
# loose fallback that has always run when the cwd is off a task branch; and the agent
# still has to actually run and return for PostToolUse to fire at all.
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
# WHICH LENSES (docs/quality-programme-design.md § 17). The standards dispatch carries the
# output of `scripts/quality-lenses.sh --inject`: one `=== LENS <id> sha256:<hash> ===` block
# per lens. This hook re-hashes the text each block actually carried (scripts/lib/lens-block.sh)
# and records `<id>:<hash>:ok`, or `:altered` when it is not the hash the header declares,
# comma-separated. C7 compares those hashes with the lens files, so "the agent was given the
# lens" is something this hook saw in the prompt that was sent, not the agent's word.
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

# The three sources, in WHICH SLUG's order. Each prints a slug or nothing.
line_slug() {
  printf '%s\n' "$HOOK_PROMPT" | tr -d '\r' \
    | sed -nE 's/^[[:blank:]]*slug:[[:blank:]]*([a-z0-9][a-z0-9-]*)[[:blank:]]*$/\1/p' | head -1
}
branch_slug() {
  local branch
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  case "$branch" in feature/*|task/*) printf '%s' "${branch#*/}" ;; esac
}
loose_slug() {
  printf '%s\n' "$HOOK_PROMPT" \
    | sed -nE 's/.*(^|[^A-Za-z0-9_-])(slug:[[:space:]]*|feature\/|task\/)([a-z0-9][a-z0-9-]*).*/\3/p' \
    | head -1
}

slug=$(line_slug)
[ -n "$slug" ] || slug=$(branch_slug)
[ -n "$slug" ] || slug=$(loose_slug)

session="$HOOK_SESSION"
case "$session" in *[!A-Za-z0-9_-]*) session="" ;; esac

# shellcheck source=../scripts/lib/lens-block.sh
lenses=$(. "$(dirname "$0")/../scripts/lib/lens-block.sh" 2>/dev/null && printf '%s\n' "$HOOK_PROMPT" | lens_record)

{ printf '%s\t%s\t%s\t%s' "$(date +%s)" "$AGENT" "$slug" "$session"
  [ -z "$lenses" ] || printf '\tlenses=%s' "$lenses"
  printf '\n'; } >> "$common/sparkle-dispatches.log" 2>/dev/null
exit 0
