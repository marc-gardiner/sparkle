#!/usr/bin/env bash
# Tests for scripts/worktree-setup.sh — the deterministic worktree-creation
# gate that replaces the freehand `mkdir -p`/`git worktree add` construction
# the build-git-setup agent used to have the model do by hand. That agent is
# gone (v16.3.3); commands/build.md § Create the worktree now calls the script itself.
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
  run_setup "$repo" "$wtroot" "feat/x" "origin/main" "extra"
  expect_exit 2
  expect_out "too many arguments"

t "usage: a branch argument that looks like a flag is rejected"
  run_setup "$repo" "$wtroot" "--force"
  expect_exit 2
  expect_out "looks like a flag"

t "usage: a non-git repo path exits 2"
  run_setup "$TEST_TMP" "$wtroot" "feat/x"
  expect_exit 2
  expect_out "not a git repository"

t "usage: a base-ref not prefixed with origin/ is rejected — never branch off local main"
  run_setup "$repo" "$wtroot" "feat/brand-new" "main"
  expect_exit 2
  expect_out "must start with 'origin/'"

t "a branch that is not a task branch is refused: worktrees are for <type>/<slug> only"
  for b in feature/x wip/x sparkle/admin sparkle/ignite main; do
    git -C "$repo" branch "$b" >/dev/null 2>&1
    run_setup "$repo" "$wtroot" "$b"
    expect_exit 2
    expect_out "is not a task branch"
  done

t "every task-branch prefix is accepted (control)"
  for p in fix refactor docs chore; do
    git -C "$repo" branch "$p/ok" >/dev/null 2>&1
    run_setup "$repo" "$wtroot" "$p/ok"
    expect_exit 0
    expect_out "BRANCH=$p/ok"
  done

t "usage: branch exists nowhere and no base-ref given exits 2"
  run_setup "$repo" "$wtroot" "feat/nowhere"
  expect_exit 2
  expect_out "exists neither locally nor on origin"

# ---------------------------------------------------------------------------
# Case 1: branch already exists locally
# ---------------------------------------------------------------------------

t "an existing local branch gets a worktree, and prints WORKTREE_PATH/BRANCH"
  repo=$(mk_repo)
  git -C "$repo" branch feat/local-exists
  wtroot="$TEST_TMP/wt-local"
  run_setup "$repo" "$wtroot" "feat/local-exists"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot/feat-local-exists"
  expect_out "BRANCH=feat/local-exists"

t "the worktree directory actually exists and is checked out to the branch"
  OUTPUT=$(git -C "$wtroot/feat-local-exists" symbolic-ref --short HEAD 2>&1)
  STATUS=$([ "$OUTPUT" = "feat/local-exists" ] && echo 0 || echo 1)
  expect_exit 0

t "a slash in the branch name is flattened to a dash in the worktree directory name"
  repo2=$(mk_repo)
  git -C "$repo2" branch feat/deep/nested-slug
  wtroot2="$TEST_TMP/wt-slash"
  run_setup "$repo2" "$wtroot2" "feat/deep/nested-slug"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot2/feat-deep-nested-slug"

t "the worktree root is created if missing"
  OUTPUT=""
  STATUS=$([ -d "$wtroot2" ] && echo 0 || echo 1)
  expect_exit 0

t "requesting the same branch's worktree a second time fails (exit 1), and reports git's own error"
  repo3=$(mk_repo)
  git -C "$repo3" branch feat/dup
  wtroot3="$TEST_TMP/wt-dup"
  run_setup "$repo3" "$wtroot3" "feat/dup"
  expect_exit 0
  run_setup "$repo3" "$wtroot3" "feat/dup"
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
  git -C "$origin_seed" checkout -qb feat/remote-only
  echo remote-content > "$origin_seed/remote.txt"
  git -C "$origin_seed" add -A
  git -C "$origin_seed" commit -qm "remote-only branch"
  git -C "$origin_seed" push -q origin feat/remote-only

  clone=$(mktemp -d "$TEST_TMP/clone.XXXXXX")
  git clone -q "$bare" "$clone/repo"
  wtroot4="$TEST_TMP/wt-remote"
  run_setup "$clone/repo" "$wtroot4" "feat/remote-only"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feat-remote-only"

