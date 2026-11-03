#!/usr/bin/env bash
# Tests for scripts/worktree-setup.sh — the deterministic worktree-creation
# gate that replaces the freehand `mkdir -p`/`git worktree add` construction
# the build-git-setup agent used to have the model do by hand. That agent is
# gone (v16.3.3); commands/build.md Step 0.5b now calls the script itself.
#
# Pure exit-code-and-stdout testing against real throwaway repos, same
# convention as tests/scripts/commit-guard.test.sh. No mocking.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

run_setup() {
  OUTPUT=$(bash "$WORKTREE_SETUP" "$@" 2>&1)
  STATUS=$?
}

# ---------------------------------------------------------------------------
# Usage and error paths (exit 2)
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_setup
  expect_exit 2
  expect_out "usage"

t "usage: missing branch exits 2"
  repo=$(mk_repo)
  wtroot="$TEST_TMP/wt-missing-branch"
  run_setup "$repo" "$wtroot"
  expect_exit 2
  expect_out "usage"

t "usage: too many arguments exits 2"
  run_setup "$repo" "$wtroot" "feature/x" "origin/main" "extra"
  expect_exit 2
  expect_out "too many arguments"

t "usage: a branch argument that looks like a flag is rejected"
  run_setup "$repo" "$wtroot" "--force"
  expect_exit 2
  expect_out "looks like a flag"

t "usage: a non-git repo path exits 2"
  run_setup "$TEST_TMP" "$wtroot" "feature/x"
  expect_exit 2
  expect_out "not a git repository"

t "usage: a base-ref not prefixed with origin/ is rejected — never branch off local main"
  run_setup "$repo" "$wtroot" "feature/brand-new" "main"
  expect_exit 2
  expect_out "must start with 'origin/'"

t "usage: branch exists nowhere and no base-ref given exits 2"
  run_setup "$repo" "$wtroot" "feature/nowhere"
  expect_exit 2
  expect_out "exists neither locally nor on origin"

# ---------------------------------------------------------------------------
# Case 1: branch already exists locally
# ---------------------------------------------------------------------------

t "an existing local branch gets a worktree, and prints WORKTREE_PATH/BRANCH"
  repo=$(mk_repo)
  git -C "$repo" branch feature/local-exists
  wtroot="$TEST_TMP/wt-local"
  run_setup "$repo" "$wtroot" "feature/local-exists"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot/feature-local-exists"
  expect_out "BRANCH=feature/local-exists"

t "the worktree directory actually exists and is checked out to the branch"
  OUTPUT=$(git -C "$wtroot/feature-local-exists" symbolic-ref --short HEAD 2>&1)
  STATUS=$([ "$OUTPUT" = "feature/local-exists" ] && echo 0 || echo 1)
  expect_exit 0

t "a slash in the branch name is flattened to a dash in the worktree directory name"
  repo2=$(mk_repo)
  git -C "$repo2" branch task/deep/nested-slug
  wtroot2="$TEST_TMP/wt-slash"
  run_setup "$repo2" "$wtroot2" "task/deep/nested-slug"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot2/task-deep-nested-slug"

t "the worktree root is created if missing"
  OUTPUT=""
  STATUS=$([ -d "$wtroot2" ] && echo 0 || echo 1)
  expect_exit 0

t "requesting the same branch's worktree a second time fails (exit 1), and reports git's own error"
  repo3=$(mk_repo)
  git -C "$repo3" branch feature/dup
  wtroot3="$TEST_TMP/wt-dup"
  run_setup "$repo3" "$wtroot3" "feature/dup"
  expect_exit 0
  run_setup "$repo3" "$wtroot3" "feature/dup"
  expect_exit 1

# ---------------------------------------------------------------------------
# Case 2: branch exists only on origin
# ---------------------------------------------------------------------------

t "a branch that exists only on origin gets a local worktree tracking it"
  bare=$(mktemp -d "$TEST_TMP/bare.XXXXXX")
  git init -q --bare "$bare"
  origin_seed=$(mk_repo)
  git -C "$origin_seed" remote add origin "$bare"
  git -C "$origin_seed" push -q origin HEAD:refs/heads/main
  git -C "$bare" symbolic-ref HEAD refs/heads/main
  git -C "$origin_seed" checkout -qb feature/remote-only
  echo remote-content > "$origin_seed/remote.txt"
  git -C "$origin_seed" add -A
  git -C "$origin_seed" commit -qm "remote-only branch"
  git -C "$origin_seed" push -q origin feature/remote-only

  clone=$(mktemp -d "$TEST_TMP/clone.XXXXXX")
  git clone -q "$bare" "$clone/repo"
  wtroot4="$TEST_TMP/wt-remote"
  run_setup "$clone/repo" "$wtroot4" "feature/remote-only"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feature-remote-only"

t "the new local branch tracks the remote content"
  OUTPUT=""
  STATUS=$([ -f "$wtroot4/feature-remote-only/remote.txt" ] && echo 0 || echo 1)
  expect_exit 0

# ---------------------------------------------------------------------------
# Case 3: branch exists nowhere — cut fresh from an origin/* base-ref
# ---------------------------------------------------------------------------

t "a brand-new branch is cut from the given origin/<base> ref"
  run_setup "$clone/repo" "$wtroot4" "feature/brand-new-from-base" "origin/main"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feature-brand-new-from-base"
  expect_out "BRANCH=feature/brand-new-from-base"

t "local branch existence wins over a supplied base-ref — case 1 takes precedence over case 3"
  git -C "$clone/repo" branch feature/already-local
  run_setup "$clone/repo" "$wtroot4" "feature/already-local" "origin/main"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feature-already-local"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-06  worktree-setup.sh:74
#
# The worktree path is the branch name with '/' replaced by '-', which is not
# injective: feature/add-auth and feature-add-auth both flatten to
# feature-add-auth. The second worktree cannot be created, and the failure
# surfaces as git's opaque "already exists" rather than a name collision.
# ---------------------------------------------------------------------------

t "BUG-06: two distinct branches get two distinct worktree paths"
  repo=$(mk_repo "worktree")
  git -C "$repo" branch "feature/add-auth" >/dev/null 2>&1
  git -C "$repo" branch "feature-add-auth" >/dev/null 2>&1
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feature/add-auth"
  first="$OUTPUT"
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feature-add-auth"
  expect_exit 0
  expect_no_out "already exists"
