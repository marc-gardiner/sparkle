#!/usr/bin/env bash
# Tests for scripts/quality-ci-verdict.sh, the step the generated CI's sparkle-verdict job runs
# (ROADMAP.md Phase 87, Wave 3c; docs/quality-programme-design.md § 34).
#
# Each case builds what a pull request's runner holds: an upstream repo with the metadata
# branch, and a clone of it checked out detached at the pull request's head, with no local
# branch, as actions/checkout leaves a pull_request run. The script finds the task file the
# pull request adds or changes and runs scripts/quality-profile.sh --verdict. Most cases run a
# copy of the script beside a stub quality-profile.sh that prints the arguments it was given,
# so the case reads exactly what the verdict was asked; the last runs the real profile.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# A copy of the script, with the real metadata-branch reader and a stub profile.
SP=$(mktemp -d "$TEST_TMP/sparkle.XXXXXX")
mkdir -p "$SP/scripts/lib"
cp "$REPO_ROOT/scripts/quality-ci-verdict.sh" "$SP/scripts/"
cp "$REPO_ROOT/scripts/lib/metadata-branch.sh" "$SP/scripts/lib/"
cp "$REPO_ROOT/scripts/lib/readings.sh" "$SP/scripts/lib/"
cat > "$SP/scripts/quality-profile.sh" <<'EOF'
printf 'profile:'; printf ' %s' "$@"; printf '\n'
exit "${STUB_EXIT:-0}"
EOF
VERDICT="$SP/scripts/quality-ci-verdict.sh"

# new_pr -- an upstream repo whose main holds a task file already, and a clone of it on a pull
# request branch, detached, with its local main deleted; sets UP and PR.
new_pr() {
  UP=$(mk_repo up)
  git -C "$UP" branch -qM main
  mkdir -p "$UP/.sparkle/tasks"
  printf 'old\n' > "$UP/.sparkle/tasks/old.md"
  git -C "$UP" add -A && git -C "$UP" commit -qm "a task on main"
  PR=$(mktemp -d "$TEST_TMP/pr.XXXXXX")
  git clone -q -c core.autocrlf=false "$UP" "$PR"
  git -C "$PR" config user.email "test@example.invalid"
  git -C "$PR" config user.name "Sparkle Test"
  git -C "$PR" config core.autocrlf false
  git -C "$PR" checkout -qb pr
}

# pr_commit <path>... -- write each path in the PR clone and commit them.
pr_commit() {
  local p
  for p in "$@"; do mkdir -p "$PR/$(dirname "$p")"; printf 'new\n' > "$PR/$p"; done
  git -C "$PR" add -A && git -C "$PR" commit -qm "pr"
}

# runner -- detach at the PR head and drop every local branch, as a pull_request run has it.
runner() {
  git -C "$PR" checkout -q --detach
  git -C "$PR" branch -qD pr main
}

# run_v <args>... -- run the script from the PR clone's root, with the run's date as the
# generated step passes it (§ 45). run_v_bare passes only what it is given.
run_v() { OUTPUT=$(cd "$PR" && bash "$VERDICT" "$@" --as-of 2026-11-07 2>&1); STATUS=$?; }
run_v_bare() { OUTPUT=$(cd "$PR" && bash "$VERDICT" "$@" 2>&1); STATUS=$?; }

main_id() { git -C "$UP" rev-parse main; }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: --ref and --base are both needed"
  new_pr; runner
  run_v --ref main
  expect_exit 2
  expect_out "usage:"

t "usage: an override flag is refused"
  new_pr; runner
  run_v --ref main --base main --force
  expect_exit 2
  expect_out "no override flags"

t "usage: a metadata branch the checkout does not have names fetch-depth"
  new_pr; runner
  run_v --ref nope --base main
  expect_exit 2
  expect_out "metadata branch 'nope' not found"
  expect_out "fetch-depth: 0"

t "usage: a base branch the checkout does not have names fetch-depth"
  new_pr; runner
  run_v --ref main --base nope
  expect_exit 2
  expect_out "base branch 'nope' not found"

# ---------------------------------------------------------------------------
# Finding the pull request's task file
# ---------------------------------------------------------------------------

t "task file: one added task file is laid over the metadata branch as --task"
  new_pr; pr_commit .sparkle/tasks/new.md src/app.js; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "task file .sparkle/tasks/new.md"
  expect_out "profile: --ref $(main_id) --verdict --task .sparkle/tasks/new.md"