t "the new local branch tracks the remote content"
  OUTPUT=""
  STATUS=$([ -f "$wtroot4/feat-remote-only/remote.txt" ] && echo 0 || echo 1)
  expect_exit 0

# ---------------------------------------------------------------------------
# Case 3: branch exists nowhere — cut fresh from an origin/* base-ref
# ---------------------------------------------------------------------------

t "a brand-new branch is cut from the given origin/<base> ref"
  run_setup "$clone/repo" "$wtroot4" "feat/brand-new-from-base" "origin/main"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feat-brand-new-from-base"
  expect_out "BRANCH=feat/brand-new-from-base"

t "local branch existence wins over a supplied base-ref — case 1 takes precedence over case 3"
  git -C "$clone/repo" branch feat/already-local
  run_setup "$clone/repo" "$wtroot4" "feat/already-local" "origin/main"
  expect_exit 0
  expect_out "WORKTREE_PATH=$wtroot4/feat-already-local"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-06  worktree-setup.sh:74
#
# The worktree path is the branch name with '/' replaced by '-', which is not
# injective: feat/add-auth and feat/add/auth both flatten to
# feat-add-auth. The second worktree cannot be created, and the failure
# surfaces as git's opaque "already exists" rather than a name collision.
# ---------------------------------------------------------------------------

t "BUG-06: two distinct branches get two distinct worktree paths"
  repo=$(mk_repo "worktree")
  git -C "$repo" branch "feat/add-auth" >/dev/null 2>&1
  git -C "$repo" branch "feat/add/auth" >/dev/null 2>&1
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feat/add-auth"
  run_cmd bash "$WORKTREE_SETUP" "$repo" "$TEST_TMP/wt-$$" "feat/add/auth"
  expect_exit 0
  expect_no_out "already exists"

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the gate as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it.

WS="$WORKTREE_SETUP"

# ---------------------------------------------------------------------------
# BUG-109  scripts/worktree-setup.sh:88-109
#
# The worktree root is used two ways: `[ -e ]` and `mkdir -p` resolve it
# against the CALLER's directory, while `git -C <repo> worktree add` resolves
# it against <repo>. A root that is not absolute -- including a literal `~/...`,
# which is what commands/build.md § Create the worktree's `"<worktree_root>"` produces when
# the config default `~/sparkle-wt/<repo-slug>/` is pasted inside double quotes --
# creates the worktree under <repo>/~/..., an empty directory under the
# caller's cwd, and prints a WORKTREE_PATH that names neither. Either expanding
# `~` and absolutising the root, or refusing a non-absolute root (exit 2), is a
# correct fix; what is wrong is exit 0 with a path that is not the worktree.
# ---------------------------------------------------------------------------

# ws_from <cwd> <args>... -- runs worktree-setup.sh from <cwd> with HOME pointed
# into the scratch dir, so a fix that expands `~` never writes into the real HOME.
ws_from() {
  local cwd="$1"; shift
  OUTPUT=$(cd "$cwd" && HOME="$TEST_TMP/home" bash "$WS" "$@" 2>&1)
  STATUS=$?
}

# expect_usable_worktree <branch> -- exit 2 (refused) passes; exit 0 must print a
# WORKTREE_PATH that, read from the caller's directory, is a checkout of <branch>.
expect_usable_worktree() {
  local wp got
  if [ "$STATUS" -eq 2 ]; then expect_exit 2; return; fi
  expect_exit 0
  wp=$(printf '%s\n' "$OUTPUT" | sed -n 's/^WORKTREE_PATH=//p')
  got=$(cd "$CALLER" && git -C "$wp" branch --show-current 2>/dev/null)
  STATUS=0 OUTPUT="WORKTREE_PATH=$wp is on branch '${got:-<not a worktree>}'"
  expect_out "is on branch '$1'"
}

t "BUG-109: a literal '~/' worktree root yields a WORKTREE_PATH that is the worktree (or is refused)"
  R=$(mk_repo); git -C "$R" branch feat/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  # shellcheck disable=SC2088  # the literal tilde IS the input under test
  ws_from "$CALLER" "$R" '~/sparkle-wt/demo' feat/x
  expect_usable_worktree feat/x

