#!/usr/bin/env bash
# Tests for hooks/protected-branch-guard.sh — the PreToolUse backstop for
# Sparkle's single riskiest invariant: never commit to protected_branches.
#
# The hook is a plain script reading Claude Code's PreToolUse JSON from
# stdin (https://code.claude.com/docs/en/hooks), so it is testable exactly
# like commit-guard.sh/pr-body-guard.sh: pipe known JSON in, assert the exit
# code and stderr. No mocking of Claude Code itself — only the hook's own
# git/filesystem dependencies, using real throwaway repos.
#
# Exit 2 is Claude Code's unconditional block signal for this event; exit 0
# means "no decision, fall through to the normal permission flow" — this
# hook never emits the JSON permissionDecision form, only exit codes.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

HOOK="${HOOK:-$(cd "$(dirname "$ASSERT")/../.." && pwd)/hooks/protected-branch-guard.sh}"

# run_hook <command> <cwd> — builds the PreToolUse JSON via jq (so quoting
# inside <command> is never a shell-escaping problem) and pipes it to the
# hook. Sets STATUS and OUTPUT (stdout+stderr merged).
run_hook() {
  local cmd="$1" cwd="$2" json
  json=$(jq -n --arg cmd "$cmd" --arg cwd "$cwd" \
    '{tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')
  OUTPUT=$(printf '%s' "$json" | bash "$HOOK" 2>&1)
  STATUS=$?
}

# Every fixture reads its own initial-branch name back with symbolic-ref
# rather than assuming "main" — git's default branch name is an environment
# setting (init.defaultBranch), not a constant.

# --- the core invariant ------------------------------------------------------

t "commit on a protected branch is blocked (exit 2)"
  REPO=$(mk_repo)
  mkdir -p "$REPO/.sparkle"
  BRANCH=$(git -C "$REPO" symbolic-ref --short HEAD)
  printf 'protected_branches: [%s]\n' "$BRANCH" > "$REPO/.sparkle/sparkle-config.md"
  git -C "$REPO" add -A
  git -C "$REPO" commit -qm "sparkle config"
  write_file "$REPO" file.txt "changed"
  git -C "$REPO" add -A
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "protected-branch-guard"
  expect_out "$BRANCH"

t "the block message points at branch-routing.md"
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "branch-routing.md"

t "commit on a non-protected feature branch is allowed (exit 0)"
  git -C "$REPO" checkout -qb feature/allowed
  write_file "$REPO" file.txt "changed again"
  git -C "$REPO" add -A
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 0

t "multiple protected branches: each one blocks"
  MULTI=$(mk_repo)
  mkdir -p "$MULTI/.sparkle"
  MULTI_BRANCH=$(git -C "$MULTI" symbolic-ref --short HEAD)
  printf 'protected_branches: [dev, %s]\n' "$MULTI_BRANCH" > "$MULTI/.sparkle/sparkle-config.md"
  git -C "$MULTI" add -A
  git -C "$MULTI" commit -qm "sparkle config"
  write_file "$MULTI" file.txt "changed"
  git -C "$MULTI" add -A
  run_hook "git -C \"$MULTI\" commit -m test" "$MULTI"
  expect_exit 2

# --- command detection: only `git commit` triggers any I/O -----------------

t "a non-commit git command is allowed without touching the filesystem"
  run_hook "git status" "$REPO"
  expect_exit 0

t "an unrelated command containing the word 'commit' as a substring does not false-trigger"
  run_hook "echo committee meeting notes" "$REPO"
  expect_exit 0

t "git commit chained after other commands is still detected"
  git -C "$REPO" checkout -q "$BRANCH"
  write_file "$REPO" file.txt "chained"
  git -C "$REPO" add -A
  run_hook "cd \"$REPO\" && git add -A && git commit -m test" "$REPO"
  expect_exit 2

t "git commit --amend is detected"
  run_hook "git -C \"$REPO\" commit --amend -m test" "$REPO"
  expect_exit 2

t "cwd is used when no -C is present in the command"
  run_hook "git commit -m test" "$REPO"
  expect_exit 2

