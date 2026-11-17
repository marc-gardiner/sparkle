#!/bin/bash
# PostToolUse and SubagentStop hook: record every subagent dispatch that ran to the end
# (ROADMAP.md Phase 96).
#
# One line per dispatch, `<epoch> TAB <agent> TAB <slug> TAB <session>`, appended to
# <git common dir>/sparkle-dispatches.log, plus a field `lenses=...` when the prompt carried
# lens blocks (WHICH LENSES, below), a field `report=<agentId>` when it kept the standards
# agent's report (THE STANDARDS REPORT, below), and a field `rules=...` when it carried a rules
# block (WHICH RULES, below). Read them by their key, not position. scripts/commit-guard.sh's workers-dispatched reads it, so
# "the TDD agent ran" is something a hook saw, not something the model claims. The
# first live --full run (2026-10-28) had the build orchestrator do the TDD,
# verify, standards and adversarial steps itself and write a record saying they ran,
# down to invented timestamps. A record the model writes cannot prove the model did
# the work; this hook sees the dispatch, so it can.
#
# WHEN A LINE IS WRITTEN: when the agent has finished, never when it only started. The Agent
# call's PostToolUse fires only after the call succeeds, so a blocked or failed dispatch is
# never recorded, and it fires for calls made inside subagents too
# (https://code.claude.com/docs/en/hooks#hook-lifecycle, #hook-locations). What "succeeds"
# means depends on how the agent ran (https://code.claude.com/docs/en/hooks#posttooluse-input,
# the Agent tool_response table: `status` is "`completed` for foreground subagents,
# `async_launched` for background subagents"):
#   - foreground (`completed`, or no status from an older host): the call returned when the
#     agent finished, so the line is written then, as it always was;
#   - background (`async_launched`, or any other status): "a background launch returns
#     immediately", so the agent has only started. The line it would get is parked at
#     <git common dir>/sparkle-launches/<agentId>.launch, and written when SubagentStop fires
#     for that agent id ("Runs when a Claude Code subagent has finished responding",
#     https://code.claude.com/docs/en/hooks#subagentstop). Its time is the finish time.
# Background is the normal case: "With nothing configured, a subagent that Claude spawns from
# your main conversation starts in the background"
# (https://code.claude.com/docs/en/sub-agents#run-subagents-in-foreground-or-background).
# A probe on Claude Code 2.1.325 (2026-11-14) showed SubagentStop's `agent_id` is the launch's
# `agentId` character for character, that it fires in the main session after the launch, and
# that a background agent stopped with TaskStop gets no SubagentStop. So a launched agent that
# never finished leaves no line, and commit-guard's workers-dispatched refuses it as it refuses one never dispatched. A launch
# with no agentId cannot be tied to its finish and is not recorded at all.
# Either hook can run first: a very quick agent can finish before its launch's hook runs. Each
# writes its own marker (`.launch`, or `.stop` for a finish) and then tries to claim the pair by
# renaming the `.launch` file; a rename succeeds once, so the line is written once. In the
# foreground, SubagentStop fires before the Agent call's PostToolUse; that call writes the
# line and removes the `.stop` marker. A SubagentStop whose agent type is not the launch's
# writes nothing. Before ROADMAP.md Phase 97 the record was kept by a PreToolUse hook (since
# removed), which logged the dispatch before it ran.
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
# the other task: this build's workers-dispatched fails, or the other task's passes for work it did
# not get. The line-anchored prompt line names the item the dispatcher meant.
#
# This opens no new forgery path. The prompt line is written by a model, but so is the
# loose fallback that has always run when the cwd is off a task branch; and the agent
# still has to actually run to the end for its line to be written at all.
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
# WHICH LENSES (docs/quality-programme-design.md § The lenses are pasted). The standards dispatch carries the
# output of `scripts/quality-lenses.sh --inject`: one `=== LENS <id> sha256:<hash> ===` block
# per lens. This hook re-hashes the text each block actually carried (scripts/lib/lens-block.sh)
# and records `<id>:<hash>:ok`, or `:altered` when it is not the hash the header declares,
# comma-separated. commit-guard's lenses-delivered compares those hashes with the lens files, so "the agent was given the
# lens" is something this hook saw in the prompt that was sent, not the agent's word.
#
# THE STANDARDS REPORT (docs/quality-programme-design.md § The standards report is kept). The standards agent's report is
# kept on disk, so a script can compare its findings with its own `Lens results:` line (the
# check is ROADMAP.md Phase 87 Wave 3a's second part; this hook only keeps the report). Only
# build-standards-agent's report is kept. It arrives one of three ways
# (https://code.claude.com/docs/en/hooks#posttooluse-input, the Agent tool_response table, and
# #subagentstop-input):
#   - in auto mode, through SubagentHandback: the report is that call's tool_input.message. The
#     hook also runs on SubagentHandback's PostToolUse, which fires inside the subagent, before
#     it stops, with the subagent's agent_id and agent_type. It parks the message at
#     sparkle-reports/.pending/<agent_id>.md;
#   - on SubagentStop, as last_assistant_message ("the text content of the subagent's final
#     response"), when no hand-back was parked: it is parked the same way. With a hand-back that
#     field is the closing text, not the report, so a parked hand-back is never replaced;
#   - in a foreground Agent call's tool_response.content, the subagent's final text blocks.
# When the line is written (WHEN A LINE IS WRITTEN), a parked message whose name is the agentId
# is moved to sparkle-reports/<slug>/<agentId>.md; with none, the content's text is written
# there. The log line gains `report=<agentId>`. agent_id and agentId are taken to name the same run: the
# docs' SubagentStop example pairs agent_id def456 with subagents/agent-def456.jsonl, and the
# subagent transcripts are named agent-<agentId>.jsonl. A dispatch with no slug, no agentId,
# or nothing to keep gets no report and no field. An id with anything but letters, digits,
# `-` or `_` is refused, since it becomes a file name.
#
# WHAT THE STANDARDS AGENT READ. A PASS on files the agent never opened is weak evidence (run log
# item 21: it read 2 of 9 changed files and passed). SubagentStop's payload carries
# `agent_transcript_path`; the docs say "`agent_transcript_path` is the subagent's own transcript
# stored in a nested `subagents/` folder" (https://code.claude.com/docs/en/hooks#subagentstop).
# The docs give no entry format; a probe on Claude Code 2.1.325 (2026-11-14) showed a JSON line per
# message, each tool call a `tool_use` block named `Read` with `input.file_path`, and its result a
# `tool_result` block in the next user line, complete at the moment the hook runs. When the
# standards agent stops, scripts/lib/lens-block.sh reads_from_transcript lists the files it opened
# with Read, and the list is parked at sparkle-reports/.pending/<agent_id>.reads and filed beside
# the report as sparkle-reports/<slug>/<agentId>.reads (an empty file means the transcript was read
# and held no Read). scripts/standards-report-check.sh's reads check compares it with the phase's files. No
# transcript path, a name that is not agent-<agent_id>.jsonl, or a transcript that cannot be read
# writes no list, and that check fails closed on a missing one.
#
# WHICH RULES (ROADMAP.md Phase 56, item 56a). A dispatch can carry the output of
# `scripts/agent-rules-select.sh --inject`: one `=== RULES <n> ===` block holding a
# `=== RULE <rule> sha256:<hash> ===` block per agent rule. This hook re-hashes the text each
# rule block carried (scripts/lib/rules-block.sh) and records `<rule>:<hash>:ok`, or `:altered`,
# comma-separated, in a last field `rules=...`; `rules=none` when the block held no rule, so a
# dispatch handed no rules differs from one handed no block. The lens and report fields are
# written exactly as before; a line with no rules block has no rules field. scripts/commit-guard.sh
# commit-guard's rules-delivered reads the field (docs/quality-programme-design.md § The rules a dispatch carried).
#
# It never blocks. Failing to write is silent on purpose: this is evidence-gathering,
# and a hook that blocks real work because a log was unwritable would be disabled.
# commit-guard's workers-dispatched is the side that fails closed when the record is missing.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input

