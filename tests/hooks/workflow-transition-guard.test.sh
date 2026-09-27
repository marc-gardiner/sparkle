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
    nodes: [spec.intake, spec.complexity-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.batch-each, build.batch-run, build.batch-gate, build.integration-fix-each, build.integration-run, build.integration-gate, build.review-gate, build.adversarial-run, build.adversarial-gate, build.phase-gate, verify.verify-gate, verify.e2e-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      build.phase-each: 2
provenance:
  - node: spec.intake
    entered: 2026-08-15T09:00:00Z
    completed: 2026-08-15T09:10:00Z
    input: {class: state, result: created}
    next: spec.complexity-fork
EOF
    case "$state" in
      open)    printf '  - node: spec.complexity-fork\n    entered: 2026-08-15T09:10:01Z\n' ;;
      invalid) printf '  - node: land.pr\n    entered: 2026-08-15T09:10:01Z\n' ;;
      done)    cat <<'EOF'
  - node: spec.complexity-fork
    entered: 2026-08-15T09:10:01Z
    completed: 2026-08-15T09:10:02Z
    input: {class: observed, result: level_2_plus}
    next: spec.plan
  - node: spec.plan
    entered: 2026-08-15T09:11:00Z
    completed: 2026-08-15T09:12:00Z
    input: {class: state, result: phases_1}
    next: spec.plan-gate
  - node: spec.plan-gate
    entered: 2026-08-15T09:13:00Z
    completed: 2026-08-15T09:14:00Z
    input: {class: human, result: pass}
    next: spec.design-fork
  - node: spec.design-fork
    entered: 2026-08-15T09:15:00Z
    completed: 2026-08-15T09:16:00Z
    input: {class: state, result: design_not_required}
    next: build.phase-each
  - node: build.phase-each
    entered: 2026-08-15T09:17:00Z
    completed: 2026-08-15T09:18:00Z
    input: {class: observed, result: continue}
    next: build.build
  - node: build.build
    entered: 2026-08-15T09:19:00Z
    completed: 2026-08-15T09:19:10Z
    input: {class: observed, result: green}
    next: build.batch-each
  - node: build.batch-each
    entered: 2026-08-15T09:19:10Z
    completed: 2026-08-15T09:19:20Z
    input: {class: observed, result: continue}
    next: build.batch-run
  - node: build.batch-run
    entered: 2026-08-15T09:19:20Z
    completed: 2026-08-15T09:19:30Z
    input: {class: observed, result: green}
    next: build.batch-gate
  - node: build.batch-gate
    entered: 2026-08-15T09:19:30Z
    completed: 2026-08-15T09:19:40Z
    input: {class: observed, result: pass}
    next: build.batch-each
  - node: build.batch-each
    entered: 2026-08-15T09:19:40Z
    completed: 2026-08-15T09:19:50Z
    input: {class: observed, result: batch_green}
    next: build.integration-fix-each
  - node: build.integration-fix-each
    entered: 2026-08-15T09:19:50Z
    completed: 2026-08-15T09:20:00Z
    input: {class: observed, result: continue}
    next: build.integration-run
  - node: build.integration-run
    entered: 2026-08-15T09:20:00Z
    completed: 2026-08-15T09:20:10Z
    input: {class: observed, result: clean}
    next: build.integration-gate
  - node: build.integration-gate
    entered: 2026-08-15T09:20:10Z
    completed: 2026-08-15T09:20:20Z
    input: {class: observed, result: pass}
    next: build.integration-fix-each
  - node: build.integration-fix-each
    entered: 2026-08-15T09:20:20Z
    completed: 2026-08-15T09:20:30Z
    input: {class: observed, result: integration_clean}
    next: build.review-gate
  - node: build.review-gate
    entered: 2026-08-15T09:20:30Z
    completed: 2026-08-15T09:20:40Z
    input: {class: observed, result: pass}
    next: build.adversarial-run
  - node: build.adversarial-run
    entered: 2026-08-15T09:20:40Z
    completed: 2026-08-15T09:20:50Z
    input: {class: observed, result: done}
    next: build.adversarial-gate
  - node: build.adversarial-gate
    entered: 2026-08-15T09:20:50Z
    completed: 2026-08-15T09:20:55Z
    input: {class: observed, result: pass}
    next: build.phase-gate
  - node: build.phase-gate
    entered: 2026-08-15T09:21:00Z
    completed: 2026-08-15T09:22:00Z
    input: {class: human, result: pass}
    next: build.phase-each
  - node: build.phase-each
    entered: 2026-08-15T09:23:00Z
    completed: 2026-08-15T09:24:00Z
    input: {class: observed, result: all_phases_complete}
    next: verify.verify-gate
  - node: verify.verify-gate
    entered: 2026-08-15T09:25:00Z
    completed: 2026-08-15T09:26:00Z
    input: {class: observed, result: pass}
    next: verify.e2e-fork
  - node: verify.e2e-fork
    entered: 2026-08-15T09:27:00Z
    completed: 2026-08-15T09:28:00Z
    input: {class: config, result: e2e_not_configured}
    next: learn.reflect
  - node: learn.reflect
    entered: 2026-08-15T09:29:00Z
    completed: 2026-08-15T09:30:00Z
    input: {class: state, result: written}
    next: learn.rules-extract
  - node: learn.rules-extract
    entered: 2026-08-15T09:31:00Z
    completed: 2026-08-15T09:32:00Z
    input: {class: state, result: promoted}
    next: land.archive
  - node: land.archive
    entered: 2026-08-15T09:33:00Z
    completed: 2026-08-15T09:34:00Z
    input: {class: state, result: archived}
    next: land.pr
  - node: land.pr
    entered: 2026-08-15T09:35:00Z
    completed: 2026-08-15T09:36:00Z
    input: {class: state, result: opened}
    next: land.worktree-clean
  - node: land.worktree-clean
    entered: 2026-08-15T09:37:00Z
    completed: 2026-08-15T09:38:00Z
    input: {class: state, result: removed}
    next: land.done-end
  - node: land.done-end
    entered: 2026-08-15T09:39:00Z
    completed: 2026-08-15T09:40:00Z
    input: {class: state, result: done}
