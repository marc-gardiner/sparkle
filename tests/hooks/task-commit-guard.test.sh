#!/usr/bin/env bash
# Tests for hooks/task-commit-guard.sh -- the PreToolUse hook that runs scripts/commit-guard.sh
# on a `git commit` of code to a task branch before the commit is made, and blocks it (exit 2)
# when the guard fails.
#
# Real PreToolUse payloads piped into the script against throwaway git repos, as the other hook
# tests do. The hook never runs the command it judges, so each case sets the work tree up by hand.
# The passing fixtures use tasks that drop spec (no Implementation Roadmap) and drop most quality
# steps with a reason, so the guard demands only what each case is about.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
HOOK="${TASK_COMMIT_HOOK:-$ROOT/hooks/task-commit-guard.sh}"
RECORD="$ROOT/hooks/test-run-record.sh"

run_hook() {  # <command> <cwd>
  local json
  json=$(jq -n --arg cmd "$1" --arg cwd "$2" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')
  OUTPUT=$(printf '%s' "$json" | bash "$HOOK" 2>&1)
  STATUS=$?
}

# mk_task <branch> <dropped-line> -- a repo whose base branch names itself the metadata branch
# (origin/HEAD), then <branch> with a task file that drops spec, its `dropped:` line as given, and
# a code change in the work tree, not committed. The repo has no graph, so the task file's line
# is what excuses a step.
mk_task() {
  local repo base slug="${1#*/}"
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm config
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb "$1"
  mkdir -p "$repo/.sparkle/tasks"
  printf -- '---\nslug: %s\nfeature: feat-x\nstatus: INITIALIZED\ndropped: %s\n---\n\n# t\n\n## Task Description\n\nGreet by name.\n' \
    "$slug" "$2" > "$repo/.sparkle/tasks/$slug.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm "task($slug)"
  printf 'def greet(): pass\n' > "$repo/greet.py"
  printf '%s' "$repo"
}
ALL_DROPPED="[spec: one file; tests-first: a docs change; verifier: nothing to run; standards: no rules; adversarial: nothing to mutate]"
TDD_KEPT="[spec: one file; verifier: nothing to run; standards: no rules; adversarial: nothing to mutate]"

# test_run <event> <repo> -- what hooks/test-run-record.sh records for `npm test` in <repo>.
test_run() {
  jq -cn --arg e "$1" --arg d "$2" '{hook_event_name:$e, tool_name:"Bash", tool_input:{command:"npm test"}, cwd:$d}
    + (if $e == "PostToolUseFailure" then {error:"Exit code 1"} else {tool_response:{stdout:"", stderr:"", interrupted:false}} end)' \
    | bash "$RECORD" >/dev/null 2>&1
}
# tdd_dispatch <repo> <slug> -- the TDD dispatch line hooks/dispatch-record.sh writes, empty rules block.
tdd_dispatch() { printf '%s\tbuild-tdd-agent\t%s\t\trules=none\n' "$(date +%s)" "$2" >> "$1/.git/sparkle-dispatches.log"; }

t "a command that runs no git commit is allowed"
  R1=$(mk_task feat/greet "$TDD_KEPT")
  run_hook "npm test" "$R1"
  expect_exit 0

t "a code commit to a task branch whose guard fails is blocked, naming the check, and nothing is committed"
  R2=$(mk_task feat/greet "$TDD_KEPT")
  head=$(git -C "$R2" rev-parse HEAD)
  run_hook "git add -A && git commit -m 'build(greet): implement'" "$R2"
  expect_exit 2
  expect_out "task-commit-guard: blocked a commit to the task branch feat/greet"
  expect_out "C6 workers-dispatched: no dispatch log at"
  expect_out "no dispatch of build-tdd-agent can be shown"
  expect_out "C10 tests-proven"
  OUTPUT="$(git -C "$R2" rev-parse HEAD) $(git -C "$R2" diff --cached --name-only | tr '\n' ' ')"; STATUS=0
  [ "$OUTPUT" = "$head " ] && _ok || _no "HEAD moved or the index changed" "$OUTPUT"

t "control: a task whose guard passes (every quality step dropped with a reason) commits"
  R3=$(mk_task feat/greet "$ALL_DROPPED")
  run_hook "git commit -am 'build(greet): implement'" "$R3"
  expect_exit 0

t "RED then GREEN recorded by the real recorder, on the code being committed: the commit goes ahead"
  R4=$(mk_task feat/greet "$TDD_KEPT")
  tdd_dispatch "$R4" greet
  test_run PostToolUseFailure "$R4"
  test_run PostToolUse "$R4"
  run_hook "git -C \"$R4\" add -A && git -C \"$R4\" commit -m 'build(greet): implement'" "$TEST_TMP"
  expect_exit 0

t "a file changed after the last passing run blocks the commit with C10's line, until the tests run again"
  printf 'def greet(name): return name\n' > "$R4/greet.py"
  run_hook "git -C \"$R4\" add -A && git -C \"$R4\" commit -m 'build(greet): implement'" "$TEST_TMP"
  expect_exit 2
  expect_out "C10 tests-proven: the last passing test run for greet ran on other code than this commit holds"
  test_run PostToolUse "$R4"
  run_hook "git -C \"$R4\" add -A && git -C \"$R4\" commit -m 'build(greet): implement'" "$TEST_TMP"
  expect_exit 0

t "only passing runs (no RED) block the commit"
  R5=$(mk_task feat/greet "$TDD_KEPT")
  tdd_dispatch "$R5" greet
  test_run PostToolUse "$R5"
  run_hook "git commit -am x" "$R5"
  expect_exit 2
  expect_out "no failing test run is recorded for greet before a passing one"

t "untouched: a commit to main, or to the admin branch"
  for b in main-work sparkle/admin; do
    R6=$(mk_task "$b" "$TDD_KEPT")
    run_hook "git commit -am x" "$R6"
    expect_exit 0
  done

t "untouched: a commit of .sparkle/ files and .gitignore only (spec, verify, close, the guard's own record)"
  R7=$(mk_task feat/greet "$TDD_KEPT")
  rm -f "$R7/greet.py"
  printf 'x\n' >> "$R7/.sparkle/tasks/greet.md"; printf '.auth/\n' >> "$R7/.gitignore"
  run_hook "git add -A && git commit -m 'e2e: greet'" "$R7"
  expect_exit 0

t "untouched: a commit that finishes a merge in progress"
  R8=$(mk_task feat/greet "$TDD_KEPT")
  git -C "$R8" rev-parse HEAD > "$R8/.git/MERGE_HEAD"
  run_hook "git commit --no-edit" "$R8"
  expect_exit 0

t "untouched: a CI repair commit, which carries the Sparkle-CI-Repair trailer"
  R9=$(mk_task feat/greet "$TDD_KEPT")
  run_hook "git commit -am 'fix: flaky timeout

Sparkle-CI-Repair: attempt 1 of 3 (tests)'" "$R9"
  expect_exit 0

t "--amend is judged against HEAD's parent: amending a code commit with a .sparkle/ edit is still checked"
  R10=$(mk_task feat/greet "$TDD_KEPT")
  git -C "$R10" add -A; git -C "$R10" commit -qm "build(greet): implement"
  printf 'x\n' >> "$R10/.sparkle/tasks/greet.md"
  run_hook "git commit -a --amend --no-edit" "$R10"
  expect_exit 2
  expect_out "C6 workers-dispatched"
  run_hook "git commit -am 'build(greet): record'" "$R10"
  expect_exit 0

t "checking out a task branch and committing in one command is blocked"
  R11=$(mk_task feat/greet "$ALL_DROPPED")
  git -C "$R11" checkout -q -b main-work2
  run_hook "git checkout feat/greet && git commit -am x" "$R11"
  expect_exit 2
  expect_out "checks out feat/greet and commits in one go"

t "a commit inside bash -c is judged too"
  R12=$(mk_task feat/greet "$TDD_KEPT")
  run_hook "bash -c 'git commit -am x'" "$R12"
  expect_exit 2

t "without jq, every git commit and git push is blocked with the install hint; other commands go ahead"
  R13=$(mk_task feat/greet "$ALL_DROPPED")
  NOJQ="$TEST_TMP/nojq-bin"; mkdir -p "$NOJQ"
  for tool in cat dirname; do printf '#!/bin/sh\nexec %s "$@"\n' "$(command -v "$tool")" > "$NOJQ/$tool"; chmod +x "$NOJQ/$tool"; done
  for c in "git commit -m x" "git -C /x push origin main"; do
    J=$(jq -n --arg cmd "$c" --arg cwd "$R13" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')
    OUTPUT=$(printf '%s' "$J" | PATH="$NOJQ" "$BASH" "$HOOK" 2>&1); STATUS=$?
    expect_exit 2
    expect_out "jq is not installed"
    expect_out "winget install jqlang.jq"
  done
  J=$(jq -n --arg cwd "$R13" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:"git status"}, cwd:$cwd}')
  OUTPUT=$(printf '%s' "$J" | PATH="$NOJQ" "$BASH" "$HOOK" 2>&1); STATUS=$?
  expect_exit 0

t "without jq, the other PreToolUse guards block a commit the same way (hook-common's hook_no_jq)"
  for h in protected-branch-guard secrets-scan-guard learned-rules-guard; do
    J=$(jq -n --arg cwd "$R13" '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:"git commit -m x"}, cwd:$cwd}')
    OUTPUT=$(printf '%s' "$J" | PATH="$NOJQ" "$BASH" "$ROOT/hooks/$h.sh" 2>&1); STATUS=$?
    expect_exit 2
    expect_out "jq is not installed"
  done

t "hooks.json runs it on PreToolUse for Bash, and every PreToolUse guard sets onFailure block"
  OUTPUT=$(jq -r '.hooks.PreToolUse[]? | select(.matcher == "Bash") | .hooks[]? | "\(.command)|\(.onFailure // "-")"' "$ROOT/hooks/hooks.json" | tr -d '\r'); STATUS=$?
  expect_out "bash \${CLAUDE_PLUGIN_ROOT}/hooks/task-commit-guard.sh|block"
  for h in protected-branch-guard secrets-scan-guard learned-rules-guard; do
    expect_out "bash \${CLAUDE_PLUGIN_ROOT}/hooks/$h.sh|block"
  done

# mk_listed_no_task -- a repo whose base branch (origin/HEAD, the metadata branch) holds Scout's
# graph listing task `demo` (drops only spec); feat/demo has no task file and a code change in
# the work tree, not committed. Build's task-file step, which commits the task file, was skipped.
mk_listed_no_task() {
  local repo base
  repo=$(mk_repo)
  base=$(git -C "$repo" symbolic-ref --short HEAD)
  mkdir -p "$repo/.sparkle/roadmap"
  printf 'metadata_branch: %s\n' "$base" > "$repo/.sparkle/sparkle-config.md"
  printf -- '---\nversion: next\nstatus: planned\ntasks:\n  - slug: demo\n    type: feat\n    dropped: [spec: a one-file change]\n---\n\n# Feature\n' \
    > "$repo/.sparkle/roadmap/feat-x.md"
  git -C "$repo" add -A; git -C "$repo" commit -qm "config and approved graph"
  set_origin_head "$repo" "$base"
  git -C "$repo" checkout -qb "$1"
  printf 'def greet(): pass\n' > "$repo/greet.py"
  printf '%s' "$repo"
}

t "BUG-401: a code commit on Scout's task branch with no task file committed is blocked"
  R20=$(mk_listed_no_task feat/demo)
  run_hook "git add -A && git commit -m 'build(demo): implement'" "$R20"
  expect_exit 2
  expect_out "feat/demo is Scout's task demo (feature feat-x), but no task file is committed for it"

t "BUG-401 control: a code commit on a task branch whose slug no graph lists is allowed"
  R21=$(mk_listed_no_task fix/typo)
  run_hook "git add -A && git commit -m 'fix: typo'" "$R21"
  expect_exit 0
