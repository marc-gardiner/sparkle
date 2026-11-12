#!/usr/bin/env bash
# Tests for hooks/test-run-record.sh -- the PostToolUse / PostToolUseFailure hook on Bash that
# records each test run (agent, pass or fail, code hash) for scripts/commit-guard.sh C10.
#
# Real payloads, piped into the script against throwaway git repos: the hook never runs the
# command it reads, so `npm test` here needs no npm. A failing Bash command reaches the hook as
# PostToolUseFailure with an error starting `Exit code N`
# (https://code.claude.com/docs/en/hooks#posttoolusefailure).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
HOOK="${TEST_RUN_HOOK:-$ROOT/hooks/test-run-record.sh}"
# shellcheck source=../../scripts/lib/code-hash.sh
. "$ROOT/scripts/lib/code-hash.sh"

# payload <event> <command> <cwd> [agent_type] [extra json] -- one hook payload. A failure carries
# `Exit code 1`.
payload() {
  local x="${5:-}"
  [ -n "$x" ] || x='{}'
  jq -cn --arg e "$1" --arg c "$2" --arg d "$3" --arg a "${4:-}" --argjson x "$x" '
    {hook_event_name:$e, tool_name:"Bash", tool_input:{command:$c}, cwd:$d}
    + (if $e == "PostToolUseFailure" then {error:"Exit code 1\nFAIL  1 test"} else {tool_response:{stdout:"", stderr:"", interrupted:false}} end)
    + (if $a == "" then {} else {agent_type:$a} end) + $x'
}
# fire <event> <command> <cwd> [agent_type] [extra json] -- run the hook. Sets STATUS and OUTPUT.
fire() {
  OUTPUT=$(payload "$@" | bash "$HOOK" 2>&1)
  STATUS=$?
}
runs() { cat "$1/.git/sparkle-test-runs.log" 2>/dev/null; }
# on_branch <branch> -- a repo on <branch>, with a source file.
on_branch() {
  local repo
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  printf 'def greet(): pass\n' > "$repo/greet.py"
  printf '%s' "$repo"
}

t "a failing test run on a task branch is recorded: agent (sparkle: removed), slug, fail, the work tree's code hash"
  R1=$(on_branch feat/greet)
  fire PostToolUseFailure "npm test" "$R1" sparkle:build-tdd-agent
  expect_exit 0
  OUTPUT=$(runs "$R1" | awk -F'\t' '{print $2 "|" $3 "|" $4 "|" $6}'); STATUS=$?
  expect_out "build-tdd-agent|greet|fail|npm test"
  OUTPUT=$(runs "$R1" | cut -f5); want=$(code_hash_worktree "$R1")
  [ "$OUTPUT" = "$want" ] && _ok || _no "the hash should be the work tree's ($want)" "$OUTPUT"

t "a passing run in the main session is recorded as pass by main"
  R2=$(on_branch fix/greet)
  fire PostToolUse "npm test" "$R2"
  OUTPUT=$(runs "$R2" | awk -F'\t' '{print $2 "|" $3 "|" $4}'); STATUS=$?
  expect_out "main|greet|pass"

t "the hook never blocks and prints nothing"
  fire PostToolUseFailure "npm test" "$R2"
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "it printed something" "$OUTPUT"

t "a run on a branch that is not a task's is not recorded: main, the admin branch"
  for b in main-work chore/sparkle-admin; do
    R3=$(on_branch "$b")
    fire PostToolUse "npm test" "$R3"
    OUTPUT=$(runs "$R3"); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "a run on $b was recorded" "$OUTPUT"
  done

