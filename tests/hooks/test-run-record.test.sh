#!/usr/bin/env bash
# Tests for hooks/test-run-record.sh -- the PostToolUse / PostToolUseFailure hook on Bash that
# records each test run (agent, pass or fail, code hash) for scripts/commit-guard.sh's tests-proven.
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
  for b in main-work sparkle/admin; do
    R3=$(on_branch "$b")
    fire PostToolUse "npm test" "$R3"
    OUTPUT=$(runs "$R3"); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "a run on $b was recorded" "$OUTPUT"
  done

t "a run on a bug-hunt branch is recorded under the slug bug-hunt-<date>, and a leading GATE=1 word stays in the command"
  RH=$(on_branch sparkle/bug-hunt-2026-11-17)
  fire PostToolUseFailure "cd \"$RH\" && DEMO_BUGHUNT=1 pytest -k bughunt" "$TEST_TMP"
  fire PostToolUse "cd \"$RH\" && pytest" "$TEST_TMP"
  OUTPUT=$(runs "$RH" | awk -F'\t' '{print $3 "|" $4 "|" $6}' | tr '\n' ' '); STATUS=$?
  expect_out "bug-hunt-2026-11-17|fail|cd \"$RH\" && DEMO_BUGHUNT=1 pytest -k bughunt bug-hunt-2026-11-17|pass|cd \"$RH\" && pytest"

