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
#             memory write, or an agent dispatch that no node authorised.
#
# WHAT IT ENFORCES. Two checks, and they are scoped to different tools.
#
#   1. THE LEDGER DOES NOT VALIDATE -- on every watched tool. You may not record
#      more work on a ledger that is already evidence of an illegal run.
#   2. NO NODE IS OPEN (entered, not completed) -- on `.sparkle/` writes and
#      agent dispatches ONLY, never on `git commit`. This is the design's bypass
#      signal: nothing authorised this action.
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

HOOK_INPUT=$(cat)

# No jq, no judgement. Matching hooks/protected-branch-guard.sh: a hook that
# cannot read its input must not block the hottest path on a guess.
command -v jq >/dev/null 2>&1 || exit 0

TOOL=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_name // empty' 2>/dev/null)

# --- fast path: is this even one of the three watched shapes? --------------
case "$TOOL" in
  Bash)
    CMD=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)
    printf '%s' "$CMD" | grep -qE '(^|[;&|]|[[:space:]])git[[:space:]]+([-a-zA-Z0-9=_/.]+[[:space:]]+)*commit([[:space:]]|$)' || exit 0
    ACTION="a commit"
    NEEDS_OPEN_NODE=0        # see "WHY git commit IS EXCLUDED FROM CHECK 2"
    ;;
  Write|Edit|MultiEdit|NotebookEdit)
    FP=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
    case "$FP" in
      */.sparkle/*|.sparkle/*) ACTION="a write to $FP"; NEEDS_OPEN_NODE=1 ;;
      *) exit 0 ;;
    esac
    ;;
  Task)
    AGENT=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.subagent_type // empty' 2>/dev/null)
    AGENT="${AGENT#sparkle:}"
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

# --- which repo is this acting on? -----------------------------------------
# An explicit `git -C <dir>` names it; otherwise the payload's cwd; otherwise
# here. Both sibling hooks in this directory already resolve it this way
# (protected-branch-guard.sh, secrets-scan-guard.sh) -- this one did not, and
# read the branch from the HOOK's own cwd instead. Sparkle commits from a
# worktree with `git -C "$WT" commit` (build-orchestrator-agent Step 11)
# while the session sits in the main repo on a protected branch, so the
# feature/|task/ test below failed and the backstop was off for exactly the
# commits it exists to watch (bug hunt 2026-08-28, BUG-23).
TARGET_DIR=""
if [ "$TOOL" = "Bash" ]; then
  TARGET_DIR=$(printf '%s' "$CMD" | grep -oE -- '-C[[:space:]]+("[^"]+"|[^[:space:]]+)' | head -1 | sed -E 's/^-C[[:space:]]+//; s/^"(.*)"$/\1/')
fi
[ -z "$TARGET_DIR" ] && TARGET_DIR=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$TARGET_DIR" ] && TARGET_DIR="."

# --- is this a graph-tracked work item at all? -----------------------------
git -C "$TARGET_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
BRANCH=$(git -C "$TARGET_DIR" branch --show-current 2>/dev/null) || exit 0
case "$BRANCH" in
  feature/*|task/*) SLUG="${BRANCH#*/}" ;;
  *) exit 0 ;;
esac

ROOT=$(git -C "$TARGET_DIR" rev-parse --show-toplevel 2>/dev/null) || exit 0
TASK_FILE="$ROOT/.sparkle/tasks/$SLUG.md"
[ -f "$TASK_FILE" ] || exit 0
grep -q '^## Workflow Provenance' "$TASK_FILE" || exit 0

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || exit 0
PV="$HERE/../scripts/provenance-validator.sh"
GRAPH="$HERE/../graph/workflow-graph.yaml"
[ -f "$PV" ] && [ -f "$GRAPH" ] || exit 0

# For a Task dispatch, judge only agents the graph itself attributes to a node.
if [ "$TOOL" = "Task" ]; then
  grep -q "^    agent: $AGENT\$" "$GRAPH" || exit 0
fi

# --- the checks ------------------------------------------------------------
if ! PV_OUT=$(bash "$PV" "$TASK_FILE" --graph "$GRAPH" 2>&1); then
  {
    echo "workflow-transition-guard: blocked $ACTION on $SLUG -- its workflow ledger does not validate."
    printf '%s\n' "$PV_OUT"
    echo
    echo "The ledger is the evidence that this run was legal. Fix it before recording more work:"
    echo "  bash \${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh .sparkle/tasks/$SLUG.md"
  } >&2
  exit 2
fi

[ "$NEEDS_OPEN_NODE" = "1" ] || exit 0

# An OPEN node is what authorises work. The validator already told us: its PASS
# line reads "in flight at <node>" when the last entry has `entered` and no
# `completed`, and says something else in every other case. Reusing that string
# rather than re-parsing the ledger keeps one parser in play -- a second reader
# of the same file is a second thing that can disagree with it.
case "$PV_OUT" in
  *"in flight at "*) exit 0 ;;
esac

{
  echo "workflow-transition-guard: blocked $ACTION on $SLUG -- no workflow node is open, so nothing authorised it."
  printf '%s\n' "$PV_OUT"
  echo
  echo "Every /sparkle:* command opens the node it performs before doing work like this."
  echo "Where the item is, and what comes next:"
  echo "  bash \${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh .sparkle/tasks/$SLUG.md"
  echo
  echo "Then run the command it names. If you are deliberately working off-graph,"
  echo "the work does not belong on this branch."
} >&2
exit 2