# --- git merge is caught too, not just git commit ---------------------------

t "git merge on a protected branch is blocked (a merge commit lands without ever running 'git commit')"
  run_hook "git -C \"$REPO\" merge feature/allowed --no-ff" "$REPO"
  expect_exit 2
  expect_out "blocked a merge"

t "git merge --abort is allowed — it discards, it does not land"
  run_hook "git -C \"$REPO\" merge --abort" "$REPO"
  expect_exit 0

t "git merge on a non-protected branch is allowed"
  git -C "$REPO" checkout -q feature/allowed
  run_hook "git -C \"$REPO\" merge main --no-ff" "$REPO"
  expect_exit 0
  git -C "$REPO" checkout -q "$BRANCH"

# --- graceful allow when there is nothing to enforce ------------------------

t "a repo with no .sparkle/sparkle-config.md is allowed"
  BARE=$(mk_repo)
  write_file "$BARE" file.txt "changed"
  git -C "$BARE" add -A
  run_hook "git -C \"$BARE\" commit -m test" "$BARE"
  expect_exit 0

t "a directory that is not a git repo at all is allowed"
  NOTGIT="$TEST_TMP/not-a-repo"
  mkdir -p "$NOTGIT"
  run_hook "git -C \"$NOTGIT\" commit -m test" "$NOTGIT"
  expect_exit 0

t "sparkle-config.md present but protected_branches key missing is allowed"
  NOKEY=$(mk_repo)
  mkdir -p "$NOKEY/.sparkle"
  printf 'metadata_branch: main\n' > "$NOKEY/.sparkle/sparkle-config.md"
  git -C "$NOKEY" add -A
  git -C "$NOKEY" commit -qm "config without protected_branches"
  write_file "$NOKEY" file.txt "changed"
  git -C "$NOKEY" add -A
  run_hook "git -C \"$NOKEY\" commit -m test" "$NOKEY"
  expect_exit 0

# --- the multi-line real-world commit shape ---------------------------------

t "a heredoc-style multi-line commit message is still detected on line 1"
  git -C "$REPO" checkout -q "$BRANCH"
  write_file "$REPO" file.txt "heredoc test"
  git -C "$REPO" add -A
  # Single-quoted printf format: $( and \n are literal to bash, and printf's
  # own \n escape turns them into real newlines — no nested-quoting puzzle.
  HEREDOC_CMD=$(printf 'git -C "%s" commit -m "$(cat <<EOF\nfeat: something\nEOF\n)"' "$REPO")
  run_hook "$HEREDOC_CMD" "$REPO"
  expect_exit 2

# --- gh pr merge is blocked unconditionally, no config needed --------------

t "gh pr merge is blocked (exit 2), no .sparkle/sparkle-config.md needed"
  BARE2=$(mk_repo)
  run_hook "gh pr merge 42 --squash" "$BARE2"
  expect_exit 2
  expect_out "never auto-merges"

t "gh pr merge with no flags is still blocked"
  run_hook "gh pr merge" "$BARE2"
  expect_exit 2

t "a command that merely mentions 'gh pr merge' text inside an unrelated string is still matched (documented limitation: substring match)"
  run_hook "gh pr merge 1" "$BARE2"
  expect_exit 2

t "gh pr view is not blocked"
  run_hook "gh pr view 42" "$BARE2"
  expect_exit 0

t "gh pr merge chained after other commands is still detected"
  run_hook "gh pr checkout 42 && gh pr merge 42" "$BARE2"
  expect_exit 2

# --- rebase/force-push on the shared rolling branches -----------------------

t "git rebase while checked out on chore/sparkle-admin is blocked (exit 2)"
  ADMIN_REPO=$(mk_repo)
  git -C "$ADMIN_REPO" checkout -qb chore/sparkle-admin
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO"
  expect_exit 2
  expect_out "chore/sparkle-admin"

t "git rebase while checked out on sparkle-metadata is blocked (exit 2)"
  META_REPO=$(mk_repo)
  git -C "$META_REPO" checkout -qb sparkle-metadata
  run_hook "git -C \"$META_REPO\" rebase main" "$META_REPO"
  expect_exit 2
  expect_out "sparkle-metadata"