EOF
               ;;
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
  # /sparkle:c4 dispatches with no node open, legitimately: ops.c4 (Stage 4)
  # records only the top-level `command: sparkle:c4`, not the subagents it
  # fans out to internally (c4-container-agent, c4-code-agent, ...) — none of
  # those carry an `agent:` field on any node. Judging them would be the false
  # positive that gets the hook disabled. Same reasoning covers /sparkle:doctor
  # and the other map/ops commands, which carry no `agent:` field at all.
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

t "a .sparkle/ write with no node open is blocked — nothing authorised it"
  # The design's bypass signal, live since Stage 2 (ROADMAP.md Phase 7). It could
  # not be enforced before: Stage 1 modelled the graph without making the commands
  # enter nodes, so "no node is open" was true almost always. Now every command
  # runs the entry lane and opens the node it performs.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "the refusal points at the command that would open a node, not just at the rule"
  # A hook that says only "no" gets disabled. The message has to carry the way out.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_out "workflow-position.sh"

t "a graph-attributed dispatch with no node open is blocked"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:build-orchestrator-agent"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "coverage grows on its own — a Stage-3 agent the graph now attributes is blocked too"
  # hooks/workflow-transition-guard.sh's own header claims "there is no second
  # list to maintain": any agent a make-lane node newly declares in `agent:`
  # comes under the guard for free. build-batch-test-agent didn't carry that
  # field before Stage 3 (docs/workflow-graph-design.md §9d) added it to
  # build.batch-run.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Task","tool_input":{"subagent_type":"sparkle:build-batch-test-agent"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "a COMMIT with no node open is NOT blocked, and that is not an oversight"
  # PreToolUse fires BEFORE the tool runs, and that timing is the whole reason
  # the check is decidable on writes and undecidable on commits. The Edit that
  # CLOSES a node still sees it open, so it passes correctly. The commit of that
  # same closure sees it closed with nothing else open — which is how EVERY
  # command ends, as it hands off to the next one. There is no way to tell that
  # hand-off commit from a real bypass by reading the file, so commits keep the
  # ledger-validates check only. See the header of the hook, ROADMAP.md Phase 7,
  # and design §9c.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "an item that has FINISHED its run is still blocked from new work, deliberately"
  # A complete, VALID ledger ending at land.done-end — so this cannot pass or fail
  # for a ledger-validity reason, only for the open-node one. Nothing is open
  # because nothing is left to do. Blocking is right: new work on a finished
  # item's branch needs a new item, not another node on this one. Pinned because
  # it is the one case where "no node open" is not a mistake, and someone will
  # eventually read it as a false positive.
  repo=$(mk_item feature/fix-auth done)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "the finished-run fixture is a ledger that actually validates"
  # Guards the case above: if the fixture were malformed it would block for the
  # wrong reason and the assertion would still pass.
  repo=$(mk_item feature/fix-auth done)
  fire "$repo" "$bash_commit"
  expect_exit 0

t "a ledger that does not validate blocks, and says so distinctly"
  # land.pr is not reachable from spec.intake in one step. The ledger is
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

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-64: an 'Agent' dispatch of a graph-attributed agent is judged like a 'Task' one"
  R64=$(mk_item feature/agent-tool invalid)
  fire "$R64" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-tdd-agent"}}'
  expect_exit 2
  expect_out "dispatching build-tdd-agent"

t "BUG-64 control: an 'Agent' dispatch of an agent the graph does not attribute is allowed"
  fire "$R64" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:c4-code-agent"}}'
  expect_exit 0

t "BUG-65: a write to a worktree's task file is judged in THAT worktree, not the session's cwd"
  R65=$(mk_item feature/elsewhere invalid)
  M65=$(mk_repo)                                   # the session sits here, on the default branch
  J65=$(jq -n --arg fp "$R65/.sparkle/tasks/elsewhere.md" '{tool_name:"Write",tool_input:{file_path:$fp}}')
  fire "$M65" "$J65"
  expect_exit 2
  expect_out "does not validate"

t "BUG-65: a write that creates a new directory under the worktree is judged there too"
  J65b=$(jq -n --arg fp "$R65/.sparkle/research/new-dir/brief.md" '{tool_name:"Write",tool_input:{file_path:$fp}}')
  fire "$M65" "$J65b"
  expect_exit 2

t "BUG-65 control: a .sparkle write into a repo with no graph-tracked item is allowed"
  J65c=$(jq -n --arg fp "$M65/.sparkle/notes.md" '{tool_name:"Write",tool_input:{file_path:$fp}}')
  fire "$R65" "$J65c"
  expect_exit 0

t "BUG-66: 'cd <worktree> && git commit' is judged in the worktree it cds into"
  J66=$(jq -n --arg c "cd \"$R65\" && git commit -m wip" '{tool_name:"Bash",tool_input:{command:$c}}')
  fire "$M65" "$J66"
  expect_exit 2

t "BUG-66 control: 'cd <plain repo> && git commit' from inside the worktree is allowed"
  J66b=$(jq -n --arg c "cd \"$M65\" && git commit -m wip" '{tool_name:"Bash",tool_input:{command:$c}}')
  fire "$R65" "$J66b"
  expect_exit 0
