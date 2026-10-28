#!/bin/bash
# PreToolUse backstop for the workflow graph's transition check
# (ROADMAP.md Phase 6, ${CLAUDE_PLUGIN_ROOT}/docs/workflow-graph-design.md §3d).
#
# Enforcement is two layers, and neither substitutes for the other:
#
#   PRIMARY   scripts/provenance-validator.sh --can-enter. A node cannot be
#             entered unless the itinerary permits it next, so writing the
#             provenance entry IS the gate. That catches DEVIATION.
#   BACKSTOP  this hook. The transition check only fires when something
#             honours the transition. This catches the BYPASS -- a commit, a
#             Sparkle write, or an agent dispatch that no node authorised.
#
# WHAT IT ENFORCES. Two checks, and they are scoped to different tools.
#
#   1. THE LEDGER DOES NOT VALIDATE -- on every watched tool. You may not record
#      more work on a ledger that is already evidence of an illegal run.
#   2. NO NODE IS OPEN (entered, not completed) -- on `.sparkle/` writes and
#      agent dispatches ONLY, never on `git commit`. This is the design's bypass
#      signal: nothing authorised this action. The one exemption is a write to
#      the item's OWN task file (`.sparkle/tasks/<slug>.md`) -- see below.
#
# WHY THE TASK FILE IS EXEMPT FROM CHECK 2 (ROADMAP.md Phase 95). That file holds the
# ledger, and opening a node IS a write to it. With check 2 applied to it, no
# command could ever open the first node of an invocation: the previous command
# closed its node, so nothing is open, so the write that would open the next one
# was refused. (On Windows the file path arrives with backslashes and used to slip
# past the `*/.sparkle/*` match, which is the only reason this seemed to work there.)
# Check 1 still applies to that write, so a ledger that does not validate still
# blocks it. What this gives up is the guard noticing a task-file edit that is not
# a ledger entry, made with nothing open; that edit changes no code and no other
# Sparkle file, and an illegal ledger entry is caught by check 1 on the next call
# exactly as it is when a node is open. Every OTHER `.sparkle/` path and every
# agent dispatch still needs an open node.
#
# Check 2 was deliberately absent at Stage 1 rather than shipped inert. Stage 1
# modelled the graph without rewiring the commands to enter nodes -- only
# /sparkle:plan touched the ledger, to write the itinerary -- so "no node is
# open" was true almost always and enforcing it blocked ordinary work on every
# graph-tracked branch. Stage 2 (ROADMAP.md Phase 7) routes every command
# through the `entry.*` lane and makes each open the lifecycle node it performs,
# so an open node is now the normal state during any Sparkle command.
#
# WHY `git commit` IS EXCLUDED FROM CHECK 2, WHICH IS NOT AN OVERSIGHT.
# PreToolUse fires BEFORE the tool runs, and that timing is what makes the check
# decidable on writes and undecidable on commits:
#
#   Write/Edit that CLOSES a node -- at hook time the file on disk still shows
#   the node open. Permitted, correctly.
#   Task dispatch -- always happens inside a node that is doing the work.
#   Permitted, correctly.
#   `git commit` of that same closure -- by then the node is closed and the
#   command is handing off to the next one, so NOTHING is open. Every command
#   ends this way (build closes build.build, archive closes land.pr), so check 2
#   on commits would fire on the last commit of every phase of every task.
#
# There is no way to tell that hand-off commit from a genuine bypass by reading
# the file, because they leave the same file. Enforcing it anyway would be the
# fires-constantly-so-it-gets-disabled failure the design warns about, and a
# disabled hook takes the checks that DO work down with it. So commits keep
# check 1, which is always meaningful, and check 2 lands on the two tools where
# it cannot false-positive. See ROADMAP.md Phase 7 and design §9c.
#
# NOTE ON REACH. This is a PreToolUse hook: it fires on the agent's tool calls,
# not on a human typing `git commit` in a terminal. It never stands between a
# person and their own repository.
#
# SCOPE, and why it stops where it does. High-signal tools only. A hook that
# inspected every Read would fire constantly, add latency to the hottest path,
# and train people to disable it -- which costs more than it catches (the same
# caution stated in hooks/hooks.json, ROADMAP.md Phase 6, and design §3d).
#
#   Bash        only `git commit`
#   Write/Edit  only paths under .sparkle/
#   Task        only agents the GRAPH itself attributes to a node
#
# That last line is the one worth reading twice. The `ops` lane's nodes carry no
# provenance, so /sparkle:c4 and /sparkle:doctor legitimately dispatch agents
# with no node open. Blocking
# those would be a false positive on the hottest path -- the exact failure the
# design warns about. So a Task dispatch is judged ONLY when the graph names
# that agent in a node's `agent:` field. Coverage grows on its own as later
# stages add `agent:` declarations; there is no second list to maintain.
#
# Claude Code PreToolUse contract: stdin carries tool_name and tool_input; exit
# 2 blocks the call regardless of any JSON printed. Hooks also fire for tool
# calls made INSIDE subagents -- "When a subagent calls a tool, tool events
# such as PreToolUse and PostToolUse fire the same configured hooks as in the
# main conversation" -- which is what makes this backstop worth having at all,
# and was verified before it was relied upon (ROADMAP.md Phase 6 required it).
# https://code.claude.com/docs/en/hooks
#
# There is deliberately NO override -- same convention as scripts/commit-guard.sh.