t "a run on a hunter's area branch records under its own longer slug; a run on a docs-review branch is not recorded"
  RA=$(on_branch sparkle/bug-hunt-2026-11-17-src-api)
  fire PostToolUse "pytest" "$RA"
  OUTPUT=$(runs "$RA" | awk -F'\t' '{print $3}'); STATUS=$?
  expect_out "bug-hunt-2026-11-17-src-api"
  RD=$(on_branch sparkle/docs-review-2026-11-17)
  fire PostToolUse "pytest" "$RD"
  OUTPUT=$(runs "$RD"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a run on a docs-review branch was recorded" "$OUTPUT"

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

# The TDD agent reads its own file, not the build steps: the Chronium run piped every test command
# into tail or grep, so this hook recorded none and commit-guard's tests-proven would have refused the commit. The agent
# file carries the rule, and its example runs here, through the hook, from another cwd.
t "the TDD agent is told to run each test command on its own, and its log-file example is recorded"
  TDD="$ROOT/agents/build-tdd-agent.md"
  OUTPUT=$(tr -d '\r' < "$TDD" | tr '\n' ' ' | tr -s ' ')
  expect_out 'Run each test command on its own: nothing piped after it (no `| tail`, `| grep` or `| tee`), no `;`, `||` or `&`, and not in the background.'
  expect_out 'a redirect into a missing folder fails before any test runs'
  ex=$(tr -d '\r' < "$TDD" | awk '/^## Running the tests/ { s = 1 } s && f { print; exit } s && /^```bash/ { f = 1 }')
  [ -n "$ex" ] && _ok || _no "no bash example under § Running the tests in $TDD"
  R5b=$(on_branch fix/greet); mkdir -p "$R5b/.claude-logs"; : > "$R5b/App.Tests.csproj"
  fire PostToolUseFailure "${ex//\[WORKTREE_PATH\]/$R5b}" "$TEST_TMP" sparkle:build-tdd-agent
  OUTPUT=$(runs "$R5b" | awk -F'\t' '{print $2 "|" $3 "|" $4}'); STATUS=$?
  expect_out "build-tdd-agent|greet|fail"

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

# with_profile <repo> <test command> -- a profile.md whose § Commands Test block is <test command>.
with_profile() {
  mkdir -p "$1/.sparkle"
  printf '# Profile\n\n## Commands\n### Test\n```bash\n%s\n```\n' "$2" > "$1/.sparkle/profile.md"
}

t "BUG-301: the profile's prefix keeps its option words -- 'python manage.py check', 'pnpm install', 'node scripts/seed.js' are no test runs"
  R14=$(on_branch feat/greet)
  with_profile "$R14" "python -m pytest"; fire PostToolUse "python manage.py check" "$R14"
  with_profile "$R14" "pnpm --filter web test"; fire PostToolUse "pnpm install" "$R14"
  with_profile "$R14" "node --test"; fire PostToolUse "node scripts/seed.js" "$R14"
  OUTPUT=$(runs "$R14"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a command of the profile's program that runs no test was recorded" "$OUTPUT"

t "BUG-301: a profile prefix of program and wrapper words only is not used: 'python -m <module>', 'npm run <script>', 'make <target>'"
  R15=$(on_branch feat/greet)
  with_profile "$R15" "python -m <module>"; fire PostToolUse "python -m http.server" "$R15"
  with_profile "$R15" "npm run <script>"; fire PostToolUse "npm run build" "$R15"
  with_profile "$R15" "make <target>"; fire PostToolUse "make install" "$R15"
  OUTPUT=$(runs "$R15"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a bare program prefix made a non-test command a test run" "$OUTPUT"

t "the profile's prefix leaves out leading NAME=value words and a trailing -- before a placeholder"
  R20=$(on_branch feat/greet)
  with_profile "$R20" "CI=1 make check <files>"; fire PostToolUse "make check FILES=greet.py" "$R20"
  with_profile "$R20" "./run-tests.sh -- <files>"; fire PostToolUse "./run-tests.sh" "$R20"
  OUTPUT=$(runs "$R20" | awk -F'\t' '{print $4 "|" $6}' | tr '\n' ' '); STATUS=0
  expect_out "pass|make check FILES=greet.py pass|./run-tests.sh"

# The ratchet for BUG-301: for each common real-world profile Test command, the command itself is
# recorded, and `<program> install` and `<program> --version` never are.
t "BUG-301 ratchet: for common profile Test commands, '<program> install' and '<program> --version' are never recorded"
  R16=$(on_branch feat/greet)
  rows=0
  while IFS= read -r tc; do
    [ -n "$tc" ] || continue
    rows=$((rows + 1))
    with_profile "$R16" "$tc"
    read -r -a ws <<< "$tc"; i=0
    while [[ ${ws[$i]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do i=$((i + 1)); done
    prog=${ws[$i]}
    fire PostToolUse "$prog install" "$R16"
    fire PostToolUse "$prog --version" "$R16"
    fire PostToolUse "${tc//<files>/src/a.test.ts}" "$R16"
  done <<'TABLE'
python -m pytest
python3 -m pytest tests/unit
py -m pytest <files>
pnpm --filter web test
pnpm -r test
npm -w api test
npm test -- <files>
yarn --cwd api test
yarn test
node --test
node --test <files>
bun test
deno test -A
dotnet test --no-build
go test ./...
cargo test --workspace
./gradlew --offline test
mvn -q test
make test
uv run pytest
poetry run pytest -x
npx jest --ci
npx vitest run
bundle exec rspec
CI=1 npm run test:ci
TABLE
  OUTPUT=$(runs "$R16" | cut -f6 | grep -E ' (install|--version)$'); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a program's install or --version was recorded as a test run" "$OUTPUT"
  OUTPUT=$(runs "$R16" | wc -l | tr -d ' ')
  [ "$OUTPUT" = "$rows" ] && _ok || _no "each of the $rows profile commands should be recorded once, got $OUTPUT" "$(runs "$R16" | cut -f6)"

t "BUG-302: a pytest run that ran no test is no RED: exit 5 (none collected), exit 4 (a path that does not exist yet)"
  R17=$(on_branch feat/greet)
  fire PostToolUseFailure "pytest -k new_feature" "$R17" "" '{"error":"Exit code 5\n=== 3 deselected in 0.01s ==="}'
  fire PostToolUseFailure "python -m pytest tests/test_new.py" "$R17" "" '{"error":"Exit code 4\nERROR: file or directory not found: tests/test_new.py"}'
  OUTPUT=$(runs "$R17"); STATUS=0
  [ -z "$OUTPUT" ] && _ok || _no "a pytest run that ran no test was recorded" "$OUTPUT"

t "control: a pytest run whose tests failed (exit 1), and another runner's exit 4, are each a RED"
  R18=$(on_branch feat/greet)
  fire PostToolUseFailure "pytest -k new_feature" "$R18" "" '{"error":"Exit code 1\n=== 1 failed in 0.02s ==="}'
  fire PostToolUseFailure "npx jest" "$R18" "" '{"error":"Exit code 4"}'
  OUTPUT=$(runs "$R18" | awk -F'\t' '{print $4 "|" $6}' | tr '\n' ' '); STATUS=0
  expect_out "fail|pytest -k new_feature fail|npx jest"

t "CR-1: a runner asked to print, not run, its tests is no test run: --version, --help, --collect-only, --co, --listTests, --list-tests"
  R19=$(on_branch feat/greet)
  fire PostToolUseFailure "pytest" "$R19"
  for c in "pytest --version" "pytest --collect-only -q" "python -m pytest --co" "npx jest --listTests" \
           "dotnet test --list-tests" "npm test -- --help"; do
    fire PostToolUse "$c" "$R19"
  done
  OUTPUT=$(runs "$R19" | awk -F'\t' '{print $4}' | tr '\n' ' '); STATUS=0
  [ "$OUTPUT" = "fail " ] && _ok || _no "only the failing pytest run should be recorded" "$(runs "$R19" | cut -f4,6)"
