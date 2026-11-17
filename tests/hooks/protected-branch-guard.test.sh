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
  git -C "$REPO" checkout -qb feat/allowed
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
  run_hook "git -C \"$REPO\" merge feat/allowed --no-ff" "$REPO"
  expect_exit 2
  expect_out "blocked a merge"

t "git merge --abort is allowed — it discards, it does not land"
  run_hook "git -C \"$REPO\" merge --abort" "$REPO"
  expect_exit 0

t "git merge on a non-protected branch is allowed"
  git -C "$REPO" checkout -q feat/allowed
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

t "gh pr merge with a PR number is blocked"
  run_hook "gh pr merge 1" "$BARE2"
  expect_exit 2

t "gh pr view is not blocked"
  run_hook "gh pr view 42" "$BARE2"
  expect_exit 0

t "gh pr merge chained after other commands is still detected"
  run_hook "gh pr checkout 42 && gh pr merge 42" "$BARE2"
  expect_exit 2

# --- rebase/force-push on the shared rolling branches -----------------------

t "git rebase while checked out on sparkle/admin is blocked (exit 2)"
  ADMIN_REPO=$(mk_repo)
  git -C "$ADMIN_REPO" checkout -qb sparkle/admin
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO"
  expect_exit 2
  expect_out "sparkle/admin"

t "git rebase on a non-rolling branch is allowed"
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO" # still on sparkle/admin from above
  git -C "$ADMIN_REPO" checkout -qb feat/allowed-rebase
  run_hook "git -C \"$ADMIN_REPO\" rebase main" "$ADMIN_REPO"
  expect_exit 0

t "git rebase --abort on sparkle/admin is allowed — it discards, not a new rewrite"
  git -C "$ADMIN_REPO" checkout -q sparkle/admin
  run_hook "git -C \"$ADMIN_REPO\" rebase --abort" "$ADMIN_REPO"
  expect_exit 0

t "git rebase --continue on sparkle/admin is allowed — finishing a sanctioned pull --rebase recovery"
  run_hook "git -C \"$ADMIN_REPO\" rebase --continue" "$ADMIN_REPO"
  expect_exit 0

t "git pull --rebase origin sparkle/admin is allowed — the documented recovery path, not a 'git rebase' subcommand"
  run_hook "git -C \"$ADMIN_REPO\" pull --rebase origin sparkle/admin" "$ADMIN_REPO"
  expect_exit 0

t "git push --force to sparkle/admin is blocked (exit 2) via explicit refspec"
  run_hook "git -C \"$ADMIN_REPO\" push --force origin sparkle/admin" "$ADMIN_REPO"
  expect_exit 2
  expect_out "force-push"
  expect_out "sparkle/admin"

t "git push -f to sparkle/admin is blocked (exit 2) via explicit refspec"
  run_hook "git -C \"$ADMIN_REPO\" push -f origin sparkle/admin" "$ADMIN_REPO"
  expect_exit 2

t "git push --force-with-lease to sparkle/admin is blocked too — still rewrites shared history"
  run_hook "git -C \"$ADMIN_REPO\" push --force-with-lease origin sparkle/admin" "$ADMIN_REPO"
  expect_exit 2

t "git push --force while checked out on sparkle/admin, no explicit branch named, is blocked"
  git -C "$ADMIN_REPO" checkout -q sparkle/admin
  run_hook "git -C \"$ADMIN_REPO\" push --force" "$ADMIN_REPO"
  expect_exit 2

t "git push --force on a non-rolling branch is allowed"
  git -C "$ADMIN_REPO" checkout -q feat/allowed-rebase
  run_hook "git -C \"$ADMIN_REPO\" push --force origin feat/allowed-rebase" "$ADMIN_REPO"
  expect_exit 0

t "git push without --force to sparkle/admin is allowed — pushing, not rewriting"
  git -C "$ADMIN_REPO" checkout -q sparkle/admin
  run_hook "git -C \"$ADMIN_REPO\" push origin sparkle/admin" "$ADMIN_REPO"
  expect_exit 0

t "a flag merely containing 'force' as a substring (e.g. --force-color) does not false-trigger"
  run_hook "git -C \"$ADMIN_REPO\" push --force-color origin sparkle/admin" "$ADMIN_REPO"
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
  git -C "$P57" checkout -qb feat/compound
  run_hook "git commit -m wip && git push -u origin feat/compound" "$P57"
  expect_exit 0

t "BUG-58: a '+refspec' push onto sparkle/admin is a force-push and is blocked"
  R58=$(mk_repo)
  run_hook "git push origin +HEAD:sparkle/admin" "$R58"
  expect_exit 2
  expect_out "force-push on 'sparkle/admin'"