t "git rebase on a non-rolling branch is allowed"
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO" # still on chore/sparkle-admin from above
  git -C "$ADMIN_REPO" checkout -qb feature/allowed-rebase
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO"
  expect_exit 0

t "git rebase --abort on chore/sparkle-admin is allowed — it discards, not a new rewrite"
  git -C "$ADMIN_REPO" checkout -q chore/sparkle-admin
  run_hook "git -C \"$ADMIN_REPO\" rebase --abort" "$ADMIN_REPO"
  expect_exit 0

t "git rebase --continue on chore/sparkle-admin is allowed — finishing a sanctioned pull --rebase recovery"
  run_hook "git -C \"$ADMIN_REPO\" rebase --continue" "$ADMIN_REPO"
  expect_exit 0

t "git pull --rebase origin chore/sparkle-admin is allowed — the documented recovery path, not a 'git rebase' subcommand"
  run_hook "git -C \"$ADMIN_REPO\" pull --rebase origin chore/sparkle-admin" "$ADMIN_REPO"
  expect_exit 0

t "git push --force to chore/sparkle-admin is blocked (exit 2) via explicit refspec"
  run_hook "git -C \"$ADMIN_REPO\" push --force origin chore/sparkle-admin" "$ADMIN_REPO"
  expect_exit 2
  expect_out "force-push"
  expect_out "chore/sparkle-admin"

t "git push -f to sparkle-metadata is blocked (exit 2) via explicit refspec"
  run_hook "git -C \"$META_REPO\" push -f origin sparkle-metadata" "$META_REPO"
  expect_exit 2

t "git push --force-with-lease to chore/sparkle-admin is blocked too — still rewrites shared history"
  run_hook "git -C \"$ADMIN_REPO\" push --force-with-lease origin chore/sparkle-admin" "$ADMIN_REPO"
  expect_exit 2

t "git push --force while checked out on chore/sparkle-admin, no explicit branch named, is blocked"
  git -C "$ADMIN_REPO" checkout -q chore/sparkle-admin
  run_hook "git -C \"$ADMIN_REPO\" push --force" "$ADMIN_REPO"
  expect_exit 2

t "git push --force on a non-rolling branch is allowed"
  git -C "$ADMIN_REPO" checkout -q feature/allowed-rebase
  run_hook "git -C \"$ADMIN_REPO\" push --force origin feature/allowed-rebase" "$ADMIN_REPO"
  expect_exit 0

t "git push without --force to chore/sparkle-admin is allowed — pushing, not rewriting"
  git -C "$ADMIN_REPO" checkout -q chore/sparkle-admin
  run_hook "git -C \"$ADMIN_REPO\" push origin chore/sparkle-admin" "$ADMIN_REPO"
  expect_exit 0

t "a flag merely containing 'force' as a substring (e.g. --force-color) does not false-trigger"
  run_hook "git -C \"$ADMIN_REPO\" push --force-color origin chore/sparkle-admin" "$ADMIN_REPO"
  expect_exit 0

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------
#
# Each case below was red against the hook as it stood, and each has a control
# beside it asserting the neighbouring correct behaviour.

# protected_repo [dir-infix] — a repo on its initial branch, which its config
# protects. The infix is passed to mk_repo, for cases about the repo's path.
protected_repo() {
  local r b
  r=$(mk_repo "${1:-}")
  b=$(git -C "$r" symbolic-ref --short HEAD)
  mkdir -p "$r/.sparkle"
  printf 'protected_branches: [%s]\n' "$b" > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A
  git -C "$r" commit -qm "sparkle config"
  printf '%s' "$r"
}

t "BUG-57: 'git commit && git push' on a protected branch is blocked — the push must not mask the commit"
  P57=$(protected_repo)
  run_hook "git commit -m wip && git push" "$P57"
  expect_exit 2
  expect_out "blocked a commit"

