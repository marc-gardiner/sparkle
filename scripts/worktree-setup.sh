#!/usr/bin/env bash
# Deterministic worktree-creation gate — the same class of operation
# scripts/commit-guard.sh exists for, just never extended past commits (see
# ROADMAP.md Phase 2). Before this script, a Haiku build-git-setup-agent
# (removed in v16.3.3; commands/build.md § Create the worktree now calls
# this script directly) had the model construct `mkdir -p "${WORKTREE_ROOT}"` / `git worktree add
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
#     <worktree-root> directory worktrees live under; created if missing. A
#                      leading `~` is expanded and a relative root is taken
#                      from the caller's directory
#     <branch>        branch to check out into the new worktree: a task branch,
#                      <type>/<slug> (scripts/lib/task-branch.sh), or exit 2
#     <base-ref>      only used if <branch> exists nowhere yet (new branch).
#                      MUST start with "origin/" — branch-routing.md is
#                      explicit that a new task branch is cut from
#                      origin/<pr_target>, never from local main. Omit this
#                      argument when <branch> already exists (local or remote).
#
# Resolution order (the caller's side is commands/build.md
# § Create the worktree):
#   1. <branch> exists locally       -> `git worktree add <path> <branch>`
#   2. <branch> exists on origin only -> `git worktree add -b <branch> <path> origin/<branch>`
#   3. <branch> exists nowhere        -> requires <base-ref> (origin/*); creates it there, with
#                                        --no-track so it does not track the base
#
# On success: prints `WORKTREE_PATH=<path>` and `BRANCH=<branch>` to stdout,
# exit 0. On a `git worktree add` failure: prints git's own error, exit 1.
# On a usage error (missing args, not a task branch, non-origin base-ref, branch nowhere and no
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

# Worktrees are for task branches only (context/branch-routing.md § Sparkle's Own Branches and Worktrees):
# `<type>/<slug>`, the types scripts/lib/task-branch.sh reads. A branch outside the set would be
# built on with commit-guard's workers-dispatched to rules-delivered checks never firing, since they run on task branches only, so a
# mistyped `feature/<slug>` (not a type) is refused here, before any work starts.
# shellcheck source=lib/task-branch.sh
. "$(dirname "$0")/lib/task-branch.sh"
tb_load || { echo "worktree-setup.sh: cannot read the task-branch types: $TB_WHY" >&2; exit 2; }
if ! tb_slug_of "$BRANCH" >/dev/null; then
  echo "worktree-setup.sh: '$BRANCH' is not a task branch: a task's branch is <type>/<slug>, <type> one of $(printf '%s' "$TB_TYPES" | tr '\n' ' ')(the task's type in Scout's graph); sparkle/admin, sparkle/ignite and sparkle/learning take no worktree" >&2
  exit 2
fi

git -C "$REPO" rev-parse --show-toplevel >/dev/null 2>&1 || { echo "worktree-setup.sh: not a git repository: $REPO" >&2; exit 2; }

# The root is used two ways below: `[ -e ]` and `mkdir -p` resolve it against
# THIS process's directory, `git -C "$REPO" worktree add` against <repo>. A root
# that is not absolute -- a relative one, or the config default
# `~/sparkle-wt/<repo-slug>/` passed inside double quotes, where the shell leaves
# `~` alone -- made the worktree under <repo>/~/..., an empty directory here, and
# printed a WORKTREE_PATH that was neither (bug hunt 2026-11-06, BUG-109). So a
# leading `~` is expanded and the root made absolute first, and every use agrees.
# shellcheck disable=SC2088  # matching a literal "~", to expand it
case "$WORKTREE_ROOT" in
  "~") WORKTREE_ROOT="$HOME" ;;
  "~/"*) WORKTREE_ROOT="$HOME/${WORKTREE_ROOT#\~/}" ;;
esac
case "$WORKTREE_ROOT" in
  /*|[A-Za-z]:[\\/]*) ;;
  *) WORKTREE_ROOT="$PWD/$WORKTREE_ROOT" ;;
esac
WORKTREE_ROOT="${WORKTREE_ROOT%/}"

if [ -n "$BASE_REF" ]; then
  case "$BASE_REF" in
    origin/*) ;;
    *) echo "worktree-setup.sh: base-ref '$BASE_REF' must start with 'origin/' — a new branch is always cut from origin, never from local main (see context/branch-routing.md)" >&2; exit 2 ;;
  esac
fi

# The readable path is the branch with `/` flattened to `-`. That mapping is
# NOT injective: `feat/add-auth` and `feat-add-auth` both flatten to
# `feat-add-auth`, so the second branch landed on the first one's directory
# and failed with git's opaque `fatal: '...' already exists`, naming neither
# branch (BUG-06, ROADMAP.md Phase 54).
#
# Disambiguate on collision rather than always: the flattened name stays the
# path for whichever branch gets there first, so existing worktrees keep the
# paths they have, and only a genuine second claimant is given a suffixed one.
# `git hash-object` is the digest because git is already a hard dependency
# here — no assumption about sha1sum/md5sum/shasum being installed.
#
# DELIBERATELY NOT IDEMPOTENT for the same branch. Asking twice for one
# branch's worktree still fails, because git refuses to check a branch out in
# two worktrees at once and says so in its own words — which is the existing
# pinned contract (tests/scripts/worktree-setup.test.sh: "requesting the same
# branch's worktree a second time fails (exit 1), and reports git's own
# error"). Letting git enforce that also keeps this script off any comparison
# between its own idea of a path and git's: on Windows `pwd` gives `/c/...`
# where `git worktree list --porcelain` gives `C:/...`, so a check built on
# matching them would be decided by path spelling rather than by fact.
WORKTREE_PATH="${WORKTREE_ROOT}/$(printf '%s' "$BRANCH" | tr '/' '-')"

if [ -e "$WORKTREE_PATH" ]; then
  SUFFIX=$(printf '%s' "$BRANCH" | git hash-object --stdin 2>/dev/null | cut -c1-7)
  [ -n "$SUFFIX" ] || { echo "worktree-setup.sh: could not derive a disambiguating suffix for '$BRANCH'" >&2; exit 1; }
  CANDIDATE="${WORKTREE_PATH}-${SUFFIX}"
  if [ -e "$CANDIDATE" ]; then
    echo "worktree-setup.sh: both '$WORKTREE_PATH' and its disambiguated form '$CANDIDATE' already exist — resolve by hand" >&2
    exit 2
  fi
  WORKTREE_PATH="$CANDIDATE"
fi

mkdir -p "$WORKTREE_ROOT" || { echo "worktree-setup.sh: could not create worktree root: $WORKTREE_ROOT" >&2; exit 1; }

OUT=""
if git -C "$REPO" show-ref --verify --quiet "refs/heads/$BRANCH"; then
  OUT=$(git -C "$REPO" worktree add "$WORKTREE_PATH" "$BRANCH" 2>&1)
elif git -C "$REPO" show-ref --verify --quiet "refs/remotes/origin/$BRANCH"; then
  OUT=$(git -C "$REPO" worktree add -b "$BRANCH" "$WORKTREE_PATH" "origin/$BRANCH" 2>&1)
elif [ -n "$BASE_REF" ]; then
  # --no-track: a branch cut from origin/<base> would otherwise track it, and a plain push from the
  # task would target the base branch (BUG-420). Close pushes with -u, so the upstream becomes
  # origin/<branch>.
  OUT=$(git -C "$REPO" worktree add --no-track -b "$BRANCH" "$WORKTREE_PATH" "$BASE_REF" 2>&1)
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
