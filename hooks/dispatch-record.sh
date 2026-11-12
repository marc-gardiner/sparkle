#!/bin/bash
# PostToolUse hook: record every subagent dispatch that ran (ROADMAP.md Phase 96).
#
# One line per dispatch, `<epoch> TAB <agent> TAB <slug> TAB <session>`, appended to
# <git common dir>/sparkle-dispatches.log, plus a field `lenses=...` when the prompt carried
# lens blocks (WHICH LENSES, below), a field `report=<agentId>` when it kept the standards
# agent's report (THE STANDARDS REPORT, below), and a field `rules=...` when it carried a rules
# block (WHICH RULES, below). Read them by their key, not position. scripts/commit-guard.sh C6 reads it, so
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
# itself, as the old /sparkle:task's no-spec path always had. Sparkle dispatch is synchronous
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
#      carries one (commands/build.md, context/build-steps/spec-dropped.md).
#   2. The cwd's branch, when it is a task branch, `<type>/<slug>`
#      (scripts/lib/task-branch.sh says which prefixes are; the admin branches are not).
#   3. A looser match anywhere in the prompt: `slug:` mid-line, or a task branch
#      name (`<type>/<slug>`, the same prefixes).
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
# checkout, on whatever branch that is. If it is on another task's
# branch (say, mid spec-dropped task), a cwd-first rule files this build's dispatches under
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
# WHICH LENSES (docs/quality-programme-design.md § 20). The standards dispatch carries the
# output of `scripts/quality-lenses.sh --inject`: one `=== LENS <id> sha256:<hash> ===` block
# per lens. This hook re-hashes the text each block actually carried (scripts/lib/lens-block.sh)
# and records `<id>:<hash>:ok`, or `:altered` when it is not the hash the header declares,
# comma-separated. C7 compares those hashes with the lens files, so "the agent was given the
# lens" is something this hook saw in the prompt that was sent, not the agent's word.
#
# THE STANDARDS REPORT (docs/quality-programme-design.md § 28). The standards agent's report is
# kept on disk, so a script can compare its findings with its own `Lens results:` line (the
# check is ROADMAP.md Phase 87 Wave 3a's second part; this hook only keeps the report). Only
# build-standards-agent's report is kept. It arrives one of two ways
# (https://code.claude.com/docs/en/hooks#posttooluse-input, the Agent tool_response table):
#   - in the Agent call's tool_response.content, the subagent's final text blocks;
#   - in auto mode, through SubagentHandback: content then holds only a note, and the report is
#     that call's tool_input.message. The hook also runs on SubagentHandback's PostToolUse,
#     which fires inside the subagent, before its Agent call returns, with the subagent's
#     agent_id and agent_type. It parks the message at sparkle-reports/.pending/<agent_id>.md.
# On the Agent call, a parked message whose name is the response's agentId is moved to
# sparkle-reports/<slug>/<agentId>.md; with none, the content's text is written there. The log
# line gains `report=<agentId>`. agent_id and agentId are taken to name the same run: the
# docs' SubagentStop example pairs agent_id def456 with subagents/agent-def456.jsonl, and the
# subagent transcripts are named agent-<agentId>.jsonl. A dispatch with no slug, no agentId,
# or nothing to keep gets no report and no field. An id with anything but letters, digits,
# `-` or `_` is refused, since it becomes a file name.
#
# WHICH RULES (ROADMAP.md Phase 56, item 56a). A dispatch can carry the output of
# `scripts/agent-rules-select.sh --inject`: one `=== RULES <n> ===` block holding a
# `=== RULE <rule> sha256:<hash> ===` block per agent rule. This hook re-hashes the text each
# rule block carried (scripts/lib/rules-block.sh) and records `<rule>:<hash>:ok`, or `:altered`,
# comma-separated, in a last field `rules=...`; `rules=none` when the block held no rule, so a
# dispatch handed no rules differs from one handed no block. The lens and report fields are
# written exactly as before; a line with no rules block has no rules field. scripts/commit-guard.sh
# C9 reads the field (item 56b, docs/quality-programme-design.md § 57).
#
# It never blocks. Failing to write is silent on purpose: this is evidence-gathering,
# and a hook that blocks real work because a log was unwritable would be disabled.
# C6 is the side that fails closed when the record is missing.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input

REPORTED_AGENT=build-standards-agent

# safe_id <id> -- 0 when <id> can be a file name: letters, digits, `-` and `_` only.
safe_id() { case "$1" in ""|*[!A-Za-z0-9_-]*) return 1 ;; esac; return 0; }

case "$HOOK_TOOL" in
  # `Agent` is the subagent tool's current name; `Task` stays for a host still on
  # the old one (https://code.claude.com/docs/en/hooks#pretooluse).
  Task|Agent) ;;
  SubagentHandback) ;;
  *) exit 0 ;;
esac

