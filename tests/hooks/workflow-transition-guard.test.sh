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
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/completed/fix-auth-closeout.md"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "the refusal points at the command that would open a node, not just at the rule"
  # A hook that says only "no" gets disabled. The message has to carry the way out.
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/completed/fix-auth-closeout.md"}}'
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
  # (A write to the task file itself is exempt from this check, so the write here is to
  # a different .sparkle file -- see the Phase 95 cases at the end of this file.)
  repo=$(mk_item feature/fix-auth done)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/completed/fix-auth-closeout.md"}}'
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

# --- /sparkle:task Level 1 fast path: the documented sequence vs. this guard ---------
#
# commands/task.md used to run the TDD agent first and append ONE already-closed
# build.fast-path entry in the closing commit. So when the TDD agent was
# dispatched nothing was open, this hook refused it, and every Level 1 run
# depended on the model improvising a repair (all three Hello World 9.3.1
# baselines hit it; each retry worked only because the model opened the node
# itself, by a Bash rewrite of the task file).
#
# These cases do not hand-build a ledger. They read the ledger entries out of
# commands/task.md itself (Step 4.2 for the task file as created, Step 5 for the
# closing entry), build the task file from them, and fire the hook at it. So the
# test goes red when the DOCUMENTED sequence stops authorising its own dispatch.

