#!/bin/bash
# PreToolUse hook on Bash: run scripts/commit-guard.sh on a `git commit` to a task branch BEFORE
# the commit is made, and block the commit when the guard fails.
#
# /sparkle:build's phase commit (context/build-steps/git-completion.md) and the one-pass build of a
# task that drops spec (context/build-steps/spec-dropped.md) run the guard after the commit, by
# instruction. A session that skips that instruction, or pushes past a FAIL, used to land the
# commit anyway. A hook runs whatever the model decides, and a PreToolUse hook that exits 2 stops
# the tool call (https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event). The phase
# commit still runs the guard on the real commit: it adds reported-present (--expect), and the guard's verdict there is
# what the Trust Ledger records.
#
# HOW. The commit does not exist yet, so the hook makes the one it stands for: the work tree as
# `git add -A` would stage it (scripts/lib/code-hash.sh code_tree_worktree), committed with
# `git commit-tree` on top of HEAD (HEAD's parent for `--amend`), on no branch. It runs
# `commit-guard.sh <top> <that commit> --pending`, so every check reads that commit: the files it
# changes, the phase start (its parent's time), the task file in it. The objects it writes are
# unreachable and git's gc removes them. It is the work tree, not only the index, because the phase
# commit stages with `git add -A`; a commit of part of the index is judged on more files than it holds.
#
# WHICH COMMITS. Every `git commit` segment (hooks/lib/hook-common.sh hook_each_git_segment) on a
# task branch, `<type>/<slug>` (scripts/lib/task-branch.sh), that carries code. Left alone:
#   - any other branch: main, the admin branches (sparkle/admin, sparkle/ignite), a
#     detached HEAD;
#   - a commit whose changes are all under `.sparkle/` or are `.gitignore`: the task file,
#     close-out, captures and E2E reports that spec, verify, close and reflect commit on the task
#     branch, and build's own `record the commit guard's result` commit;
#   - a commit that finishes a merge, cherry-pick, revert or rebase (MERGE_HEAD, CHERRY_PICK_HEAD,
#     REVERT_HEAD, rebase-merge/ or rebase-apply/ in the git dir): it brings in commits that were
#     built elsewhere, as /sparkle:close's conflict repair does;
#   - a CI repair commit, whose message carries the `Sparkle-CI-Repair:` trailer
#     (context/ci-repair.md). The trailer is model-written words, so this is the one skip a model
#     could claim falsely; scripts/ci-repair-gate.sh checks the trailer's number before the push,
#     and caps repairs at three.
# A command that checks out a task branch and commits in one go is blocked: the guard reads the
# branch the work tree is on, which the checkout has not changed yet.
#
# Without jq, hook_read_input blocks every `git commit` and `git push` (hook_no_jq). When the
# task branches cannot be read (scripts/lib/task-branch.sh exit 2), the hook cannot tell a task
# branch from another and allows; the guard itself exits 2 on the same at the phase commit. A guard that
# exits 2 here, after the branch was found to be a task's, blocks: nothing was shown.
#
# There is deliberately NO override, as for the guard itself.

set -o pipefail

HERE="$(dirname "$0")"
# shellcheck source=lib/hook-common.sh
. "$HERE/lib/hook-common.sh"
hook_read_input

# Fast path: not a `git commit`. No I/O for the overwhelming majority of calls.
hook_mentions_git 'commit' || exit 0

# shellcheck source=../scripts/lib/task-branch.sh
. "$HERE/../scripts/lib/task-branch.sh"
tb_load 2>/dev/null || exit 0
# shellcheck source=../scripts/lib/code-hash.sh
. "$HERE/../scripts/lib/code-hash.sh"

block() {  # <branch> <why>
  {
    echo "task-commit-guard: blocked a commit to the task branch $1 -- the commit has not been made."
    printf '%s\n' "$2"
    echo "Fix what it names, then commit again. A code commit on a task branch is a build commit: /sparkle:build makes it after its steps ran (context/build-steps/git-completion.md)."
  } >&2
  exit 2
}

check() {  # <verb> <dir> <segment>
  local top branch now p f base amend="" a tree commit out rc
  top=$(git -C "$2" rev-parse --show-toplevel 2>/dev/null) || return 0
  now=$(git -C "$top" branch --show-current 2>/dev/null)
  branch=${HOOK_BRANCH:-$now}
  [ -n "$branch" ] || return 0
  tb_slug_of "$branch" >/dev/null 2>&1 || return 0
  [ "$branch" = "$now" ] || block "$branch" "The command checks out $branch and commits in one go. Check it out first, then commit in a command of its own, so scripts/commit-guard.sh can judge the commit on the branch it lands on."
  for f in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
    p=$(git -C "$top" rev-parse --git-path "$f" 2>/dev/null) || continue
    case "$p" in /*|[A-Za-z]:*) ;; *) p="$top/$p" ;; esac
    [ -e "$p" ] && return 0
  done
  case "$HOOK_COMMAND" in *"Sparkle-CI-Repair:"*) return 0 ;; esac
  for a in ${HG_ARGS[@]+"${HG_ARGS[@]}"}; do [ "$a" = --amend ] && amend=1; done
  base=$(git -C "$top" rev-parse --verify --quiet "HEAD${amend:+^1}" 2>/dev/null) || return 0
  [ -n "$base" ] || return 0
  tree=$(code_tree_worktree "$top") || block "$branch" "It could not read the work tree of $top to build the commit the guard checks."
  git -C "$top" -c core.quotepath=false diff-tree -r --name-only --no-commit-id "$base" "$tree" 2>/dev/null \
    | awk '$0 !~ /^\.sparkle\// && $0 != ".gitignore" { code = 1 } END { exit !code }' || return 0
  commit=$(GIT_AUTHOR_NAME=sparkle GIT_AUTHOR_EMAIL=sparkle@localhost \
           GIT_COMMITTER_NAME=sparkle GIT_COMMITTER_EMAIL=sparkle@localhost \
           git -C "$top" commit-tree "$tree" -p "$base" -m "pending commit (hooks/task-commit-guard.sh)" 2>/dev/null) \
    || block "$branch" "It could not build the commit the guard checks (git commit-tree failed in $top)."
  out=$(bash "$HERE/../scripts/commit-guard.sh" "$top" "$commit" --pending 2>&1 < /dev/null); rc=$?
  [ "$rc" -eq 0 ] && return 0
  if [ "$rc" -eq 1 ]; then
    block "$branch" "scripts/commit-guard.sh FAILS on it:
$(printf '%s\n' "$out" | tr -d '\r' | grep '^  - ')"
  fi
  block "$branch" "scripts/commit-guard.sh could not run (exit $rc): $(printf '%s\n' "$out" | tr -d '\r' | tail -n 1)"
}

judged=0
count_and_check() { judged=$((judged + 1)); check "$@"; }
hook_each_git_segment 'commit' count_and_check

# The command could run a commit but no segment ran git at all (a shape the splitter cannot
# read): check the payload's directory, the fallback the other guards use.
[ "$judged" -eq 0 ] && [ "${HOOK_GIT_SEEN:-0}" -eq 0 ] && check commit "${HOOK_CWD:-.}" "$HOOK_COMMAND"

exit 0