t "task file: a changed task file counts too"
  new_pr; pr_commit .sparkle/tasks/old.md; runner
  run_v --ref main --base main
  expect_out "profile: --ref $(main_id) --verdict --task .sparkle/tasks/old.md"

t "task file: none changed gives no --task, and says so"
  new_pr; pr_commit src/app.js; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "adds or changes no task file"
  expect_out "profile: --ref $(main_id) --verdict"
  expect_no_out "--task"

t "task file: a deleted task file is not one"
  new_pr; git -C "$PR" rm -q .sparkle/tasks/old.md; git -C "$PR" commit -qm rm; runner
  run_v --ref main --base main
  expect_no_out "--task"

t "task file: two give no --task, and both are named"
  new_pr; pr_commit .sparkle/tasks/a.md .sparkle/tasks/b.md; runner
  run_v --ref main --base main
  expect_out "adds or changes 2 task files"
  expect_out "  .sparkle/tasks/a.md"
  expect_out "  .sparkle/tasks/b.md"
  expect_no_out "--task"

t "task file: a file outside .sparkle/tasks/ is not one"
  new_pr; pr_commit .sparkle/design/x.md docs/tasks/y.md; runner
  run_v --ref main --base main
  expect_no_out "--task"

t "task file: only the pull request's own changes count, not what moved on the base since"
  new_pr; pr_commit .sparkle/tasks/mine.md
  printf 'changed on main\n' > "$UP/.sparkle/tasks/old.md"
  printf 'theirs\n' > "$UP/.sparkle/tasks/theirs.md"
  git -C "$UP" add -A && git -C "$UP" commit -qm "base moves on"
  git -C "$PR" fetch -q origin; runner
  run_v --ref main --base main
  expect_out "--task .sparkle/tasks/mine.md"

# ---------------------------------------------------------------------------
# --as-of: the run's date, required and passed on (docs/quality-programme-design.md § 45)
# ---------------------------------------------------------------------------

t "as-of: without --as-of the step cannot run, rather than read a clock"
  new_pr; runner
  run_v_bare --ref main --base main
  expect_exit 2
  expect_out "usage:"
  expect_out "--as-of <YYYY-MM-DD>"

t "as-of: a date that is not real is refused"
  new_pr; runner
  run_v_bare --ref main --base main --as-of 2026-02-30
  expect_exit 2
  expect_out "is not a real date"

t "as-of control: the date is printed and handed to the profile as given"
  new_pr; runner
  run_v --ref main --base main
  expect_exit 0
  expect_out "as of 2026-11-07, the run's UTC date"
  expect_out "--verdict --as-of 2026-11-07"

# ---------------------------------------------------------------------------
# The metadata branch, and the verdict's exit code
# ---------------------------------------------------------------------------

t "metadata branch: a metadata branch other than the base is read from origin"
  new_pr
  git -C "$UP" checkout -qb meta && printf 'm\n' > "$UP/m" && git -C "$UP" add -A && git -C "$UP" commit -qm meta
  meta=$(git -C "$UP" rev-parse meta)
  git -C "$PR" fetch -q origin; pr_commit src/app.js; runner
  run_v --ref meta --base main
  expect_out "profile: --ref $meta --verdict"
  expect_out "metadata branch meta at $meta"

t "exit: the verdict's 1 is the step's 1"
  new_pr; runner
  OUTPUT=$(cd "$PR" && STUB_EXIT=1 bash "$VERDICT" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 1

t "exit: the verdict's 2 is the step's 2"
  new_pr; runner
  OUTPUT=$(cd "$PR" && STUB_EXIT=2 bash "$VERDICT" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 2

# ---------------------------------------------------------------------------
# Against the real profile
# ---------------------------------------------------------------------------

t "real profile: the commit id it is given as --ref is one quality-profile.sh accepts"
  new_pr; pr_commit src/app.js; runner
  OUTPUT=$(cd "$PR" && bash "$REPO_ROOT/scripts/quality-ci-verdict.sh" --ref main --base main --as-of 2026-11-07 2>&1); STATUS=$?
  [ "$STATUS" != 2 ] && _ok || _no "quality-profile.sh could not run (exit 2)" "$OUTPUT"
  expect_out "quality-profile:"