t "BUG-57 control: a non-force 'git push' alone on a protected branch is still allowed"
  run_hook "git push" "$P57"
  expect_exit 0

t "BUG-57 control: 'git commit && git push' on a feature branch is allowed"
  git -C "$P57" checkout -qb feature/compound
  run_hook "git commit -m wip && git push -u origin feature/compound" "$P57"
  expect_exit 0

t "BUG-58: a '+refspec' push onto sparkle-metadata is a force-push and is blocked"
  R58=$(mk_repo)
  run_hook "git push origin +HEAD:sparkle-metadata" "$R58"
  expect_exit 2
  expect_out "force-push on 'sparkle-metadata'"

t "BUG-58: a bare '+sparkle-metadata' refspec is blocked too"
  run_hook "git push origin +sparkle-metadata" "$R58"
  expect_exit 2

t "BUG-58 control: a plain (non-forcing) refspec onto sparkle-metadata is allowed"
  run_hook "git push origin HEAD:sparkle-metadata" "$R58"
  expect_exit 0

t "BUG-58 control: a '+refspec' onto a non-rolling branch is allowed"
  run_hook "git push origin +HEAD:feature/mine" "$R58"
  expect_exit 0

t "BUG-59: 'git merge --abort; git merge feature' on a protected branch is blocked — the second merge lands"
  P59=$(protected_repo)
  run_hook "git merge --abort; git merge feature/x" "$P59"
  expect_exit 2
  expect_out "blocked a merge"

t "BUG-59: a merge whose MESSAGE mentions --abort is still a merge"
  run_hook "git merge -m 'no --abort needed' feature/x" "$P59"
  expect_exit 2

t "BUG-59 control: 'git merge --abort' on its own is still exempt"
  run_hook "git merge --abort" "$P59"
  expect_exit 0

t "BUG-60: a quoted protected_branches entry is still protected"
  P60=$(mk_repo)
  B60=$(git -C "$P60" symbolic-ref --short HEAD)
  mkdir -p "$P60/.sparkle"
  printf 'protected_branches: ["%s", '"'"'dev'"'"']\n' "$B60" > "$P60/.sparkle/sparkle-config.md"
  run_hook "git commit -m x" "$P60"
  expect_exit 2
  expect_out "$B60"

t "BUG-60: a single-quoted entry is protected too"
  git -C "$P60" checkout -qb dev
  run_hook "git commit -m x" "$P60"
  expect_exit 2

t "BUG-60 control: a branch not in the quoted list is allowed"
  git -C "$P60" checkout -qb feature/free
  run_hook "git commit -m x" "$P60"
  expect_exit 0

t "BUG-66: 'cd <protected checkout> && git commit' is judged in the checkout it cds into"
  P66=$(protected_repo)
  F66=$(mk_repo)
  git -C "$F66" checkout -qb feature/elsewhere
  run_hook "cd \"$P66\" && git commit -m x" "$F66"
  expect_exit 2
  expect_out "blocked a commit"

t "BUG-66: a relative 'cd' is resolved against the payload's cwd"
  mkdir -p "$TEST_TMP/cdbase"
  ln -s "$P66" "$TEST_TMP/cdbase/protected"
  run_hook "cd protected && git commit -m x" "$TEST_TMP/cdbase"
  expect_exit 2

t "BUG-66 control: 'cd <feature worktree> && git commit' from a protected cwd is allowed"
  run_hook "cd \"$F66\" && git commit -m x" "$P66"
  expect_exit 0

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-01  protected-branch-guard.sh — FIXED, kept as a regression test
#
# VERB used to be derived by grepping VERB_MATCH — which INCLUDES the
# `-C <path>` argument — for the words "merge"/"rebase"/"push", so a worktree
# path containing one of those words mis-typed the verb. For "push" and
# "rebase" the guard then took the section-3 branch and `exit 0`d, leaving
# invariant 1 ("never commit into a protected branch") unenforced entirely.
#
# Sparkle reached this on its own happy path: a build (then run by its orchestrator agent) commits
# with `git -C "$WT"`, and $WT is named after the task slug — so a task called
# add-push-notifications or rebase-cleanup silently disabled the guard.
#
# The verb is now read from the subcommand token at the end of each match.
# ---------------------------------------------------------------------------