cwd="${HOOK_CWD:-.}"
common=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null) || exit 0
case "$common" in /*|[A-Za-z]:*) ;; *) common="$cwd/$common" ;; esac
REPORTS="$common/sparkle-reports"

# A hand-back is parked for its Agent call to pick up; it is not a dispatch, so no log line.
if [ "$HOOK_TOOL" = SubagentHandback ]; then
  [ "${HOOK_AGENT_TYPE#sparkle:}" = "$REPORTED_AGENT" ] || exit 0
  safe_id "$HOOK_AGENT_ID" || exit 0
  [ -n "$HOOK_MESSAGE" ] || exit 0
  mkdir -p "$REPORTS/.pending" 2>/dev/null &&
    printf '%s\n' "$HOOK_MESSAGE" > "$REPORTS/.pending/$HOOK_AGENT_ID.md" 2>/dev/null
  exit 0
fi

AGENT="${HOOK_SUBAGENT#sparkle:}"
[ -n "$AGENT" ] || exit 0
# An agent name is [a-z0-9-] by convention (scripts/agent-registry-guard.sh A1 pins
# it to the filename). Anything else is not a Sparkle agent, and a tab or newline in
# it would let one dispatch write a second, made-up record.
case "$AGENT" in *[!a-z0-9-]*) exit 0 ;; esac

# The three sources, in WHICH SLUG's order. Each prints a slug or nothing.
line_slug() {
  printf '%s\n' "$HOOK_PROMPT" | tr -d '\r' \
    | sed -nE 's/^[[:blank:]]*slug:[[:blank:]]*([a-z0-9][a-z0-9-]*)[[:blank:]]*$/\1/p' | head -1
}
# The task-branch prefixes come from scripts/lib/task-branch.sh, the one reader of the set. If
# it cannot read them, sources 2 and 3 find no branch: the record then has no slug, and C6
# fails closed on it.
# shellcheck source=../scripts/lib/task-branch.sh
. "$(dirname "$0")/../scripts/lib/task-branch.sh"
tb_load 2>/dev/null
branch_slug() {
  local branch
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  [ -n "$branch" ] && tb_slug_of "$branch" 2>/dev/null | tr -d '\n'
}
loose_slug() {
  local alt s
  alt=$(printf '%s' "$TB_TYPES" | tr '\n' '|')
  [ -n "$alt" ] || alt='slug:'   # no prefixes read: only the `slug:` form can match
  s=$(printf '%s\n' "$HOOK_PROMPT" \
    | sed -nE 's/.*(^|[^A-Za-z0-9_-])(slug:[[:space:]]*|('"$alt"')\/)([a-z0-9][a-z0-9-]*).*/\4/p' \
    | head -1)
  case "$s" in sparkle-admin|sparkle-init|sparkle-learning) ;; *) printf '%s' "$s" ;; esac
}

slug=$(line_slug)
[ -n "$slug" ] || slug=$(branch_slug)
[ -n "$slug" ] || slug=$(loose_slug)

session="$HOOK_SESSION"
case "$session" in *[!A-Za-z0-9_-]*) session="" ;; esac

# shellcheck source=../scripts/lib/lens-block.sh
lenses=$(. "$(dirname "$0")/../scripts/lib/lens-block.sh" 2>/dev/null && printf '%s\n' "$HOOK_PROMPT" | lens_record)
# shellcheck source=../scripts/lib/rules-block.sh
rules=$(. "$(dirname "$0")/../scripts/lib/rules-block.sh" 2>/dev/null && printf '%s\n' "$HOOK_PROMPT" | rules_record)

# keep_report -- file the standards report (THE STANDARDS REPORT, above); prints the agentId
# when one was kept.
keep_report() {
  local rid="$HOOK_RESP_AGENT_ID" pend dest
  [ "$AGENT" = "$REPORTED_AGENT" ] && [ -n "$slug" ] && safe_id "$rid" || return 0
  pend="$REPORTS/.pending/$rid.md" dest="$REPORTS/$slug/$rid.md"
  if [ -f "$pend" ]; then
    mkdir -p "$REPORTS/$slug" 2>/dev/null && mv -f "$pend" "$dest" 2>/dev/null && printf '%s' "$rid"
  elif [ -n "$HOOK_RESP_TEXT" ]; then
    mkdir -p "$REPORTS/$slug" 2>/dev/null && printf '%s\n' "$HOOK_RESP_TEXT" > "$dest" 2>/dev/null && printf '%s' "$rid"
  fi
}
report=$(keep_report)

{ printf '%s\t%s\t%s\t%s' "$(date +%s)" "$AGENT" "$slug" "$session"
  [ -z "$lenses" ] || printf '\tlenses=%s' "$lenses"
  [ -z "$report" ] || printf '\treport=%s' "$report"
  [ -z "$rules" ] || printf '\trules=%s' "$rules"
  printf '\n'; } >> "$common/sparkle-dispatches.log" 2>/dev/null
exit 0
