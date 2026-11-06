#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 area B: the facts that decide which checks run on a phase --
# scripts/adversarial-techniques.sh (which attacks Step 8b runs) and scripts/quality-lenses.sh
# (which lenses the standards agent is handed, and which commit-guard C7 then demands).
# Gated: see gate.sh. Each case asserts the CORRECT behaviour.

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

TECH="$BUGHUNT_ROOT/scripts/adversarial-techniques.sh"
LENSES="$BUGHUNT_ROOT/scripts/quality-lenses.sh"

# --- BUG-151 ---------------------------------------------------------------------------
# The changed-line walker takes a file's path from the diff's `+++ b/<path>` line and drops the
# first two characters (`substr(p, 3)`), assuming git's a/ and b/ prefixes. A user with
# `diff.noprefix=true` (or diff.srcPrefix / diff.dstPrefix) gets `+++ <path>`, so
# `clients/stripe.py` becomes `ients/stripe.py`: no clients/ folder, no client module, and the
# contract technique is not run. The same chop hides a `spec/` or `tests/` folder, so a test
# file is read as production. The script already pins --no-color and --no-ext-diff against
# user config; the prefix is the one it missed.

# mk_contract_repo -- a baseline, then a phase commit adding a root-level clients/ module.
mk_contract_repo() {
  local d
  d=$(mk_repo tech)
  printf '# total: add up a list\n\n## Task Description\n\nSum the numbers.\n' > "$d/task.md"
  { git -C "$d" add -A; git -C "$d" commit -qm task; } >/dev/null 2>&1
  mkdir -p "$d/clients"
  printf 'def charge():\n    return 1\n' > "$d/clients/stripe.py"
  { git -C "$d" add -A; git -C "$d" commit -qm phase; } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-151: a clients/ module triggers the contract technique when the repo sets diff.noprefix"
if ! bug_gate BUG-151; then
  repo=$(mk_contract_repo)
  git -C "$repo" config diff.noprefix true
  run_cmd bash "$TECH" "$repo" "$(git -C "$repo" rev-parse HEAD~1)" "$repo/task.md"
  expect_exit 0
  expect_out "why: contract: clients/stripe.py"
fi

t "BUG-151 control: the same module triggers the contract technique with git's default prefixes"
  repo=$(mk_contract_repo)
  run_cmd bash "$TECH" "$repo" "$(git -C "$repo" rev-parse HEAD~1)" "$repo/task.md"
  expect_exit 0
  expect_out "why: contract: clients/stripe.py"

# --- BUG-154 ---------------------------------------------------------------------------
# The functional-completeness lens loads when the task has a journey design, looked up by the
# glob `<slug>-*-user-journey.md`. Slugs share prefixes (Scout splits `auth` and `auth-api`),
# so for task `auth` the glob also matches `auth-api-checkout-user-journey.md`, task auth-api's
# journey. The lens loads for `auth` against another task's journey, commit-guard C7 then
# demands it, and its evidence line is judged as if `auth` had a journey.

mk_journey_dir() {
  local d
  d=$(mktemp -d "$TEST_TMP/journey.XXXXXX")
  mkdir -p "$d/.sparkle/tasks" "$d/.sparkle/design"
  printf '# auth\n' > "$d/.sparkle/tasks/auth.md"
  printf '# auth-api\n' > "$d/.sparkle/tasks/auth-api.md"
  printf '# journey\n' > "$d/.sparkle/design/auth-api-checkout-user-journey.md"
  printf '%s' "$d"
}

# lens_line <dir> <task-slug> -- the loader's functional-completeness line for that task.
lens_line() {
  OUTPUT=$(cd "$1" && bash "$LENSES" --task ".sparkle/tasks/$2.md" src/x.py 2>&1 | grep 'functional-completeness')
  STATUS=$?
}

t "BUG-154: another task's journey design (a longer slug) does not load functional-completeness"
if ! bug_gate BUG-154; then
  d=$(mk_journey_dir)
  lens_line "$d" auth
  expect_out "skip"$'\t'"context/lenses/functional-completeness.md"
fi

t "BUG-154 control: the task's own journey design loads functional-completeness"
  d=$(mk_journey_dir)
  lens_line "$d" auth-api
  expect_out "load"$'\t'"context/lenses/functional-completeness.md"