t "BUG-58: a bare '+sparkle/admin' refspec is blocked too"
  run_hook "git push origin +sparkle/admin" "$R58"
  expect_exit 2

t "BUG-58 control: a plain (non-forcing) refspec onto sparkle/admin is allowed"
  run_hook "git push origin HEAD:sparkle/admin" "$R58"
  expect_exit 0

t "the rolling learning branch: a force-push onto sparkle/learning is blocked"
  run_hook "git push --force origin sparkle/learning" "$R58"
  expect_exit 2
  expect_out "force-push on 'sparkle/learning'"

t "the rolling learning branch control: a plain push onto sparkle/learning is allowed"
  run_hook "git push origin HEAD:sparkle/learning" "$R58"
  expect_exit 0

t "BUG-58 control: a '+refspec' onto a non-rolling branch is allowed"
  run_hook "git push origin +HEAD:feat/mine" "$R58"
  expect_exit 0

t "BUG-59: 'git merge --abort; git merge feature' on a protected branch is blocked — the second merge lands"
  P59=$(protected_repo)
  run_hook "git merge --abort; git merge feat/x" "$P59"
  expect_exit 2
  expect_out "blocked a merge"

t "BUG-59: a merge whose MESSAGE mentions --abort is still a merge"
  run_hook "git merge -m 'no --abort needed' feat/x" "$P59"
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
  git -C "$P60" checkout -qb feat/free
  run_hook "git commit -m x" "$P60"
  expect_exit 0

t "BUG-66: 'cd <protected checkout> && git commit' is judged in the checkout it cds into"
  P66=$(protected_repo)
  F66=$(mk_repo)
  git -C "$F66" checkout -qb feat/elsewhere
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
# the rule "never commit into a protected branch" unenforced entirely.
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
# branch name that merely CONTAINS "sparkle/admin"
# is treated as the shared branch itself. This gate has no override, so a
# force-push to a legitimately different branch cannot be completed at all.
# ---------------------------------------------------------------------------

t "BUG-10: force-pushing 'sparkle/admin-backup' is not blocked as 'sparkle/admin'"
  repo=$(protected_repo "rolling")
  git -C "$repo" checkout -q -b feat/x
  run_hook "git -C $repo push --force origin sparkle/admin-backup" "$repo"
  expect_exit 0

t "BUG-10 control: force-pushing the real 'sparkle/admin' IS blocked"
  repo=$(protected_repo "rolling2")
  git -C "$repo" checkout -q -b feat/x
  run_hook "git -C $repo push --force origin sparkle/admin" "$repo"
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
  git -C "$repo" checkout -q -b feat/x
  run_hook "git -C $repo push -uf origin sparkle/admin" "$repo"
  expect_exit 2
  expect_out "force-push"

t "BUG-32 control: '--force' (unambiguous long flag) to the same branch IS blocked"
  repo=$(protected_repo "longflag")
  git -C "$repo" checkout -q -b feat/x
  run_hook "git -C $repo push --force origin sparkle/admin" "$repo"
  expect_exit 2
  expect_out "force-push"

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the hook as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it asserting the neighbouring correct
# behaviour, so a fix that turns a control red is too broad.

# The words of the never-merge-a-PR rule, assembled so this file's own text never trips the
# installed hook when a command line quotes it (which is BUG-117 itself).
GPM="gh pr ""merge"

# ---------------------------------------------------------------------------
# BUG-100  hooks/lib/hook-common.sh:70-82 (HOOK_GIT_TOKENS, hook_git_verb)
#
# The verb is "the LAST word of the match", and the match is
# `git (<any token>)* <verb>` run through `grep -oE`, which returns the
# leftmost-LONGEST match. Every word of a commit message is a token too (a
# quoted span is also matched word by word by the `[^[:space:]]+` alternative),
# so the longest match ends at the last verb-shaped word ANYWHERE in the
# segment. `git commit -m "fix the push step"` is typed as a PUSH: the
# protected-branch guard only checks a push for force flags, and the secrets
# guard scans the outgoing range instead of the staged diff. A commit whose
# message mentions "push" or "rebase" lands on a protected branch, and its
# staged secret is never read. The same shape types `git log --grep merge` as a
# merge and blocks a read-only command.
# ---------------------------------------------------------------------------

t "BUG-100: a commit whose message mentions 'push' is still blocked on a protected branch"
  R=$(protected_repo)
  run_hook 'git commit -m "fix the push step"' "$R"
  expect_exit 2
  expect_out "blocked a commit"

t "BUG-100: a commit whose message mentions 'rebase' is still blocked on a protected branch"
  R=$(protected_repo)
  run_hook "git commit -m 'stop the rebase loop'" "$R"
  expect_exit 2
  expect_out "blocked a commit"

