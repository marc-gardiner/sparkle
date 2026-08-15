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
# WHAT IT ENFORCES AT STAGE 1, AND WHY THAT IS LESS THAN THE DESIGN DESCRIBES.
# The design's bypass signal is "no node is OPEN (entered, not completed), so
# nothing authorised this action." That signal is correct and it is NOT enforced
# here yet, because Stage 1 models the graph but does not rewire the commands to
# enter nodes -- only /sparkle:plan touches the ledger, to write the itinerary.
# With nothing opening nodes, "no node is open" is true almost always, and this
# hook would block ordinary commits on every graph-tracked branch. That is the
# fires-constantly-so-it-gets-disabled failure the design explicitly warns
# about, and a disabled hook takes the checks that DO work down with it.
#
# So at Stage 1 it blocks one thing, which is always meaningful and cannot
# false-positive: a work item whose ledger does not validate. You may not record
# more work on a ledger that is already evidence of an illegal run. The
# open-node enforcement lands with the stage that makes commands enter nodes
# (ROADMAP.md Phase 7), and the code for it is deliberately absent until then
# rather than shipped inert.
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
# That last line is the one worth reading twice. Stage 1 models the lifecycle
# spine only; the `map` and `ops` lanes are empty, so /sparkle:c4 and
# /sparkle:doctor legitimately dispatch agents with no node open. Blocking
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
    ;;
  Write|Edit|MultiEdit|NotebookEdit)
    FP=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
    case "$FP" in
      */.sparkle/*|.sparkle/*) ACTION="a write to $FP" ;;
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
    ;;
  *) exit 0 ;;
esac

# --- is this a graph-tracked work item at all? -----------------------------
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
BRANCH=$(git branch --show-current 2>/dev/null) || exit 0
case "$BRANCH" in
  feature/*|task/*) SLUG="${BRANCH#*/}" ;;
  *) exit 0 ;;
esac

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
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

# --- the check -------------------------------------------------------------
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

exit 0
