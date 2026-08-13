#!/usr/bin/env bash
# Deterministic worktree-creation gate — the same class of operation
# scripts/commit-guard.sh exists for, just never extended past commits (see
# ROADMAP.md Phase 2). Before this script, agents/build-git-setup-agent.md
# had the model construct `mkdir -p "${WORKTREE_ROOT}"` / `git worktree add
# "${WORKTREE_PATH}" "${BRANCH}"` freehand, every time, with
# string-interpolated paths and no check that a genuinely new branch is cut
# from `origin/<base>` rather than local `main` (branch-routing.md's stated
# invariant).
#
# Pass/fail is THIS SCRIPT'S EXIT CODE and the worktree path it prints —
# never an LLM judgment about which of the three creation paths applies.
#
# Usage:
#   worktree-setup.sh <repo> <worktree-root> <branch> [<base-ref>]
#     <repo>          absolute path to the repository (equivalent to `git -C`)
#     <worktree-root> directory worktrees live under; created if missing
#     <branch>        branch to check out into the new worktree
#     <base-ref>      only used if <branch> exists nowhere yet (new branch).
#                      MUST start with "origin/" — branch-routing.md is
#                      explicit that a new feature/task branch is cut from
#                      origin/<pr_target>, never from local main. Omit this
#                      argument when <branch> already exists (local or remote).
#
# Resolution order, matching the three cases in build-git-setup-agent.md
# Step 3a:
#   1. <branch> exists locally       -> `git worktree add <path> <branch>`
#   2. <branch> exists on origin only -> `git worktree add -b <branch> <path> origin/<branch>`
#   3. <branch> exists nowhere        -> requires <base-ref> (origin/*); creates it there
#
# On success: prints `WORKTREE_PATH=<path>` and `BRANCH=<branch>` to stdout,
# exit 0. On a `git worktree add` failure: prints git's own error, exit 1.
# On a usage error (missing args, non-origin base-ref, branch nowhere and no
# base-ref given): exit 2.
#
# There is deliberately NO override — same no-override convention as the
# rest of this file family.

set -o pipefail

REPO="${1:-}"; WORKTREE_ROOT="${2:-}"; BRANCH="${3:-}"; BASE_REF="${4:-}"

usage() {
  echo "worktree-setup.sh: usage: worktree-setup.sh <repo> <worktree-root> <branch> [<base-ref>]" >&2
  exit 2
}

[ -z "$REPO" ] && usage
[ -z "$WORKTREE_ROOT" ] && usage
[ -z "$BRANCH" ] && usage
[ $# -gt 4 ] && { echo "worktree-setup.sh: too many arguments (got $#, expected at most 4)" >&2; exit 2; }

case "$BRANCH" in
  -*) echo "worktree-setup.sh: branch '$BRANCH' looks like a flag, not a branch name" >&2; exit 2 ;;
esac

git -C "$REPO" rev-parse --show-toplevel >/dev/null 2>&1 || { echo "worktree-setup.sh: not a git repository: $REPO" >&2; exit 2; }

if [ -n "$BASE_REF" ]; then
  case "$BASE_REF" in
    origin/*) ;;
    *) echo "worktree-setup.sh: base-ref '$BASE_REF' must start with 'origin/' — a new branch is always cut from origin, never from local main (see context/branch-routing.md)" >&2; exit 2 ;;
  esac
fi

WORKTREE_PATH="${WORKTREE_ROOT}/$(printf '%s' "$BRANCH" | tr '/' '-')"

mkdir -p "$WORKTREE_ROOT" || { echo "worktree-setup.sh: could not create worktree root: $WORKTREE_ROOT" >&2; exit 1; }

OUT=""
if git -C "$REPO" show-ref --verify --quiet "refs/heads/$BRANCH"; then
  OUT=$(git -C "$REPO" worktree add "$WORKTREE_PATH" "$BRANCH" 2>&1)
elif git -C "$REPO" show-ref --verify --quiet "refs/remotes/origin/$BRANCH"; then
  OUT=$(git -C "$REPO" worktree add -b "$BRANCH" "$WORKTREE_PATH" "origin/$BRANCH" 2>&1)
elif [ -n "$BASE_REF" ]; then
  OUT=$(git -C "$REPO" worktree add -b "$BRANCH" "$WORKTREE_PATH" "$BASE_REF" 2>&1)
else
  echo "worktree-setup.sh: branch '$BRANCH' exists neither locally nor on origin, and no <base-ref> was given to create it" >&2
  exit 2
fi
STATUS=$?

if [ "$STATUS" -ne 0 ]; then
  printf '%s\n' "$OUT" >&2
  exit 1
fi

echo "WORKTREE_PATH=$WORKTREE_PATH"
echo "BRANCH=$BRANCH"
exit 0