t "BUG-109: a relative worktree root yields a WORKTREE_PATH that is the worktree (or is refused)"
  R=$(mk_repo); git -C "$R" branch feat/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  ws_from "$CALLER" "$R" wt feat/x
  expect_usable_worktree feat/x

t "BUG-109 control: an absolute worktree root yields the worktree"
  R=$(mk_repo); git -C "$R" branch feat/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  ws_from "$CALLER" "$R" "$TEST_TMP/wt-abs" feat/x
  expect_usable_worktree feat/x

t "BUG-109: a literal '~/' worktree root is expanded to \$HOME, not resolved against the caller"
  R=$(mk_repo); git -C "$R" branch feat/x
  CALLER=$(mktemp -d "$TEST_TMP/caller.XXXXXX"); mkdir -p "$TEST_TMP/home"
  # shellcheck disable=SC2088  # the literal tilde IS the input under test
  ws_from "$CALLER" "$R" '~/sparkle-wt/tilde' feat/x
  expect_exit 0
  expect_out "WORKTREE_PATH=$TEST_TMP/home/sparkle-wt/tilde/feat-x"

# ---------------------------------------------------------------------------
# BUG-420: a new task branch cut from origin/<base> must not track it, or a plain push from the
# task aims at the base branch (and the "[origin/<branch>: gone]" stale signal never fires)
# ---------------------------------------------------------------------------

# mk_origin -- R, a clone whose origin is a bare repo with one commit on main; RD, their folder.
mk_origin() {
  local d
  d=$(mktemp -d "$TEST_TMP/o.XXXXXX")
  git init -q --bare -b main "$d/origin.git"
  git init -q -b main "$d/work"
  git -C "$d/work" config user.email t@example.com
  git -C "$d/work" config user.name t
  git -C "$d/work" commit -q --allow-empty -m init
  git -C "$d/work" remote add origin "$d/origin.git"
  git -C "$d/work" push -q -u origin main 2>/dev/null
  git -C "$d/work" remote set-head origin main >/dev/null 2>&1
  R="$d/work"; RD="$d"
}

t "BUG-420: a new task branch cut from origin/main does not track origin/main"
  mk_origin
  run_setup "$R" "$RD/wt" fix/login origin/main
  expect_exit 0
  up=$(git -C "$R" config --get branch.fix/login.merge)
  [ "$up" != "refs/heads/main" ] && _ok || _no "fix/login's upstream is $up (origin/main)"

t "BUG-420: a plain push from that task, with push.default=upstream, never moves origin/main"
  mk_origin
  run_setup "$R" "$RD/wt" fix/push origin/main
  before=$(git -C "$RD/origin.git" rev-parse main)
  git -C "$RD/wt/fix-push" commit -q --allow-empty -m "task work"
  git -C "$RD/wt/fix-push" -c push.default=upstream push -q >/dev/null 2>&1
  after=$(git -C "$RD/origin.git" rev-parse main)
  [ "$before" = "$after" ] && _ok || _no "origin/main moved to the task commit"

t "BUG-420: a push with -u gives the branch its own upstream"
  git -C "$RD/wt/fix-push" push -q -u origin fix/push >/dev/null 2>&1
  [ "$(git -C "$R" config --get branch.fix/push.merge)" = "refs/heads/fix/push" ] && _ok \
    || _no "upstream is '$(git -C "$R" config --get branch.fix/push.merge)'"

t "BUG-420: a branch that exists only on origin keeps tracking its own origin branch"
  mk_origin
  git -C "$R" push -q origin main:refs/heads/fix/remote-only 2>/dev/null
  git -C "$R" fetch -q origin
  run_setup "$R" "$RD/wt" fix/remote-only
  expect_exit 0
  [ "$(git -C "$R" config --get branch.fix/remote-only.merge)" = "refs/heads/fix/remote-only" ] \
    && _ok || _no "upstream is '$(git -C "$R" config --get branch.fix/remote-only.merge)'"