t "a run whose exit code may be another command's is not recorded: a pipe, ;, ||, a background &"
  R4=$(on_branch feat/greet)
  for c in "npm test | tail -20" "npm test; echo done" "npm test || true" "npm test & wait" "npm test 2>&1 | tee out.txt"; do
    fire PostToolUse "$c" "$R4"
  done
  OUTPUT=$(runs "$R4"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a run with a borrowed exit code was recorded" "$OUTPUT"

t "control: && before the test command, and a 2>&1 redirect, keep its exit code -- recorded"
  R5=$(on_branch feat/greet)
  fire PostToolUse "cd \"$R5\" && npm test 2>&1" "$TEST_TMP"
  OUTPUT=$(runs "$R5" | awk -F'\t' '{print $3 "|" $4}'); STATUS=$?
  expect_out "greet|pass"

t "the work tree is the one a cd moved to, or an absolute path the runner was given, not the cwd"
  R6=$(on_branch feat/greet)
  OTHER=$(on_branch main-work)
  mkdir -p "$R6/tests"; printf 'def test_greet(): pass\n' > "$R6/tests/test_greet.py"
  fire PostToolUse "npm --prefix $R6 test" "$OTHER"
  fire PostToolUseFailure "pytest $R6/tests/test_greet.py" "$OTHER"
  OUTPUT=$(runs "$R6" | awk -F'\t' '{print $3 "|" $4}' | tr '\n' ' '); STATUS=$?
  expect_out "greet|pass greet|fail"

t "the runners are known: pytest, python -m pytest, npx vitest, jest via timeout, dotnet test, bun test, npm run test:unit, playwright test"
  R7=$(on_branch feat/greet)
  for c in "pytest -q" "python -m pytest tests" "npx vitest run src/a.test.ts" "timeout 300 npx jest --onlyChanged" \
           "dotnet test App.Tests.csproj --filter FullyQualifiedName~Greet" "bun test ./src/a.test.ts" \
           "npm run test:unit" "npx playwright test --only-changed" "uv run pytest" "CI=1 npm test"; do
    fire PostToolUse "$c" "$R7"
  done
  OUTPUT=$(runs "$R7" | wc -l | tr -d ' '); STATUS=0
  [ "$OUTPUT" = 10 ] && _ok || _no "expected 10 recorded runs, got $OUTPUT" "$(runs "$R7" | cut -f6)"

t "a command that runs no tests is not recorded: ls, npm install, npm run build, git status, a test -f"
  R8=$(on_branch feat/greet)
  for c in "ls" "npm install" "npm run build" "git status" "test -f greet.py" "npx playwright install" "dotnet build"; do
    fire PostToolUse "$c" "$R8"
  done
  OUTPUT=$(runs "$R8"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a command that is not a test run was recorded" "$OUTPUT"

t "the profile's own test command counts: profile.md § Commands Test, up to the first placeholder"
  R9=$(on_branch feat/greet)
  fire PostToolUse "make check FILES=greet.py" "$R9"
  OUTPUT=$(runs "$R9"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "make check is no known runner, and there is no profile yet" "$OUTPUT"
  mkdir -p "$R9/.sparkle"
  printf '# Profile\n\n## Commands\n### Test\n```bash\nmake check <files>\n```\n### Full Suite\n```bash\n./scripts/all-tests.sh --ci\n```\n' > "$R9/.sparkle/profile.md"
  fire PostToolUse "make check FILES=greet.py" "$R9"
  fire PostToolUseFailure "./scripts/all-tests.sh --ci" "$R9"
  OUTPUT=$(runs "$R9" | awk -F'\t' '{print $4 "|" $6}' | tr '\n' ' '); STATUS=$?
  expect_out "pass|make check FILES=greet.py fail|./scripts/all-tests.sh --ci"

t "not recorded: a background run, an interrupted run, a failure that is not an exit code"
  R10=$(on_branch feat/greet)
  fire PostToolUse "npm test" "$R10" "" '{"tool_input":{"command":"npm test","run_in_background":true}}'
  fire PostToolUse "npm test" "$R10" "" '{"tool_response":{"interrupted":true}}'
  fire PostToolUseFailure "npm test" "$R10" "" '{"is_interrupt":true}'
  fire PostToolUseFailure "npm test" "$R10" "" '{"error":"Command timed out"}'
  OUTPUT=$(runs "$R10"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a run with no verdict was recorded" "$OUTPUT"

t "the code hash leaves .sparkle/ out: a task-file edit does not change it, a code edit does"
  R11=$(on_branch feat/greet)
  h0=$(code_hash_worktree "$R11")
  mkdir -p "$R11/.sparkle/tasks"; printf 'x\n' > "$R11/.sparkle/tasks/greet.md"
  h1=$(code_hash_worktree "$R11")
  printf 'changed\n' >> "$R11/greet.py"
  h2=$(code_hash_worktree "$R11")
  STATUS=0; OUTPUT="$h0 $h1 $h2"
  [ "$h0" = "$h1" ] && [ "$h1" != "$h2" ] && _ok || _no "expected h0 = h1 != h2" "$OUTPUT"
  git -C "$R11" add -A && git -C "$R11" commit -qm c
  [ "$(code_hash_tree "$R11" HEAD)" = "$h2" ] && _ok || _no "the committed tree should hash as the work tree did"

t "the real index is untouched: nothing is staged by hashing the work tree"
  R12=$(on_branch feat/greet)
  fire PostToolUse "npm test" "$R12"
  OUTPUT=$(git -C "$R12" diff --cached --name-only); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "the hook staged files" "$OUTPUT"

t "without jq it records nothing and exits 0"
  R13=$(on_branch feat/greet)
  NOJQ="$TEST_TMP/nojq-bin"; mkdir -p "$NOJQ"
  for tool in cat dirname; do printf '#!/bin/sh\nexec %s "$@"\n' "$(command -v "$tool")" > "$NOJQ/$tool"; chmod +x "$NOJQ/$tool"; done
  OUTPUT=$(payload PostToolUse "npm test" "$R13" | PATH="$NOJQ" "$BASH" "$HOOK" 2>&1); STATUS=$?
  expect_exit 0
  [ -z "$(runs "$R13")" ] && _ok || _no "it recorded without jq"

t "hooks.json runs it on PostToolUse and PostToolUseFailure for Bash, and never with onFailure block"
  for e in PostToolUse PostToolUseFailure; do
    OUTPUT=$(jq -r --arg e "$e" '.hooks[$e][]? | select(.matcher == "Bash") | .hooks[]? | "\(.command)|\(.onFailure // "-")"' "$ROOT/hooks/hooks.json" | tr -d '\r'); STATUS=$?
    expect_out "bash \${CLAUDE_PLUGIN_ROOT}/hooks/test-run-record.sh|-"
  done