set -o pipefail

# No jq, no judgement. Matching hooks/protected-branch-guard.sh: a hook that
# cannot read its input must not block the hottest path on a guess.
command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input
TOOL="$HOOK_TOOL"

# --- fast path: is this even one of the three watched shapes? --------------
case "$TOOL" in
  Bash)
    CMD="$HOOK_COMMAND"
    printf '%s' "$CMD" | grep -qE "(^|[;&|]|[[:space:]])${HOOK_GIT_TOKENS}commit([[:space:]]|\$)" || exit 0
    ACTION="a commit"
    NEEDS_OPEN_NODE=0        # see "WHY git commit IS EXCLUDED FROM CHECK 2"
    ;;
  Write|Edit|MultiEdit|NotebookEdit)
    FP="$HOOK_FILE_PATH"
    case "$FP" in
      */.sparkle/*|.sparkle/*) ACTION="a write to $FP"; NEEDS_OPEN_NODE=1 ;;
      *) exit 0 ;;
    esac
    ;;
  # `Agent` is the subagent tool's current name -- the hooks reference lists it
  # among PreToolUse's matchable tools and has no `Task` tool
  # (https://code.claude.com/docs/en/hooks#pretooluse). Watching `Task` alone
  # meant every graph-attributed dispatch went unjudged (bug hunt 2026-09-27).
  # `Task` stays for a host still on the old name.
  Task|Agent)
    AGENT="${HOOK_SUBAGENT#sparkle:}"
    [ -n "$AGENT" ] || exit 0
    # AGENT is interpolated into a grep pattern below. An agent name is
    # [a-z0-9-] by convention (scripts/agent-registry-guard.sh A1 pins it to the
    # filename), so anything else is not a name the graph can be attributing to
    # a node -- and letting a regex metacharacter through would make the pattern
    # match agents it should not, which fails OPEN.
    case "$AGENT" in *[!a-z0-9-]*) exit 0 ;; esac
    ACTION="dispatching $AGENT"
    NEEDS_OPEN_NODE=1
    ;;
  *) exit 0 ;;
esac

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || exit 0
PV="$HERE/../scripts/provenance-validator.sh"
GRAPH="$HERE/../graph/workflow-graph.yaml"
[ -f "$PV" ] && [ -f "$GRAPH" ] || exit 0

# judge <dir> -- both checks against the work item checked out at <dir>.
judge() {
  local dir="$1" branch slug root task_file pv_out

  # --- is this a graph-tracked work item at all? ---------------------------
  git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  branch=$(git -C "$dir" branch --show-current 2>/dev/null) || return 0
  case "$branch" in
    feature/*|task/*) slug="${branch#*/}" ;;
    *) return 0 ;;
  esac

  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
  task_file="$root/.sparkle/tasks/$slug.md"
  [ -f "$task_file" ] || return 0
  grep -q '^## Workflow Provenance' "$task_file" || return 0

  # For a dispatch, judge only agents the graph itself attributes to a node.
  if [ "$TOOL" = "Task" ] || [ "$TOOL" = "Agent" ]; then
    grep -q "^    agent: $AGENT\$" "$GRAPH" || return 0
  fi

  # --- the checks ----------------------------------------------------------
  if ! pv_out=$(bash "$PV" "$task_file" --graph "$GRAPH" 2>&1); then
    {
      echo "workflow-transition-guard: blocked $ACTION on $slug -- its workflow ledger does not validate."
      printf '%s\n' "$pv_out"
      echo
      echo "The ledger is the evidence that this run was legal. Fix it before recording more work:"
      echo "  bash \${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh .sparkle/tasks/$slug.md"
    } >&2
    exit 2
  fi

  [ "$NEEDS_OPEN_NODE" = "1" ] || return 0

  # The item's own task file is the ledger: see "WHY THE TASK FILE IS EXEMPT".
  case "${FP:-}" in
    ".sparkle/tasks/$slug.md"|*"/.sparkle/tasks/$slug.md") return 0 ;;
  esac

  # An OPEN node is what authorises work. The validator already told us: its PASS
  # line reads "in flight at <node>" when the last entry has `entered` and no
  # `completed`, and says something else in every other case. Reusing that string
  # rather than re-parsing the ledger keeps one parser in play -- a second reader
  # of the same file is a second thing that can disagree with it.
  case "$pv_out" in
    *"in flight at "*) return 0 ;;
  esac

  {
    echo "workflow-transition-guard: blocked $ACTION on $slug -- no workflow node is open, so nothing authorised it."
    printf '%s\n' "$pv_out"
    echo
    echo "Every /sparkle:* command opens the node it performs before doing work like this."
    echo "Where the item is, and what comes next:"
    echo "  bash \${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh .sparkle/tasks/$slug.md"
    echo
    echo "Then run the command it names. If you are deliberately working off-graph,"
    echo "the work does not belong on this branch."
  } >&2
  exit 2
}