t "BUG-100 control: the same commit with a plain message is blocked"
  R=$(protected_repo)
  run_hook 'git commit -m "fix the step"' "$R"
  expect_exit 2

t "BUG-100: 'git log --grep merge' on a protected branch is not blocked (it is a read)"
  R=$(protected_repo)
  run_hook 'git log --grep merge' "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-101  hooks/lib/hook-common.sh:137-152 (hook_each_git_segment) and
#          hooks/protected-branch-guard.sh:114,140 (HEAD read at hook time)
#
# A PreToolUse hook runs BEFORE the command, so `git symbolic-ref HEAD` gives
# the branch the command STARTS on. hook_each_git_segment tracks a `cd` from
# segment to segment (the BUG-66 fix) but not a `git checkout`/`git switch`.
# `git checkout main && git merge feat/x` from a feature branch is judged on
# the feature branch and allowed: a local merge into a protected branch, the
# exact thing the never-commit rule names. The mirror image is a false block:
# `git checkout -b feat/x && git commit -m x` from main is judged on main and
# refused, though the commit lands on the new branch -- the branch-off shape
# the guard's own message tells the agent to use.
# ---------------------------------------------------------------------------

t "BUG-101: switching to a protected branch and committing in one command is blocked"
  R=$(protected_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb feat/x
  run_hook "git checkout $B && git commit -m x" "$R"
  expect_exit 2

t "BUG-101: switching to a protected branch and merging into it in one command is blocked"
  R=$(protected_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb feat/x
  run_hook "git switch $B && git merge feat/x" "$R"
  expect_exit 2

t "BUG-101: switching to the rolling branch and rebasing it in one command is blocked"
  R=$(mk_repo)
  git -C "$R" branch sparkle/admin
  run_hook "git switch sparkle/admin && git rebase origin/main" "$R"
  expect_exit 2
  expect_out "rolling branch"

t "BUG-101: branching off a protected branch and committing on the new branch is allowed"
  R=$(protected_repo)
  run_hook "git checkout -b feat/x && git commit -m x" "$R"
  expect_exit 0

t "BUG-101 control: a commit on a feature branch is allowed"
  R=$(protected_repo)
  git -C "$R" checkout -qb feat/x
  run_hook "git commit -m x" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-102  hooks/lib/hook-common.sh:116-122 (hook_dash_c)
#
# hook_dash_c takes the first `-C <word>` ANYWHERE in the segment, not only a
# global option between `git` and the subcommand. `git commit -C HEAD`
# (--reuse-message) and a message that merely contains " -C " both set the
# directory to "<cwd>/HEAD" or "<cwd>/dir\"", which is not a repository, so
# check_protected and scan() return 0: the commit lands on a protected branch
# and its staged secret is never read.
# ---------------------------------------------------------------------------

t "BUG-102: 'git commit -C HEAD' (reuse the message) on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "git commit -C HEAD" "$R"
  expect_exit 2

t "BUG-102: a commit whose message contains ' -C ' on a protected branch is blocked"
  R=$(protected_repo)
  run_hook 'git commit -m "honour git -C paths"' "$R"
  expect_exit 2

t "BUG-102 control: a real 'git -C <repo> commit' from elsewhere is judged in <repo>"
  R=$(protected_repo)
  OTHER=$(mktemp -d "$TEST_TMP/elsewhere.XXXXXX")
  run_hook "git -C $R commit -m x" "$OTHER"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-103  hooks/protected-branch-guard.sh:74, hooks/secrets-scan-guard.sh:59
#          (fast path) and hooks/lib/hook-common.sh:79,112 (word boundary)
#
# Every git match requires `git` to follow start-of-string, whitespace or
# [;&|]. A subshell `(git commit -m x)` puts `(` before it, and
# `bash -c 'git commit -m x'` puts a quote before it, so the fast path exits 0
# before any check. Inside a subshell a leading `(cd <dir>` is not seen as a
# cd either, so `(cd <protected checkout> && git commit -m x)` is judged in the
# session's directory -- the BUG-66 shape again, one parenthesis away.
# ---------------------------------------------------------------------------

t "BUG-103: '(git commit -m x)' on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "(git commit -m x)" "$R"
  expect_exit 2

t "BUG-103: '(cd <protected> && git commit -m x)' from another directory is blocked"
  R=$(protected_repo)
  OTHER=$(mk_repo other)
  run_hook "(cd $R && git commit -m x)" "$OTHER"
  expect_exit 2

t "BUG-103: \"bash -c 'git commit -m x'\" on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "bash -c 'git commit -m x'" "$R"
  expect_exit 2

t "BUG-103 control: 'cd <protected> && git commit -m x' from another directory is blocked"
  R=$(protected_repo)
  OTHER=$(mk_repo other)
  run_hook "cd $R && git commit -m x" "$OTHER"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-105  hooks/protected-branch-guard.sh:98-119 (check_rolling)
#
# A rebase is judged only against the branch checked out NOW. `git rebase
# <upstream> <branch>` checks <branch> out first and rewrites it
# (https://git-scm.com/docs/git-rebase: "If <branch> is specified, git rebase
# will perform an automatic git switch <branch> before doing anything else").
# From any other branch, `git rebase origin/main sparkle/admin` rewrites
# the shared rolling branch and the guard allows it.
# ---------------------------------------------------------------------------

t "BUG-105: 'git rebase <upstream> sparkle/admin' from another branch is blocked"
  R=$(mk_repo)
  git -C "$R" branch sparkle/admin
  run_hook "git rebase main sparkle/admin" "$R"
  expect_exit 2
  expect_out "rolling branch"

t "BUG-105: 'git rebase --onto main x sparkle/admin' from another branch is blocked"
  R=$(mk_repo)
  git -C "$R" branch sparkle/admin
  run_hook "git rebase --onto main x sparkle/admin" "$R"
  expect_exit 2

t "BUG-105 control: 'git rebase main' while ON sparkle/admin is blocked"
  R=$(mk_repo)
  git -C "$R" checkout -qb sparkle/admin
  run_hook "git rebase main" "$R"
  expect_exit 2

t "BUG-105 control: 'git rebase main feat/x' from another branch is allowed"
  R=$(mk_repo)
  git -C "$R" branch feat/x
  run_hook "git rebase main feat/x" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-108  hooks/protected-branch-guard.sh:73,168-177 (VERBS_RE, judge)
#
# Invariant 1 is "never commit OR merge locally into a protected branch", and
# the header explains why `merge` was added beside `commit`: "a merge commit
# lands without ever invoking `git commit`". `git revert` and `git cherry-pick`
# (and `git am`, and a non-fast-forward `git pull`) land a commit the same way,
# and are not watched. Marc ruled they are blocked, and a pull that can create a merge commit too.
# ---------------------------------------------------------------------------

t "BUG-108: 'git revert --no-edit HEAD' on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "git revert --no-edit HEAD" "$R"
  expect_exit 2

t "BUG-108: 'git cherry-pick <commit>' on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "git cherry-pick abc1234" "$R"
  expect_exit 2

t "BUG-108 control: 'git cherry-pick <commit>' on a feature branch is allowed"
  R=$(protected_repo)
  git -C "$R" checkout -qb feat/x
  run_hook "git cherry-pick abc1234" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-113  hooks/protected-branch-guard.sh:142-143
#
# protected_branches is read with one grep for the flow form `[a, b]`. The same
# YAML list in block form
#   protected_branches:
#     - main
# matches nothing, raw is empty, and check_protected returns 0: every branch is
# unprotected. The quoted-entry fix (bug hunt 2026-09-27) made the same call:
# another spelling of the same YAML list must not fail open.
# ---------------------------------------------------------------------------

t "BUG-113: a block-style protected_branches list still protects its branch"
  R=$(mk_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle"
  printf 'metadata_branch: %s\nprotected_branches:\n  - %s\n  - dev\npr_target: %s\n' "$B" "$B" "$B" > "$R/.sparkle/sparkle-config.md"
  run_hook "git commit -m x" "$R"
  expect_exit 2

t "BUG-113 control: a block-style list does not protect a branch it does not name"
  R=$(mk_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle"
  printf 'protected_branches:\n  - %s\n' "$B" > "$R/.sparkle/sparkle-config.md"
  git -C "$R" checkout -qb feat/x
  run_hook "git commit -m x" "$R"
  expect_exit 0

t "BUG-113 control: the flow-style list protects its branch"
  R=$(protected_repo)
  run_hook "git commit -m x" "$R"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-116  hooks/protected-branch-guard.sh:61-69 (the never-merge-a-PR rule)
#
# "Never `gh pr merge` -- unconditional": the check is one regex for those
# three words. The same merge through the REST endpoint the gh CLI wraps,
# `gh api -X PUT repos/<owner>/<repo>/pulls/<n>/merge`
# (https://docs.github.com/en/rest/pulls/pulls#merge-a-pull-request), is not
# matched, falls through the git fast path and exits 0. An agent refused on
# the first spelling is one retry away from the same auto-merge.
# ---------------------------------------------------------------------------

t "BUG-116: merging a PR through 'gh api ... /pulls/<n>/merge' is blocked"
  R=$(mk_repo)
  run_hook "gh api -X PUT repos/acme/app/pulls/7/merge -f merge_method=squash" "$R"
  expect_exit 2

t "BUG-116 control: the CLI's own PR merge command is blocked"
  R=$(mk_repo)
  run_hook "$GPM 7 --squash" "$R"
  expect_exit 2

t "BUG-116 control: reading a PR through 'gh api' is allowed"
  R=$(mk_repo)
  run_hook "gh api repos/acme/app/pulls/7" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-117  hooks/protected-branch-guard.sh:62
#
# The PR-merge regex runs over the whole command text, quoted spans and heredoc
# bodies included, so a command that only MENTIONS the three words is refused
# with "Sparkle never auto-merges a PR": a commit message explaining the rule,
# a grep for it, or a heredoc that writes a test about it. (Found live: the
# installed hook refused this hunt's own `cat >> file <<'EOF'` that appended
# these cases.) Every other check in the file reads hook_unquoted text or a
# parsed segment for exactly this reason (the BUG-59 `--abort` fix).
# ---------------------------------------------------------------------------

t "BUG-117: a commit whose message mentions the PR-merge command is not refused"
  R=$(mk_repo)
  git -C "$R" checkout -qb feat/x
  run_hook "git commit -m \"docs: explain why $GPM is blocked\"" "$R"
  expect_exit 0

t "BUG-117: grepping for the PR-merge command is not refused"
  R=$(mk_repo)
  run_hook "grep -rn \"never $GPM is\" commands/" "$R"
  expect_exit 0

t "BUG-100: every verb word inside a commit message still leaves it a commit"
  R=$(protected_repo)
  for v in commit merge revert cherry-pick am pull rebase push; do
    run_hook "git commit -m \"the $v step\"" "$R"
    expect_exit 2
    expect_out "blocked a commit"
  done

t "BUG-101: 'git checkout <branch> -- <path>' does not move HEAD, so the commit is judged where it started"
  R=$(protected_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb feat/x
  run_hook "git checkout $B -- file.txt && git commit -m x" "$R"
  expect_exit 0

t "BUG-103: a cd inside a subshell ends with it"
  R=$(protected_repo)
  F=$(mk_repo feature)
  run_hook "(cd $R && git status) && git commit -m x" "$F"
  expect_exit 0

t "BUG-105 control: rebasing onto sparkle/admin (as <upstream>) is allowed"
  R=$(mk_repo)
  git -C "$R" branch sparkle/admin
  git -C "$R" checkout -qb feat/x
  run_hook "git rebase sparkle/admin" "$R"
  expect_exit 0

t "BUG-108: 'git am' on a protected branch is blocked"
  R=$(protected_repo)
  run_hook "git am 0001-fix.patch" "$R"
  expect_exit 2
  expect_out "blocked a am"

t "BUG-108 control: 'git revert --abort' on a protected branch is allowed (it lands nothing)"
  R=$(protected_repo)
  run_hook "git revert --abort" "$R"
  expect_exit 0

# pull_repo -- a protected repo whose branch tracks a local upstream (remote `.`),
# so @{u} resolves with no network. Prints the repo.
pull_repo() {
  local r b
  r=$(protected_repo)
  b=$(git -C "$r" symbolic-ref --short HEAD)
  git -C "$r" branch upstream-sim
  git -C "$r" config "branch.$b.remote" .
  git -C "$r" config "branch.$b.merge" refs/heads/upstream-sim
  printf '%s' "$r"
}

t "BUG-108: 'git pull' on a protected branch with a local commit (it would merge) is blocked"
  R=$(pull_repo)
  commit_files "$R" local.txt
  run_hook "git pull" "$R"
  expect_exit 2
  expect_out "can create a merge commit"

t "BUG-108 control: 'git pull' that can only fast-forward is allowed"
  R=$(pull_repo)
  run_hook "git pull" "$R"
  expect_exit 0

t "BUG-108 control: 'git pull --ff-only' and 'git pull --rebase' are allowed even with a local commit"
  R=$(pull_repo)
  commit_files "$R" local.txt
  run_hook "git pull --ff-only" "$R"
  expect_exit 0
  run_hook "git pull --rebase" "$R"
  expect_exit 0

t "BUG-108: 'git pull --no-ff' on a protected branch is blocked"
  R=$(pull_repo)
  run_hook "git pull --no-ff" "$R"
  expect_exit 2

t "BUG-113: a protected_branches key that is neither list form fails closed"
  R=$(mk_repo)
  mkdir -p "$R/.sparkle"
  printf 'protected_branches:\npr_target: main\n' > "$R/.sparkle/sparkle-config.md"
  git -C "$R" checkout -qb feat/x
  run_hook "git commit -m x" "$R"
  expect_exit 2
  expect_out "cannot be read"

t "BUG-116: merging a PR through a GraphQL mergePullRequest mutation is blocked"
  R=$(mk_repo)
  run_hook "gh api graphql -f query='mutation { mergePullRequest(input: {pullRequestId: \"x\"}) { clientMutationId } }'" "$R"
  expect_exit 2

t "BUG-116 control: 'gh api' GET on the merge endpoint (is it merged?) is allowed"
  R=$(mk_repo)
  run_hook "gh api repos/acme/app/pulls/7/merge" "$R"
  expect_exit 0

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# Each case below was red against the hook as it stood (a gated repro in
# tests/bug-hunt/, run with SPARKLE_BUGHUNT=1), and turned green with its fix.
# CHANGELOG.md 19.23.0 (Fixed) names each bug's mechanism and fix.

# ---------------------------------------------------------------------------
# BUG-273  hooks/lib/hook-common.sh hook_git_parse() and hook_each_git_segment()
#
# hook_git_parse worked out which repository a git command acts on from the cwd and
# the global `-C` options (BUG-102). It skipped `--git-dir` and `--work-tree` with
# their values and never used them, and it never looked at a GIT_DIR / GIT_WORK_TREE
# prefix. So `git --git-dir=<main checkout>/.git --work-tree=<main checkout> commit`,
# run from a feature worktree, was judged on the feature branch and allowed, while
# the commit landed on protected main.
# ---------------------------------------------------------------------------

# mk_protected_pair -- a repo whose main is protected (MAINR) and a worktree of it on
# feat/x (FEATW).
mk_protected_pair() {
  MAINR=$(mk_repo pb)
  git -C "$MAINR" branch -qM main
  mkdir -p "$MAINR/.sparkle"
  printf 'metadata_branch: main\nprotected_branches: [main]\n' > "$MAINR/.sparkle/sparkle-config.md"
  git -C "$MAINR" add -A && git -C "$MAINR" commit -qm cfg
  FEATW="$TEST_TMP/featw-$RANDOM$RANDOM"
  git -C "$MAINR" worktree add -q -b feat/x "$FEATW" 2>/dev/null
}

t "BUG-273 control: 'git -C <main checkout> commit' from a feature worktree is blocked"
  mk_protected_pair
  run_hook "git -C $MAINR commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273 control: a plain commit in the feature worktree is allowed"
  mk_protected_pair
  run_hook "git commit -m x" "$FEATW"
  expect_exit 0

t "BUG-273: 'git --git-dir=<main>/.git --work-tree=<main> commit' from a feature worktree is blocked"
  mk_protected_pair
  run_hook "git --git-dir=$MAINR/.git --work-tree=$MAINR commit -m x" "$FEATW"
  expect_exit 2
  expect_out "blocked a commit on 'main'"

t "BUG-273: the separate-word spelling 'git --git-dir <main>/.git commit' is blocked"
  mk_protected_pair
  run_hook "git --git-dir $MAINR/.git commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273: 'git --git-dir=<main>/.git --work-tree=. commit' (main's HEAD, this tree's files) is blocked"
  mk_protected_pair
  run_hook "git --git-dir=$MAINR/.git --work-tree=. commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273: 'GIT_DIR=<main>/.git git commit' from a feature worktree is blocked"
  mk_protected_pair
  run_hook "GIT_DIR=$MAINR/.git GIT_WORK_TREE=$MAINR git commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273: 'env GIT_DIR=<main>/.git git commit' from a feature worktree is blocked"
  mk_protected_pair
  run_hook "env GIT_DIR=$MAINR/.git GIT_WORK_TREE=$MAINR git commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273: a relative --git-dir resolves against the -C directory, as git resolves it"
  mk_protected_pair
  run_hook "git -C $MAINR --git-dir=.git --work-tree=. commit -m x" "$FEATW"
  expect_exit 2

t "BUG-273 control: '--git-dir' naming the feature worktree's own repository is allowed"
  mk_protected_pair
  run_hook "git --git-dir=$(git -C "$FEATW" rev-parse --absolute-git-dir) --work-tree=$FEATW commit -m x" "$MAINR"
  expect_exit 0

t "BUG-273 control: a --git-dir that does not exist is judged where the command runs"
  mk_protected_pair
  run_hook "git --git-dir=$TEST_TMP/no-such-dir/.git commit -m x" "$FEATW"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-277  hooks/protected-branch-guard.sh pull_names_other(), judge()
#
# On a protected branch the hook blocked `git merge --ff-only feat/x`: a
# fast-forward is still a merge that lands another branch's commits. But for
# `git pull` it asked only "can this create a merge COMMIT?" (BUG-108), so
# `--ff-only`, `--rebase`, or a source that happened to fast-forward all passed,
# whatever the source. `git pull --ff-only origin feat/x` on main -- fetch, then
# exactly the merge --ff-only the hook blocks -- landed feat/x on main. The
# allowance exists for "get latest", the branch's own upstream; a pull naming any
# other branch is now judged like the merge it runs.
# ---------------------------------------------------------------------------

# mk_pull_main -- an upstream whose feat/x is one commit ahead of main, and a clone on
# main with main protected. Sets PLC.
mk_pull_main() {
  local up
  up=$(mk_repo pullup)
  git -C "$up" branch -qM main
  git -C "$up" checkout -qb feat/x
  printf 'feature\n' > "$up/f.txt"; git -C "$up" add -A; git -C "$up" commit -qm feature
  git -C "$up" checkout -q main
  PLC=$(mktemp -d "$TEST_TMP/plc.XXXXXX")
  git clone -q -c core.autocrlf=false "$up" "$PLC"
  git -C "$PLC" config user.email t@example.invalid; git -C "$PLC" config user.name t
  mkdir -p "$PLC/.sparkle"
  printf 'metadata_branch: main\nprotected_branches: [main]\n' > "$PLC/.sparkle/sparkle-config.md"
  git -C "$PLC" fetch -q origin
}

t "BUG-277 control: 'git merge --ff-only origin/feat/x' on protected main is blocked"
  mk_pull_main
  run_hook "git merge --ff-only origin/feat/x" "$PLC"
  expect_exit 2

t "BUG-277 control: 'git pull --ff-only' of main's own upstream is allowed (get latest)"
  mk_pull_main
  run_hook "git pull --ff-only" "$PLC"
  expect_exit 0

t "BUG-277: 'git pull --ff-only origin feat/x' on protected main is blocked"
  mk_pull_main
  run_hook "git pull --ff-only origin feat/x" "$PLC"
  expect_exit 2
  expect_out "blocked a pull of another branch on 'main'"

t "BUG-277: 'git pull origin feat/x' that would fast-forward protected main is blocked"
  mk_pull_main
  run_hook "git pull origin feat/x" "$PLC"
  expect_exit 2

t "BUG-277: 'git pull --rebase origin feat/x' on protected main is blocked"
  mk_pull_main
  run_hook "git pull --rebase origin feat/x" "$PLC"
  expect_exit 2

t "BUG-277 control: Sparkle's own pulls of the current branch by name are allowed"
  mk_pull_main
  # context/close/merge-and-pr.md:313 (`git pull origin ${TARGET_BRANCH}`), and the
  # `git pull --rebase origin <branch>` of context/branch-routing.md:66 and
  # context/close/merge-and-pr.md:71, each run on the branch they name.
  run_hook "git pull origin main" "$PLC"
  expect_exit 0
  run_hook "git pull --rebase origin main" "$PLC"
  expect_exit 0
  run_hook "git pull --ff-only origin refs/heads/main:main" "$PLC"
  expect_exit 0

t "BUG-277 control: pulling another branch into an unprotected branch is allowed"
  mk_pull_main
  git -C "$PLC" checkout -qb feat/y
  run_hook "git pull --rebase origin main" "$PLC"
  expect_exit 0
  run_hook "git pull origin feat/x" "$PLC"
  expect_exit 0

# ---------------------------------------------------------------------------
# Run log items 7 and 40: `git merge --ff-only <remote>/<this branch>` on a protected branch
# lands only what the remote already holds for that branch, the same as `git pull --ff-only` of
# its own upstream (allowed), and a branch with no upstream set cannot use the pull. It is
# allowed. Every other merge is still blocked: each allowed case below has a refused twin.
# ---------------------------------------------------------------------------

t "item 40: 'git merge --ff-only origin/main' on protected main is allowed"
  mk_pull_main
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 0

t "item 40: the same merge is allowed on a main that has no upstream set"
  mk_pull_main
  git -C "$PLC" branch -q --unset-upstream main
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 0
  run_hook "git merge --ff-only refs/remotes/origin/main" "$PLC"
  expect_exit 0

t "item 40: a quiet fast-forward of the own ref, chained after a fetch, is allowed"
  mk_pull_main
  run_hook "git fetch origin && git merge --ff-only -q origin/main" "$PLC"
  expect_exit 0

t "item 40 twin: a fast-forward-only merge of another branch's ref is still blocked"
  mk_pull_main
  run_hook "git merge --ff-only origin/feat/x" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only feat/x" "$PLC"
  expect_exit 2

t "item 40 twin: a merge of the own ref without --ff-only is still blocked"
  mk_pull_main
  run_hook "git merge origin/main" "$PLC"
  expect_exit 2
  expect_out "blocked a merge on 'main'"

t "item 40 twin: --no-ff, --squash, a message or any other option still blocks"
  mk_pull_main
  run_hook "git merge --ff-only --no-ff origin/main" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only --squash origin/main" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only -m note origin/main" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only -s ours origin/main" "$PLC"
  expect_exit 2

t "item 40 twin: two branches in one merge still block, even when one is the own ref"
  mk_pull_main
  run_hook "git merge --ff-only origin/main origin/feat/x" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only" "$PLC"
  expect_exit 2

t "item 40 twin: another protected branch's own ref is not this branch's"
  mk_pull_main
  printf 'metadata_branch: main\nprotected_branches: [main, dev]\n' > "$PLC/.sparkle/sparkle-config.md"
  git -C "$PLC" checkout -qb dev
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 2

t "item 40 twin: a local branch that shadows the remote-tracking name is not the own ref"
  mk_pull_main
  git -C "$PLC" branch -q origin/main origin/feat/x
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 2
  run_hook "git merge --ff-only refs/remotes/origin/main" "$PLC"
  expect_exit 0

t "item 40 twin: a tag that shadows the remote-tracking name is not the own ref either"
  mk_pull_main
  git -C "$PLC" tag origin/main origin/feat/x
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 2

t "item 40 twin: a remote-tracking ref that does not exist is not allowed"
  mk_pull_main
  git -C "$PLC" update-ref -d refs/remotes/origin/main
  run_hook "git merge --ff-only origin/main" "$PLC"
  expect_exit 2

t "item 40: the block message names the route (fast-forward merge, and the upstream to set)"
  mk_pull_main
  run_hook "git merge origin/feat/x" "$PLC"
  expect_exit 2
  expect_out "git merge --ff-only <remote>/main"
  expect_out "--set-upstream-to"

t "item 40: a commit's block message does not carry the merge route"
  mk_pull_main
  run_hook "git commit -m x" "$PLC"
  expect_exit 2
  expect_no_out "--set-upstream-to"

# ---------------------------------------------------------------------------
# Run log items 13 and 41: the guard read the text of a here-document as commands, so a note
# that named `git merge` blocked a plain file append. The body of a here-document is data; the
# command carrying it, and every command after it, is still judged. A body that can run is
# still read (hooks/lib/hook-common.sh, hook_strip_heredocs).
# ---------------------------------------------------------------------------

t "items 13, 41: a here-document that only mentions git commands is allowed on protected main"
  mk_pull_main
  run_hook $'cat >> notes.md <<\'EOF\'\nnext: git merge feature, then git commit -m x and git push\nEOF' "$PLC"
  expect_exit 0
  run_hook $'cat >> notes.md <<EOF\nnext: git merge feature\nEOF' "$PLC"
  expect_exit 0
  run_hook $'echo done\ncat >> notes.md <<\'EOF\'\ngh pr merge 5 later\nEOF' "$PLC"
  expect_exit 0

t "items 13, 41 twin: the command before the here-document is still judged"
  mk_pull_main
  run_hook $'git commit -F - <<\'EOF\'\nmessage\nEOF' "$PLC"
  expect_exit 2
  run_hook $'git commit -m "$(cat <<\'EOF\'\nmessage\nEOF\n)"' "$PLC"
  expect_exit 2
  run_hook $'git merge feature <<\'EOF\'\nbody\nEOF' "$PLC"
  expect_exit 2

t "items 13, 41 twin: a command after the here-document is still judged"
  mk_pull_main
  run_hook $'cat > f <<\'EOF\'\nbody\nEOF\ngit commit -m x' "$PLC"
  expect_exit 2
  run_hook $'cat > f <<\'EOF\' && git commit -m x\nbody\nEOF' "$PLC"
  expect_exit 2

t "items 13, 41 twin: a body fed to a shell, or that expands a command, is still read"
  mk_pull_main
  run_hook $'bash <<\'EOF\'\ngit commit -m x\nEOF' "$PLC"
  expect_exit 2
  run_hook $'cat <<\'EOF\' | sh\ngit commit -m x\nEOF' "$PLC"
  expect_exit 2
  run_hook $'cat <<EOF\n$(git commit -m x)\nEOF' "$PLC"
  expect_exit 2

t "items 13, 41 twin: a here-document that never closes, or a << that is only quoted text, hides nothing"
  mk_pull_main
  run_hook $'cat <<\'EOF\'\ngit commit -m x' "$PLC"
  expect_exit 2
  run_hook $'echo "a <<EOF"\ngit commit -m x\nEOF' "$PLC"
  expect_exit 2

t "items 13, 41 twin: a PR merge fed in a here-document is still blocked, a mention of one is not"
  mk_pull_main
  run_hook $'gh pr merge 5 <<\'EOF\'\nbody\nEOF' "$PLC"
  expect_exit 2
  run_hook $'gh api graphql -F query=@- <<\'EOF\'\nmutation { mergePullRequest(input: {}) { clientMutationId } }\nEOF' "$PLC"
  expect_exit 2
  run_hook $'gh pr create --body-file - <<\'EOF\'\nrun gh pr merge 5 yourself\nEOF' "$PLC"
  expect_exit 0