REPORTED_AGENT=build-standards-agent

# safe_id <id> -- 0 when <id> can be a file name: letters, digits, `-` and `_` only.
safe_id() { case "$1" in ""|*[!A-Za-z0-9_-]*) return 1 ;; esac; return 0; }

if [ "$HOOK_EVENT" != SubagentStop ]; then
  case "$HOOK_TOOL" in
    # `Agent` is the subagent tool's current name; `Task` stays for a host still on
    # the old one (https://code.claude.com/docs/en/hooks#pretooluse).
    Task|Agent) ;;
    SubagentHandback) ;;
    *) exit 0 ;;
  esac
fi

cwd="${HOOK_CWD:-.}"
common=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null) || exit 0
case "$common" in /*|[A-Za-z]:*) ;; *) common="$cwd/$common" ;; esac
REPORTS="$common/sparkle-reports"
LAUNCHES="$common/sparkle-launches"

# keep_report -- file the standards report (THE STANDARDS REPORT, above) for $AGENT, $slug and
# the run id $rid; prints the agentId when one was kept.
keep_report() {
  local pend dest
  [ "$AGENT" = "$REPORTED_AGENT" ] && [ -n "$slug" ] && safe_id "$rid" || return 0
  pend="$REPORTS/.pending/$rid.md" dest="$REPORTS/$slug/$rid.md"
  mkdir -p "$REPORTS/$slug" 2>/dev/null || return 0
  # What the agent read (WHAT THE STANDARDS AGENT READ), filed beside the report.
  [ ! -f "$REPORTS/.pending/$rid.reads" ] || mv -f "$REPORTS/.pending/$rid.reads" "$REPORTS/$slug/$rid.reads" 2>/dev/null
  if [ -f "$pend" ]; then
    mv -f "$pend" "$dest" 2>/dev/null && printf '%s' "$rid"
  elif [ -n "$HOOK_RESP_TEXT" ]; then
    printf '%s\n' "$HOOK_RESP_TEXT" > "$dest" 2>/dev/null && printf '%s' "$rid"
  fi
}

# write_line -- the log line for $AGENT, $slug, $session, $lenses and $rules, filing the report.
write_line() {
  local report
  report=$(keep_report)
  { printf '%s\t%s\t%s\t%s' "$(date +%s)" "$AGENT" "$slug" "$session"
    [ -z "$lenses" ] || printf '\tlenses=%s' "$lenses"
    [ -z "$report" ] || printf '\treport=%s' "$report"
    [ -z "$rules" ] || printf '\trules=%s' "$rules"
    printf '\n'; } >> "$common/sparkle-dispatches.log" 2>/dev/null
}

# finish_launch <id> -- when both the launch and the finish of run <id> are on record, claim the
# pair (a rename, which succeeds once) and write the launch's line (WHEN A LINE IS WRITTEN).
finish_launch() {
  local id="$1" claim stopped
  [ -f "$LAUNCHES/$id.stop" ] || return 0
  claim="$LAUNCHES/$id.claimed.$$"
  mv "$LAUNCHES/$id.launch" "$claim" 2>/dev/null || return 0
  { IFS= read -r AGENT; IFS= read -r slug; IFS= read -r session; IFS= read -r lenses; IFS= read -r rules; } < "$claim"
  stopped=$(head -n 1 "$LAUNCHES/$id.stop" 2>/dev/null)
  rm -f "${claim:?}" "${LAUNCHES:?}/${id:?}.stop" 2>/dev/null
  [ -n "$AGENT" ] && [ "$stopped" = "$AGENT" ] || return 0
  rid="$id" HOOK_RESP_TEXT=""
  write_line
}

# A finish: park the standards report it carries, mark the run finished, and write its line
# when its launch is parked.
if [ "$HOOK_EVENT" = SubagentStop ]; then
  AGENT="${HOOK_AGENT_TYPE#sparkle:}"
  case "$AGENT" in ""|*[!a-z0-9-]*) exit 0 ;; esac
  safe_id "$HOOK_AGENT_ID" || exit 0
  if [ "$AGENT" = "$REPORTED_AGENT" ] && [ -n "$HOOK_LAST_MESSAGE" ] && [ ! -f "$REPORTS/.pending/$HOOK_AGENT_ID.md" ]; then
    mkdir -p "$REPORTS/.pending" 2>/dev/null &&
      printf '%s\n' "$HOOK_LAST_MESSAGE" > "$REPORTS/.pending/$HOOK_AGENT_ID.md" 2>/dev/null
  fi
  if [ "$AGENT" = "$REPORTED_AGENT" ] && [ "${HOOK_AGENT_TRANSCRIPT##*[/\\]}" = "agent-$HOOK_AGENT_ID.jsonl" ]; then
    # shellcheck source=../scripts/lib/lens-block.sh
    . "$(dirname "$0")/../scripts/lib/lens-block.sh" 2>/dev/null
    tpath="$HOOK_AGENT_TRANSCRIPT"
    [ -r "$tpath" ] || tpath=$(cygpath -u "$tpath" 2>/dev/null) || tpath=""
    if mkdir -p "$REPORTS/.pending" 2>/dev/null &&
       reads_from_transcript "$tpath" > "$REPORTS/.pending/$HOOK_AGENT_ID.reads.tmp.$$" 2>/dev/null; then
      mv -f "$REPORTS/.pending/$HOOK_AGENT_ID.reads.tmp.$$" "$REPORTS/.pending/$HOOK_AGENT_ID.reads" 2>/dev/null
    fi
    rm -f "$REPORTS/.pending/$HOOK_AGENT_ID.reads.tmp.$$" 2>/dev/null
  fi
  mkdir -p "$LAUNCHES" 2>/dev/null && printf '%s\n' "$AGENT" > "$LAUNCHES/$HOOK_AGENT_ID.stop" 2>/dev/null
  finish_launch "$HOOK_AGENT_ID"
  exit 0
fi

# A hand-back is parked for the line its run gets (above, or below); it is not a dispatch, so it
# writes no log line of its own.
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
# An agent name is [a-z0-9-] by convention (scripts/agent-registry-guard.sh's agent-frontmatter check pins
# it to the filename). Anything else is not a Sparkle agent, and a tab or newline in
# it would let one dispatch write a second, made-up record.
case "$AGENT" in *[!a-z0-9-]*) exit 0 ;; esac

# The three sources, in WHICH SLUG's order. Each prints a slug or nothing.
line_slug() {
  printf '%s\n' "$HOOK_PROMPT" | tr -d '\r' \
    | sed -nE 's/^[[:blank:]]*slug:[[:blank:]]*([a-z0-9][a-z0-9-]*)[[:blank:]]*$/\1/p' | head -1
}
# The task-branch prefixes come from scripts/lib/task-branch.sh, the one reader of the set. If
# it cannot read them, sources 2 and 3 find no branch: the record then has no slug, and workers-dispatched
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
  printf '%s' "$s"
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

rid="$HOOK_RESP_AGENT_ID"
case "$HOOK_RESP_STATUS" in
  ""|completed)
    write_line
    safe_id "$rid" && rm -f "${LAUNCHES:?}/${rid:?}.stop" 2>/dev/null ;;
  *)
    # Launched, not finished: park the line for its SubagentStop (WHEN A LINE IS WRITTEN).
    safe_id "$rid" || exit 0
    mkdir -p "$LAUNCHES" 2>/dev/null || exit 0
    printf '%s\n' "$AGENT" "$slug" "$session" "$lenses" "$rules" > "$LAUNCHES/$rid.tmp.$$" 2>/dev/null &&
      mv -f "$LAUNCHES/$rid.tmp.$$" "$LAUNCHES/$rid.launch" 2>/dev/null
    finish_launch "$rid" ;;
esac
exit 0