# task_md_ledger <from-heading> <to-heading> — ledger entry lines documented in
# commands/task.md between two headings. Trailing "# ..." comments (the --full
# alternatives) are dropped; "[ISO-8601 UTC...]" placeholders get a timestamp.
task_md_ledger() {
  awk -v s="$1" -v e="$2" '
    index($0, s) == 1 { on = 1; next }
    index($0, e) == 1 { on = 0 }
    on && /^  - node: |^    (entered|completed|input|next):/ { sub(/[ \t]+#.*$/, ""); print }
  ' "$ROOT/commands/task.md" | sed 's/\[ISO-8601 UTC[^]]*\]/2026-10-28T09:00:00Z/'
}

# l1_repo <ledger-file> — a repo on task/greet-flag whose task file carries that ledger.
l1_repo() {
  local repo
  repo=$(mk_repo)
  git -C "$repo" checkout -qb task/greet-flag
  mkdir -p "$repo/.sparkle/tasks"
  { printf '# greet-flag\n\n## Workflow Provenance\n\n```yaml\nprovenance:\n'
    cat "$1"
    printf '```\n'
  } > "$repo/.sparkle/tasks/greet-flag.md"
  printf '%s\n' "$repo"
}

tdd_dispatch='{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-tdd-agent"}}'
task_file_edit='{"tool_name":"Edit","tool_input":{"file_path":".sparkle/tasks/greet-flag.md"}}'

task_md_ledger "### Step 4.2" "### Step 4.3" > "$TEST_TMP/l1-created.yaml"
task_md_ledger "## Step 5" "### If Level 2+" > "$TEST_TMP/l1-closing.yaml"

t "Level 1 fast path: the ledger Step 4.2 creates authorises the TDD agent's dispatch"
  # The reported bug. Before the fix this ended at spec.complexity-fork with
  # nothing open, so the first build-tdd-agent dispatch was refused.
  R_L1=$(l1_repo "$TEST_TMP/l1-created.yaml")
  fire "$R_L1" "$tdd_dispatch"
  expect_exit 0

t "Level 1 fast path: the created ledger leaves build.fast-path open, not closed"
  # Guards the case above: it must pass because the node is OPEN, not because
  # the dispatch was never judged.
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_L1/.sparkle/tasks/greet-flag.md" 2>&1); STATUS=$?
  expect_out "in flight at build.fast-path"

t "Level 1 fast path: the commit of the created task file (Step 4.3) is allowed"
  fire "$R_L1" "$bash_commit"
  expect_exit 0

t "Level 1 fast path: Step 5's closing entry is a ledger that validates and lets reflect in"
  # Step 4.2's entries up to, not including, build.fast-path; then Step 5's closing entry.
  sed '/^  - node: build.fast-path/,$d' "$TEST_TMP/l1-created.yaml" > "$TEST_TMP/l1-done.yaml"
  cat "$TEST_TMP/l1-closing.yaml" >> "$TEST_TMP/l1-done.yaml"
  R_L1d=$(l1_repo "$TEST_TMP/l1-done.yaml")
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_L1d/.sparkle/tasks/greet-flag.md" --can-enter learn.reflect 2>&1); STATUS=$?
  expect_exit 0
  expect_out "PERMIT"

t "Level 1 fast path: closing the entry does not append a second build.fast-path"
  OUTPUT=$(grep -c '^  - node: build.fast-path' "$TEST_TMP/l1-done.yaml"); STATUS=0
  expect_out "1"

t "Level 1 --full: the ledger records level_1_full -> build.phase-each and opens no fast-path node"
  # --full hands off to /sparkle:build, which opens its own nodes. Opening
  # build.fast-path here would put an unfinished node on the ledger for work
  # that never runs. (Hand-built: task.md documents the --full fork only as a
  # comment on the default one.)
  { sed '/^  - node: spec.complexity-fork/,$d' "$TEST_TMP/l1-created.yaml"
    printf '  - node: spec.complexity-fork\n    entered: 2026-10-28T09:00:00Z\n    completed: 2026-10-28T09:00:00Z\n'
    printf '    input: {class: observed, result: level_1_full}\n    next: build.phase-each\n'
  } > "$TEST_TMP/l1-full.yaml"
  R_L1f=$(l1_repo "$TEST_TMP/l1-full.yaml")
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_L1f/.sparkle/tasks/greet-flag.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "in flight"

t "an Edit of the task file with nothing open is allowed — it is how the next node gets opened"
  # The guard used to refuse this (ROADMAP.md Phase 95). Opening a node IS a write
  # to this file, so refusing it meant no command could open the first node of an
  # invocation. (A Windows backslash path slipped past the hook's */.sparkle/*
  # match, which is how the refused version looked fine on Windows only.)
  # The file does not exist yet when Step 4.2 creates it, so that write is never judged.
  sed '/^  - node: build.fast-path/,$d' "$TEST_TMP/l1-created.yaml" > "$TEST_TMP/l1-forked.yaml"
  R_L1e=$(l1_repo "$TEST_TMP/l1-forked.yaml")
  fire "$R_L1e" "$task_file_edit"
  expect_exit 0

t "control: the pre-fix ledger (forked, nothing open) still has its TDD dispatch refused"
  # Pins the guard's behaviour so this file shows the bug's exact state.
  fire "$R_L1e" "$tdd_dispatch"
  expect_exit 2
  expect_out "dispatching build-tdd-agent"

# --- Phase 95: what the task-file exemption does and does not let through -----------
#
# The ledger lives in .sparkle/tasks/<slug>.md, so writing it is how a node gets
# opened and the guard does not apply check 2 (no node open) to that one file. The
# controls pin how far that goes: other .sparkle paths, other tasks' files and
# dispatches are still refused, and a ledger that does not validate still blocks.

t "the exemption is the item's OWN task file: another task's file is still refused"
  fire "$R_L1e" '{"tool_name":"Edit","tool_input":{"file_path":".sparkle/tasks/some-other-task.md"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "the exemption stops at the task file: any other .sparkle path is still refused"
  fire "$R_L1e" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/completed/greet-flag-closeout.md"}}'
  expect_exit 2
  expect_out "no workflow node is open"

t "a task-file edit on a ledger that does not validate is still blocked"
  repo=$(mk_item feature/fix-auth invalid)
  fire "$repo" '{"tool_name":"Edit","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 2
  expect_out "does not validate"

# --- Phase 95: Windows paths -----------------------------------------------------------

# bs_path <path> — the path as Claude Code on Windows reports it: backslashes.
bs_path() { printf '%s' "$1" | sed 's|/|\\|g'; }
# write_json <tool> <path> — a PreToolUse payload carrying <path> exactly as given.
write_json() { jq -nc --arg t "$1" --arg fp "$2" '{tool_name:$t,tool_input:{file_path:$fp}}'; }

t "a backslash path to a .sparkle/ file is judged — no node open means blocked"
  # Before the fix this exited 0: '.sparkle\completed\x.md' never matched */.sparkle/*.
  fire "$R_L1e" "$(write_json Write "$(bs_path .sparkle/completed/greet-flag-closeout.md)")"
  expect_exit 2
  expect_out "no workflow node is open"

t "an absolute backslash path to a .sparkle/ file is judged too"
  fire "$R_L1e" "$(write_json Write "$(bs_path "$R_L1e/.sparkle/completed/greet-flag-closeout.md")")"
  expect_exit 2
  expect_out "no workflow node is open"

t "a backslash path to the item's own task file is still the exempt file"
  fire "$R_L1e" "$(write_json Edit "$(bs_path .sparkle/tasks/greet-flag.md)")"
  expect_exit 0

t "a backslash path outside .sparkle/ still passes"
  fire "$R_L1e" "$(write_json Write "$(bs_path src/app.py)")"
  expect_exit 0

# --- Phase 95: /sparkle:build opens the orchestrator's node before dispatching it -----
#
# The E1a benchmark run (2026-10-28) showed `/sparkle:task --full` ending at
# spec.complexity-fork -> build.phase-each with nothing open, so the dispatch of
# build-orchestrator-agent was refused. Same method as the Level 1 cases above: read
# the entries out of commands/build.md Step 2.5 and test the DOCUMENTED sequence.

# build_md_ledger — ledger entries documented in commands/build.md's Step 2.5. They
# are indented to sit inside a numbered list, so strip that indent.
build_md_ledger() {
  awk '
    index($0, "## Step 2.5") == 1 { on = 1; next }
    index($0, "## Step 3") == 1   { on = 0 }
    on && /^ +- node: |^ +(entered|completed|input|next):/ { sub(/^   /, ""); sub(/[ \t]+#.*$/, ""); print }
  ' "$ROOT/commands/build.md" | sed 's/\[ISO-8601 UTC[^]]*\]/2026-10-28T09:01:00Z/'
}

orch_dispatch='{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-orchestrator-agent"}}'

t "build.md Step 2.5 documents the two entries"
  build_md_ledger > "$TEST_TMP/build-open.yaml"
  OUTPUT=$(grep -c '^  - node: ' "$TEST_TMP/build-open.yaml"); STATUS=0
  expect_out "2"

# A planned item, stopped where /sparkle:build starts: the ledger runs through
# spec.design-fork (next: build.phase-each) with nothing open and an itinerary that
# fixes build.phase-each's ceiling. (A Level 1 `--full` ledger has no itinerary, so it
# cannot be used here -- see ROADMAP.md Phase 96.)
mk_prebuild() {
  local repo
  repo=$(mk_item feature/fix-auth done)
  sed -i '/^  - node: build.phase-each/,$d' "$repo/.sparkle/tasks/fix-auth.md"
  printf '```
' >> "$repo/.sparkle/tasks/fix-auth.md"
  printf '%s
' "$repo"
}
# open_phase <repo> [<ledger-file>] — append Step 2.5's entries to the task file, as the
# command does: the block ends in a closing fence, so write them in front of it.
open_phase() {
  local f="$1/.sparkle/tasks/fix-auth.md"
  sed -i '$d' "$f"
  cat "${2:-$TEST_TMP/build-open.yaml}" >> "$f"
  printf '```
' >> "$f"
}
fa_edit='{"tool_name":"Edit","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'

t "the E1a state: with the build not yet opened, the orchestrator's dispatch is refused"
  R_pre=$(mk_prebuild)
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_pre/.sparkle/tasks/fix-auth.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "in flight"
  fire "$R_pre" "$orch_dispatch"
  expect_exit 2
  expect_out "dispatching build-orchestrator-agent"

t "writing Step 2.5's entries is not itself refused — the fork is closed, nothing is open"
  fire "$R_pre" "$fa_edit"
  expect_exit 0

t "the entries Step 2.5 documents are legal from there, and leave build.build open"
  R_open=$(mk_prebuild)
  open_phase "$R_open"
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_open/.sparkle/tasks/fix-auth.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "in flight at build.build"

t "and the transition check agrees about each step, in the order the step gives them"
  R_seq=$(mk_prebuild)
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_seq/.sparkle/tasks/fix-auth.md" --can-enter build.phase-each 2>&1); STATUS=$?
  expect_exit 0
  sed '/^  - node: build.build/,$d' "$TEST_TMP/build-open.yaml" > "$TEST_TMP/build-open-half.yaml"
  open_phase "$R_seq" "$TEST_TMP/build-open-half.yaml"
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_seq/.sparkle/tasks/fix-auth.md" --can-enter build.build 2>&1); STATUS=$?
  expect_exit 0

t "with those entries written, the orchestrator's dispatch is allowed"
  fire "$R_open" "$orch_dispatch"
  expect_exit 0

t "Step 2.5's commit of the opened phase is allowed"
  fire "$R_open" "$bash_commit"
  expect_exit 0

t "the first entry alone is not enough: build.build must be open for the dispatch"
  fire "$R_seq" "$orch_dispatch"
  expect_exit 2

t "Level 1 --full end to end: Step 2.5's entries on a --full ledger validate, and the dispatch is allowed"
  # The state the E1a run was in, now that a --full ledger has a ceiling of 1 (Phase 96).
  # Before that, this ledger failed P7 and the dispatch was refused for an invalid ledger.
  cat "$TEST_TMP/l1-full.yaml" "$TEST_TMP/build-open.yaml" > "$TEST_TMP/l1-full-opened.yaml"
  R_fullo=$(l1_repo "$TEST_TMP/l1-full-opened.yaml")
  OUTPUT=$(bash "$ROOT/scripts/provenance-validator.sh" "$R_fullo/.sparkle/tasks/greet-flag.md" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "in flight at build.build"
  fire "$R_fullo" "$orch_dispatch"
  expect_exit 0

# ---------------------------------------------------------------------------
# The dispatch record (ROADMAP.md Phase 96) — what scripts/commit-guard.sh C6 reads
# ---------------------------------------------------------------------------

# dispatch_log <repo> — the log the hook keeps, or nothing.
dispatch_log() { cat "$1/.git/sparkle-dispatches.log" 2>/dev/null; }

t "an allowed dispatch is recorded: agent and the branch's slug"
  repo=$(mk_item task/fix-auth open)
  fire "$repo" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-tdd-agent","prompt":"write the tests"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"

t "the record's first field is a clock reading the hook took, not text from the call"
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '$1 ~ /^[0-9]+$/ {print "numeric"}'); STATUS=$?
  expect_out "numeric"

t "a dispatch from a cwd that is not on the item's branch takes its slug from the prompt"
  repo=$(mk_repo)
  fire "$repo" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-verifier-agent","prompt":"slug: fix-auth\nbranch: task/fix-auth"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-verifier-agent	fix-auth"

t "a dispatch that names no item is recorded with no slug"
  repo=$(mk_repo)
  fire "$repo" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-verifier-agent","prompt":"run the tests"}}'
  OUTPUT=$(dispatch_log "$repo" | awk -F'\t' '{print "slug=[" $3 "]"}'); STATUS=$?
  expect_out "slug=[]"

t "a dispatch the guard BLOCKS is not recorded"
  repo=$(mk_item feature/fix-auth closed)
  fire "$repo" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-orchestrator-agent","prompt":"slug: fix-auth"}}'
  expect_exit 2
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "build-orchestrator-agent"

t "a Bash call or a write leaves no dispatch record"
  repo=$(mk_item task/fix-auth open)
  fire "$repo" '{"tool_name":"Write","tool_input":{"file_path":".sparkle/tasks/fix-auth.md"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_no_out "fix-auth"

t "a record is shared by every worktree of the repo"
  repo=$(mk_item task/fix-auth open)
  git -C "$repo" worktree add -q "$TEST_TMP/wt-fix-auth" -b scratch/other >/dev/null 2>&1
  fire "$TEST_TMP/wt-fix-auth" '{"tool_name":"Agent","tool_input":{"subagent_type":"sparkle:build-tdd-agent","prompt":"slug: fix-auth"}}'
  expect_exit 0
  OUTPUT=$(dispatch_log "$repo"); STATUS=$?
  expect_out "	build-tdd-agent	fix-auth"
