#!/usr/bin/env bash
# Tests for hooks/workflow-transition-guard.sh — the PreToolUse backstop that
# catches work bypassing the transition check (ROADMAP.md Phase 6,
# docs/workflow-graph-design.md §3d).
#
# This hook can block a commit, so HALF these cases are about when it must NOT
# fire. The design is explicit that an over-eager hook on the hottest path
# costs more than it catches and gets disabled — a hook that blocks a c4 run or
# a commit in a non-Sparkle repo would be worse than no hook, because it would
# be turned off and then the real bypasses would go uncaught too.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
HOOK="$ROOT/hooks/workflow-transition-guard.sh"

# fire <repo> <json> — run the hook from inside <repo> with <json> on stdin.
fire() {
  local repo="$1" json="$2"
  OUTPUT=$(cd "$repo" && printf '%s' "$json" | bash "$HOOK" 2>&1)
  STATUS=$?
}

bash_commit='{"tool_name":"Bash","tool_input":{"command":"git commit -m wip"}}'

# mk_item <branch> [open|closed|none|invalid] — a repo on a feature branch with
# a task file whose ledger is in the named state.
mk_item() {
  local repo state="${2:-closed}"
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  mkdir -p "$repo/.sparkle/tasks"
  local slug="${1#*/}"
  local f="$repo/.sparkle/tasks/$slug.md"

  if [ "$state" = "none" ]; then
    printf '# %s\n\nNo ledger here.\n' "$slug" > "$f"
    printf '%s\n' "$repo"; return
  fi

  {
    printf '# %s\n\n## Workflow Provenance\n\n```yaml\n' "$slug"
    cat <<'EOF'
itineraries:
  - version: 1
    status: active
    confirmed_by: marc
    confirmed_at: 2026-08-15T09:12:00Z
    nodes: [shape.intake, shape.complexity-fork, shape.plan, shape.plan-gate, shape.creative-fork, make.phase-each, make.build, make.phase-gate, prove.verify-gate, prove.uat-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      make.phase-each: 2
provenance:
  - node: shape.intake
    entered: 2026-08-15T09:00:00Z
    completed: 2026-08-15T09:10:00Z
    input: {class: state, result: created}
    next: shape.complexity-fork
EOF
    case "$state" in
      open)    printf '  - node: shape.complexity-fork\n    entered: 2026-08-15T09:10:01Z\n' ;;
      invalid) printf '  - node: land.pr\n    entered: 2026-08-15T09:10:01Z\n' ;;
    esac
    printf '```\n'
  } > "$f"
  printf '%s\n' "$repo"
}

# ---------------------------------------------------------------------------
# When it must NOT fire — the half that keeps the hook installed
# ---------------------------------------------------------------------------

t "a Bash call that is not a commit passes untouched"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Bash","tool_input":{"command":"npm test"}}'
  expect_exit 0

t "a Read is never inspected — the hook is not on the hottest path"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Read","tool_input":{"file_path":"/etc/hosts"}}'
  expect_exit 0

t "a write OUTSIDE .sparkle/ passes"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":"src/app.ts"}}'
  expect_exit 0

t "a commit on a branch that is not feature/ or task/ passes"
  repo=$(mk_repo)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "a commit in a repo with no .sparkle/ passes — Sparkle is not in use here"
  repo=$(mk_repo)
  git -C "$repo" checkout -qb feature/whatever
  fire "$repo" "$bash_commit"
  expect_exit 0

t "a commit on an item whose task file has no ledger passes — it predates the graph"
  repo=$(mk_item feature/legacy-task none)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "an agent the graph does not attribute to a node is not judged"
  # /sparkle:c4 and /sparkle:doctor dispatch with no node open, legitimately:
  # the map and ops lanes are unmodelled at Stage 1. Blocking them would be the
  # false positive that gets the hook disabled.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:c4-container-agent"}}'
  expect_exit 0

t "an agent name carrying regex metacharacters is not treated as a graph match"
  # `.*` would otherwise match every `agent:` line in the graph, so an
  # unrecognised name would be judged as if the graph had attributed it —
  # a fail-OPEN direction.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:.*"}}'
  expect_exit 0

t "an open node authorises a commit"
  repo=$(mk_item feature/fix-auth open)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "an open node authorises a .sparkle/ write"
  repo=$(mk_item feature/fix-auth open)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 0

t "an open node authorises a graph-attributed agent dispatch"
  repo=$(mk_item feature/fix-auth open)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:build-orchestrator-agent"}}'
  expect_exit 0

# ---------------------------------------------------------------------------
# When it must fire — the bypass
# ---------------------------------------------------------------------------

t "KNOWN GAP: a commit with no node open is NOT blocked at Stage 1"
  # The design's bypass signal is "no node is open, so nothing authorised this".
  # It is not enforced yet: Stage 1 models the graph but does not rewire the
  # commands to enter nodes, so "no node is open" is true almost always and this
  # would block ordinary commits on every graph-tracked branch — the
  # fires-constantly-so-it-gets-disabled failure the design warns about.
  # ROADMAP.md Phase 7 wires the commands and flips these three cases to exit 2.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "KNOWN GAP: a .sparkle/ write with no node open is NOT blocked at Stage 1"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 0

t "KNOWN GAP: a graph-attributed dispatch with no node open is NOT blocked at Stage 1"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:build-orchestrator-agent"}}'
  expect_exit 0

t "a task file straight from the template does not block a commit"
  # The regression that found the gap: a work item sits with no open node for
  # most of its life, and blocking that made the hook unusable.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" "$bash_commit"
  expect_exit 0
  expect_no_out "blocked"

t "a ledger that does not validate blocks, and says so distinctly"
  # land.pr is not reachable from shape.intake in one step. The ledger is
  # already evidence of an illegal run; more work must not be recorded on it.
  repo=$(mk_item feature/fix-auth invalid)
  fire "$repo" "$bash_commit"
  expect_exit 2
  expect_out "does not validate"

t "a task/<slug> branch is tracked the same as feature/<slug>"
  repo=$(mk_item task/quick-fix invalid)
  fire "$repo" "$bash_commit"
  expect_exit 2
  expect_out "quick-fix"

t "the guard has no override flag"
  OUTPUT=$(grep -c -- '--force\|--no-verify\|SKIP_' "$HOOK" || true); STATUS=0
  expect_out "0"