# --- the dispatch record -----------------------------------------------------
# Every allowed Sparkle agent dispatch appends one line to a log this hook
# writes -- not the ledger edits the model makes: `<epoch> TAB <agent> TAB <slug>`. scripts/commit-guard.sh C6 reads it, so
# "the TDD agent ran" becomes something a hook saw, not something the ledger
# claims. The first live --full run (E1a, 2026-10-28) had the build orchestrator do
# the TDD, verify, standards and adversarial steps itself and write a ledger that
# said they ran, down to invented timestamps. A ledger the model writes cannot
# prove the model did the work; this hook sees the dispatch, so it can.
#
# WHERE. <git common dir>/sparkle-dispatches.log -- inside .git, so it is never
# committed or diffed, and shared by every worktree of the repo. Nested workers
# do not always inherit the orchestrator's worktree cwd, which is why the log is
# keyed to the common dir and not to a worktree.
#
# WHICH SLUG. The cwd's branch when it is feature/* or task/*; otherwise the
# slug the dispatch prompt names (`slug: <slug>`, or a feature/ or task/ branch
# name). A dispatch that names neither is recorded with no slug and counts for
# nothing -- an unattributed record must not satisfy anyone's check.
#
# Failing to write is silent on purpose: this is evidence-gathering, and a hook
# that blocks real work because a log was unwritable would be disabled.
record_dispatch() {
  local cwd="${HOOK_CWD:-.}" common branch slug

  common=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null) || return 0
  case "$common" in /*|[A-Za-z]:*) ;; *) common="$cwd/$common" ;; esac

  slug=""
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  case "$branch" in feature/*|task/*) slug="${branch#*/}" ;; esac
  if [ -z "$slug" ]; then
    slug=$(printf '%s\n' "$HOOK_PROMPT" \
      | sed -nE 's/.*(^|[^A-Za-z0-9_-])(slug:[[:space:]]*|feature\/|task\/)([a-z0-9][a-z0-9-]*).*/\3/p' \
      | head -1)
  fi

  printf '%s\t%s\t%s\n' "$(date +%s)" "$AGENT" "$slug" >> "$common/sparkle-dispatches.log" 2>/dev/null
  return 0
}

# --- which repo is this acting on? -----------------------------------------
# A commit: each `git ... commit` segment of the command, in the directory it
# runs in -- its own `-C`, after any preceding `cd` (lib/hook-common.sh).
# Sparkle commits from a worktree while the session sits in the main repo on a
# protected branch, so reading the hook's own cwd turned the backstop off for
# exactly the commits it exists to watch (bug hunt 2026-08-28, BUG-23); a
# `cd <worktree> && git commit` did the same thing a second way (2026-09-27).
#
# A write: the repository that holds the FILE, not the session's cwd. A task
# file under a worktree's .sparkle/ written while the session sits in the main
# checkout was judged against the main checkout's branch -- not feature/* or
# task/*, so it was waved through unjudged (bug hunt 2026-09-27). The nearest
# existing ancestor, because a write may create the directory it lands in.
case "$TOOL" in
  Bash)
    commit_judge() { judge "$2"; }
    hook_each_git_segment commit commit_judge
    ;;
  Write|Edit|MultiEdit|NotebookEdit)
    dir=$(dirname "$FP")
    case "$dir" in /*|[A-Za-z]:[\\/]*) ;; *) dir="${HOOK_CWD:-.}/$dir" ;; esac
    while [ ! -d "$dir" ] && [ "$dir" != "/" ] && [ "$dir" != "." ]; do dir=$(dirname "$dir"); done
    judge "$dir"
    ;;
  *)
    judge "${HOOK_CWD:-.}"
    # judge exits 2 on a refusal, so reaching here means the dispatch is allowed.
    record_dispatch
    ;;
esac
exit 0