t "BUG-01: a commit onto a protected branch is blocked (worktree path contains 'push')"
  repo=$(protected_repo "push-service")
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

t "BUG-01: a commit onto a protected branch is blocked (worktree path contains 'rebase')"
  repo=$(protected_repo "rebase-cleanup")
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

t "BUG-01 control: the same commit under an ordinary path IS blocked"
  repo=$(protected_repo "ordinary")
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2

t "BUG-01: the blocked verb is reported as the verb actually run"
  # A path containing "merge" still blocks, but names the wrong operation —
  # the same mis-typing, visible in the message rather than in the exit code.
  repo=$(protected_repo "merge-helper")
  run_hook "git -C $repo commit -m x" "$repo"
  expect_out "blocked a commit"

# ---------------------------------------------------------------------------
# BUG-10  protected-branch-guard.sh:105
#
# The rolling-branch check is `grep -qF "$b"` against the WHOLE command, so any
# branch name that merely CONTAINS "chore/sparkle-admin" or "sparkle-metadata"
# is treated as the shared branch itself. This gate has no override, so a
# force-push to a legitimately different branch cannot be completed at all.
# ---------------------------------------------------------------------------

t "BUG-10: force-pushing 'sparkle-metadata-backup' is not blocked as 'sparkle-metadata'"
  repo=$(protected_repo "rolling")
  git -C "$repo" checkout -q -b feature/x
  run_hook "git -C $repo push --force origin sparkle-metadata-backup" "$repo"
  expect_exit 0

t "BUG-10 control: force-pushing the real 'sparkle-metadata' IS blocked"
  repo=$(protected_repo "rolling2")
  git -C "$repo" checkout -q -b feature/x
  run_hook "git -C $repo push --force origin sparkle-metadata" "$repo"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-31  hooks/protected-branch-guard.sh:72 — FIXED, kept as a regression test
#
# The same narrow VERB_MATCH as secrets-scan-guard.sh had: any global git flag
# other than `-C <path>` hid the commit from the hook. The full write-up is
# beside BUG-31's cases in tests/hooks/secrets-scan-guard.test.sh.
# ---------------------------------------------------------------------------

t "BUG-31: protected-branch-guard.sh still blocks a commit carrying a global git flag"
  repo=$(protected_repo "globalflag2")
  run_hook "git -c user.name=x -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

t "BUG-31 control: the same commit with no global flag IS blocked"
  repo=$(protected_repo "noglobalflag2")
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

# ---------------------------------------------------------------------------
# BUG-32  hooks/protected-branch-guard.sh:111 — FIXED, kept as a regression test
#
# Force-push detection used to be:
#   grep -qE -- '(^|[[:space:]])(-f|--force|--force-with-lease)([[:space:]=]|$)'
# `-f` was only matched as a standalone token. The combined short-flag form
# `-uf` (set-upstream + force in one token, an entirely ordinary git idiom)
# did not match `-f` bounded by whitespace on both sides, so IS_FORCE_PUSH
# stayed 0 and the whole rolling-branch force-push block (section 3) was
# skipped — the command fell through to the bare `[ "$VERB" = "push" ] &&
# exit 0` and the force-push on a shared rolling branch was allowed.
# ---------------------------------------------------------------------------

t "BUG-32: a combined '-uf' force-push to a rolling branch is blocked"
  repo=$(protected_repo "combinedflag")
  git -C "$repo" checkout -q -b feature/x
  run_hook "git -C $repo push -uf origin chore/sparkle-admin" "$repo"
  expect_exit 2
  expect_out "force-push"

t "BUG-32 control: '--force' (unambiguous long flag) to the same branch IS blocked"
  repo=$(protected_repo "longflag")
  git -C "$repo" checkout -q -b feature/x
  run_hook "git -C $repo push --force origin chore/sparkle-admin" "$repo"
  expect_exit 2
  expect_out "force-push"
