#!/usr/bin/env bash
# Repro cases for hooks/test-run-record.sh, the record scripts/commit-guard.sh C10 reads to show a
# phase's tests went RED and then GREEN. Found by the 2026-11-13 bug hunt; not fixed yet. Gated
# by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
HOOK="$ROOT/hooks/test-run-record.sh"

# payload <event> <command> <cwd> [error text] -- one hook payload, as tests/hooks/test-run-record.test.sh builds it.
payload() {
  jq -cn --arg e "$1" --arg c "$2" --arg d "$3" --arg err "${4:-Exit code 1}" '
    {hook_event_name:$e, tool_name:"Bash", tool_input:{command:$c}, cwd:$d}
    + (if $e == "PostToolUseFailure" then {error:$err} else {tool_response:{stdout:"", stderr:"", interrupted:false}} end)'
}
fire() { OUTPUT=$(payload "$@" | bash "$HOOK" 2>&1); STATUS=$?; }
runs() { cat "$1/.git/sparkle-test-runs.log" 2>/dev/null; }
on_branch() {
  local repo
  repo=$(mk_repo)
  git -C "$repo" checkout -qb "$1"
  printf 'def greet(): pass\n' > "$repo/greet.py"
  printf '%s' "$repo"
}
# with_profile <repo> <test command> -- a profile.md whose § Commands Test block is <test command>.
with_profile() {
  mkdir -p "$1/.sparkle"
  printf '# Profile\n\n## Commands\n### Test\n```bash\n%s\n```\n' "$2" > "$1/.sparkle/profile.md"
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): with that same profile, the profile's own test command is recorded.
# ---------------------------------------------------------------------------------------------
t "control: with profile Test 'python -m pytest', a 'python -m pytest' run is recorded"
  RC=$(on_branch feat/greet)
  with_profile "$RC" "python -m pytest"
  fire PostToolUse "python -m pytest" "$RC"
  OUTPUT=$(runs "$RC" | awk -F'\t' '{print $4 "|" $6}'); STATUS=0
  expect_out "pass|python -m pytest"

# ---------------------------------------------------------------------------------------------
# BUG-301  hooks/test-run-record.sh trr_profile_prefixes (lines ~143-163)
#
# Each profile test command is cut at its first option word (`-*`) to make a prefix, and any
# command that starts with the prefix counts as a test run. When the option comes straight after
# the program -- `python -m pytest`, `node --test`, `pnpm --filter web test`, `npm -w api test`,
# `yarn --cwd api test` -- the prefix is the bare program name, so EVERY command of that program
# is a test run: `python manage.py check`, `pnpm install`, `node scripts/x.js`. A passing one
# after a failing test run is recorded as GREEN on the current code, and C10 passes a commit
# whose tests are red.
# ---------------------------------------------------------------------------------------------
t "BUG-301: profile Test 'python -m pytest' -- 'python manage.py check' is not a test run"
  if bug_gate "BUG-301"; then
    R1=$(on_branch feat/greet)
    with_profile "$R1" "python -m pytest"
    fire PostToolUse "python manage.py check" "$R1"
    OUTPUT=$(runs "$R1"); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "a python command that runs no test was recorded as a test run" "$OUTPUT"
  fi

t "BUG-301: profile Test 'pnpm --filter web test' -- 'pnpm install' is not a test run"
  if bug_gate "BUG-301"; then
    R2=$(on_branch feat/greet)
    with_profile "$R2" "pnpm --filter web test"
    fire PostToolUse "pnpm install" "$R2"
    OUTPUT=$(runs "$R2"); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "pnpm install was recorded as a test run" "$OUTPUT"
  fi

t "BUG-301: profile Test 'node --test' -- 'node scripts/seed.js' is not a test run"
  if bug_gate "BUG-301"; then
    R3=$(on_branch feat/greet)
    with_profile "$R3" "node --test"
    fire PostToolUse "node scripts/seed.js" "$R3"
    OUTPUT=$(runs "$R3"); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "node scripts/seed.js was recorded as a test run" "$OUTPUT"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-302  hooks/test-run-record.sh, the PostToolUseFailure branch (lines ~66-70)
#
# Every `Exit code 1-9` is recorded as `fail`, so a run that ran no test at all is a RED: pytest
# exits 5 when it collected no tests and 4 on a usage error such as a test path that does not
# exist yet (https://docs.pytest.org/en/stable/reference/exit-codes.html). A TDD agent that runs
# `pytest -k new_feature` before writing the test, then writes the test and the code together,
# gets "a failing run before a passing one" and C10 passes a phase whose new test never failed.
# The invariant: a pytest run that exited 4 or 5 is not recorded as a failing test run.
# ---------------------------------------------------------------------------------------------
t "BUG-302: 'pytest -k new_feature' that collected no tests (exit 5) is not a RED"
  if bug_gate "BUG-302"; then
    R4=$(on_branch feat/greet)
    fire PostToolUseFailure "pytest -k new_feature" "$R4" $'Exit code 5\n=== 3 deselected in 0.01s ==='
    OUTPUT=$(runs "$R4" | awk -F'\t' '$4 == "fail"'); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "a run that collected no tests was recorded as a failing test run" "$OUTPUT"
  fi

t "BUG-302: 'pytest tests/test_new.py' before the file exists (exit 4) is not a RED"
  if bug_gate "BUG-302"; then
    R5=$(on_branch feat/greet)
    fire PostToolUseFailure "pytest tests/test_new.py" "$R5" $'Exit code 4\nERROR: file or directory not found: tests/test_new.py'
    OUTPUT=$(runs "$R5" | awk -F'\t' '$4 == "fail"'); STATUS=0
    [ -z "$OUTPUT" ] && _ok || _no "a pytest usage error was recorded as a failing test run" "$OUTPUT"
  fi

t "control: a pytest run whose tests failed (exit 1) is a RED"
  R6=$(on_branch feat/greet)
  fire PostToolUseFailure "pytest -k new_feature" "$R6" $'Exit code 1\n=== 1 failed in 0.02s ==='
  OUTPUT=$(runs "$R6" | awk -F'\t' '{print $4}'); STATUS=0
  expect_out "fail"
