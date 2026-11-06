#!/usr/bin/env bash
# Bug hunt 2026-11-06, area A: repros for the PreToolUse guards
# (hooks/protected-branch-guard.sh, hooks/secrets-scan-guard.sh and the shared
# hooks/lib/hook-common.sh). See .untracked/bug-hunt-2026-11-06-a.md.
#
# Each case asserts the guard's DOCUMENTED invariant, so it fails while the bug
# is unfixed and becomes a regression test the moment it is. Gated: see gate.sh.

# shellcheck source=gate.sh
. "$(dirname "$0")/gate.sh"

PB_HOOK="$BUGHUNT_ROOT/hooks/protected-branch-guard.sh"
SS_HOOK="$BUGHUNT_ROOT/hooks/secrets-scan-guard.sh"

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
if ! bug_gate BUG-100; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" 'git commit -m "fix the push step"' "$R"
  expect_exit 2
  expect_out "blocked a commit"
fi

t "BUG-100: a commit whose message mentions 'rebase' is still blocked on a protected branch"
if ! bug_gate BUG-100; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git commit -m 'stop the rebase loop'" "$R"
  expect_exit 2
  expect_out "blocked a commit"
fi

t "BUG-100 control: the same commit with a plain message is blocked"
  R=$(mk_protected)
  run_hook "$PB_HOOK" 'git commit -m "fix the step"' "$R"
  expect_exit 2

t "BUG-100: a staged secret is still caught when the commit message mentions 'push'"
if ! bug_gate BUG-100; then
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" 'git commit -m "fix the push step"' "$R"
  expect_exit 2
  expect_out "AWS Access Key ID"
fi

t "BUG-100 control: the same staged secret with a plain message is caught"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" 'git commit -m "prepare it"' "$R"
  expect_exit 2

t "BUG-100: 'git log --grep merge' on a protected branch is not blocked (it is a read)"
if ! bug_gate BUG-100; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" 'git log --grep merge' "$R"
  expect_exit 0
fi

# ---------------------------------------------------------------------------
# BUG-101  hooks/lib/hook-common.sh:137-152 (hook_each_git_segment) and
#          hooks/protected-branch-guard.sh:114,140 (HEAD read at hook time)
#
# A PreToolUse hook runs BEFORE the command, so `git symbolic-ref HEAD` gives
# the branch the command STARTS on. hook_each_git_segment tracks a `cd` from
# segment to segment (the BUG-66 fix) but not a `git checkout`/`git switch`.
# `git checkout main && git merge feature/x` from a feature branch is judged on
# the feature branch and allowed: a local merge into a protected branch, the
# exact thing invariant 1 names. The mirror image is a false block:
# `git checkout -b task/x && git commit -m x` from main is judged on main and
# refused, though the commit lands on the new branch -- the branch-off shape
# the guard's own message tells the agent to use.
# ---------------------------------------------------------------------------

t "BUG-101: switching to a protected branch and committing in one command is blocked"
if ! bug_gate BUG-101; then
  R=$(mk_protected)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb feature/x
  run_hook "$PB_HOOK" "git checkout $B && git commit -m x" "$R"
  expect_exit 2
fi

t "BUG-101: switching to a protected branch and merging into it in one command is blocked"
if ! bug_gate BUG-101; then
  R=$(mk_protected)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb feature/x
  run_hook "$PB_HOOK" "git switch $B && git merge feature/x" "$R"
  expect_exit 2
fi

t "BUG-101: switching to the rolling branch and rebasing it in one command is blocked"
if ! bug_gate BUG-101; then
  R=$(mk_repo)
  git -C "$R" branch chore/sparkle-admin
  run_hook "$PB_HOOK" "git switch chore/sparkle-admin && git rebase origin/main" "$R"
  expect_exit 2
  expect_out "rolling branch"
fi

t "BUG-101: branching off a protected branch and committing on the new branch is allowed"
if ! bug_gate BUG-101; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git checkout -b task/x && git commit -m x" "$R"
  expect_exit 0
fi

t "BUG-101 control: a commit on a feature branch is allowed"
  R=$(mk_protected)
  git -C "$R" checkout -qb feature/x
  run_hook "$PB_HOOK" "git commit -m x" "$R"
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
if ! bug_gate BUG-102; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git commit -C HEAD" "$R"
  expect_exit 2
fi

t "BUG-102: a commit whose message contains ' -C ' on a protected branch is blocked"
if ! bug_gate BUG-102; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" 'git commit -m "honour git -C paths"' "$R"
  expect_exit 2
fi

t "BUG-102: 'git commit --amend -C HEAD' with a staged secret is caught"
if ! bug_gate BUG-102; then
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" "git commit --amend -C HEAD" "$R"
  expect_exit 2
fi

t "BUG-102 control: a real 'git -C <repo> commit' from elsewhere is judged in <repo>"
  R=$(mk_protected)
  OTHER=$(mktemp -d "$TEST_TMP/elsewhere.XXXXXX")
  run_hook "$PB_HOOK" "git -C $R commit -m x" "$OTHER"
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
if ! bug_gate BUG-103; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "(git commit -m x)" "$R"
  expect_exit 2
fi

t "BUG-103: '(cd <protected> && git commit -m x)' from another directory is blocked"
if ! bug_gate BUG-103; then
  R=$(mk_protected)
  OTHER=$(mk_repo other)
  run_hook "$PB_HOOK" "(cd $R && git commit -m x)" "$OTHER"
  expect_exit 2
fi

t "BUG-103: \"bash -c 'git commit -m x'\" on a protected branch is blocked"
if ! bug_gate BUG-103; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "bash -c 'git commit -m x'" "$R"
  expect_exit 2
fi

t "BUG-103: '(git commit -m x)' with a staged secret is caught"
if ! bug_gate BUG-103; then
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" "(git commit -m x)" "$R"
  expect_exit 2
fi

t "BUG-103 control: 'cd <protected> && git commit -m x' from another directory is blocked"
  R=$(mk_protected)
  OTHER=$(mk_repo other)
  run_hook "$PB_HOOK" "cd $R && git commit -m x" "$OTHER"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-105  hooks/protected-branch-guard.sh:98-119 (check_rolling)
#
# A rebase is judged only against the branch checked out NOW. `git rebase
# <upstream> <branch>` checks <branch> out first and rewrites it
# (https://git-scm.com/docs/git-rebase: "If <branch> is specified, git rebase
# will perform an automatic git switch <branch> before doing anything else").
# From any other branch, `git rebase origin/main chore/sparkle-admin` rewrites
# the shared rolling branch and the guard allows it.
# ---------------------------------------------------------------------------

t "BUG-105: 'git rebase <upstream> chore/sparkle-admin' from another branch is blocked"
if ! bug_gate BUG-105; then
  R=$(mk_repo)
  git -C "$R" branch chore/sparkle-admin
  run_hook "$PB_HOOK" "git rebase main chore/sparkle-admin" "$R"
  expect_exit 2
  expect_out "rolling branch"
fi

t "BUG-105: 'git rebase --onto main x chore/sparkle-admin' from another branch is blocked"
if ! bug_gate BUG-105; then
  R=$(mk_repo)
  git -C "$R" branch chore/sparkle-admin
  run_hook "$PB_HOOK" "git rebase --onto main x chore/sparkle-admin" "$R"
  expect_exit 2
fi

t "BUG-105 control: 'git rebase main' while ON chore/sparkle-admin is blocked"
  R=$(mk_repo)
  git -C "$R" checkout -qb chore/sparkle-admin
  run_hook "$PB_HOOK" "git rebase main" "$R"
  expect_exit 2

t "BUG-105 control: 'git rebase main feature/x' from another branch is allowed"
  R=$(mk_repo)
  git -C "$R" branch feature/x
  run_hook "$PB_HOOK" "git rebase main feature/x" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-106  hooks/secrets-scan-guard.sh:174-187 (scan, push branch)
#
# A push is scanned as `<HEAD's upstream>..HEAD`, whatever the push names.
# `git push origin other-branch` from a clean, up-to-date branch counts 0
# outgoing commits on HEAD and exits 0, so a secret committed on other-branch
# leaves the machine unscanned. The refs being pushed are in the command; the
# range should come from them (for example `<ref> --not --remotes`).
# ---------------------------------------------------------------------------

# mk_pushed <repo> -- gives <repo> a bare origin and pushes its current branch with -u.
mk_pushed() {
  local bare
  bare=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare "$bare"
  git -C "$1" remote add origin "$bare"
  git -C "$1" push -q -u origin HEAD >/dev/null 2>&1
}

t "BUG-106: pushing another branch that carries a secret commit is blocked"
if ! bug_gate BUG-106; then
  R=$(mk_repo)
  mk_pushed "$R"
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb leaky
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  git -C "$R" checkout -q "$B"
  run_hook "$SS_HOOK" "git push origin leaky" "$R"
  expect_exit 2
  expect_out "AWS Access Key ID"
fi

t "BUG-106 control: pushing the current branch that carries a secret commit is blocked"
  R=$(mk_repo)
  mk_pushed "$R"
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  run_hook "$SS_HOOK" "git push" "$R"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-107  hooks/secrets-scan-guard.sh:169,172,187 (git diff / git log -p)
#
# The diff is read with porcelain `git diff` / `git log -p`, which honour the
# user's config. With `color.ui = always` (or `color.diff = always`) every
# added line starts with an ANSI escape, not '+', so added_lines() returns
# nothing and the scan passes. `--no-color` (and `--no-ext-diff`, `--no-textconv`
# for the same reason) makes the output the hook parses independent of config.
# ---------------------------------------------------------------------------

t "BUG-107: a staged secret is caught when the repo sets color.ui=always"
if ! bug_gate BUG-107; then
  R=$(mk_repo)
  git -C "$R" config color.ui always
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" "git commit -m x" "$R"
  expect_exit 2
fi

t "BUG-107: an outgoing secret is caught on push when the repo sets color.diff=always"
if ! bug_gate BUG-107; then
  R=$(mk_repo)
  mk_pushed "$R"
  git -C "$R" config color.diff always
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  run_hook "$SS_HOOK" "git push" "$R"
  expect_exit 2
fi

t "BUG-107 control: color.ui=never still catches the staged secret"
  R=$(mk_repo)
  git -C "$R" config color.ui never
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "$SS_HOOK" "git commit -m x" "$R"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-108  hooks/protected-branch-guard.sh:73,168-177 (VERBS_RE, judge)   ⚑
#
# Invariant 1 is "never commit OR merge locally into a protected branch", and
# the header explains why `merge` was added beside `commit`: "a merge commit
# lands without ever invoking `git commit`". `git revert` and `git cherry-pick`
# (and `git am`, and a non-fast-forward `git pull`) land a commit the same way,
# and are not watched. ⚑ The fix widens what the hook blocks; see the doc.
# ---------------------------------------------------------------------------

t "BUG-108: 'git revert --no-edit HEAD' on a protected branch is blocked"
if ! bug_gate BUG-108; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git revert --no-edit HEAD" "$R"
  expect_exit 2
fi

t "BUG-108: 'git cherry-pick <commit>' on a protected branch is blocked"
if ! bug_gate BUG-108; then
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git cherry-pick abc1234" "$R"
  expect_exit 2
fi

t "BUG-108 control: 'git cherry-pick <commit>' on a feature branch is allowed"
  R=$(mk_protected)
  git -C "$R" checkout -qb feature/x
  run_hook "$PB_HOOK" "git cherry-pick abc1234" "$R"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-112  hooks/secrets-scan-guard.sh:131 (Private key block pattern)
#
# The pattern lists PGP explicitly -- `-----BEGIN (RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----`
# -- but an armored PGP secret key's header is `-----BEGIN PGP PRIVATE KEY BLOCK-----`
# (RFC 4880 section 6.2), so the `PGP ` alternative can never match a real one. A
# PKCS#8 encrypted key (`-----BEGIN ENCRYPTED PRIVATE KEY-----`, RFC 7468
# section 11) is missed the same way.
# ---------------------------------------------------------------------------

t "BUG-112: a staged armored PGP private key is caught"
if ! bug_gate BUG-112; then
  R=$(mk_repo)
  stage_text "$R" key.asc "-----BEGIN PGP ""PRIVATE KEY BLOCK-----"
  run_hook "$SS_HOOK" "git commit -m x" "$R"
  expect_exit 2
  expect_out "Private key block"
fi

t "BUG-112: a staged PKCS#8 encrypted private key is caught"
if ! bug_gate BUG-112; then
  R=$(mk_repo)
  stage_text "$R" key.pem "-----BEGIN ENCRYPTED ""PRIVATE KEY-----"
  run_hook "$SS_HOOK" "git commit -m x" "$R"
  expect_exit 2
fi

t "BUG-112 control: a staged RSA private key is caught"
  R=$(mk_repo)
  stage_text "$R" key.pem "-----BEGIN RSA ""PRIVATE KEY-----"
  run_hook "$SS_HOOK" "git commit -m x" "$R"
  expect_exit 2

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
if ! bug_gate BUG-113; then
  R=$(mk_repo)
  B=$(git -C "$R" symbolic-ref --short HEAD)
  mkdir -p "$R/.sparkle"
  printf 'metadata_branch: %s\nprotected_branches:\n  - %s\n  - dev\npr_target: %s\n' "$B" "$B" "$B" > "$R/.sparkle/sparkle-config.md"
  run_hook "$PB_HOOK" "git commit -m x" "$R"
  expect_exit 2
fi

t "BUG-113 control: the flow-style list protects its branch"
  R=$(mk_protected)
  run_hook "$PB_HOOK" "git commit -m x" "$R"
  expect_exit 2

# The words of invariant 2, assembled so this file's own text never trips the
# installed hook when a command line quotes it (which is BUG-117 itself).
GPM="gh pr ""merge"

# ---------------------------------------------------------------------------
# BUG-116  hooks/protected-branch-guard.sh:61-69 (invariant 2)
#
# "Never `gh pr merge` -- unconditional": the check is one regex for those
# three words. The same merge through the REST endpoint the gh CLI wraps,
# `gh api -X PUT repos/<owner>/<repo>/pulls/<n>/merge`
# (https://docs.github.com/en/rest/pulls/pulls#merge-a-pull-request), is not
# matched, falls through the git fast path and exits 0. An agent refused on
# the first spelling is one retry away from the same auto-merge.
# ---------------------------------------------------------------------------

t "BUG-116: merging a PR through 'gh api ... /pulls/<n>/merge' is blocked"
if ! bug_gate BUG-116; then
  R=$(mk_repo)
  run_hook "$PB_HOOK" "gh api -X PUT repos/acme/app/pulls/7/merge -f merge_method=squash" "$R"
  expect_exit 2
fi

t "BUG-116 control: the CLI's own PR merge command is blocked"
  R=$(mk_repo)
  run_hook "$PB_HOOK" "$GPM 7 --squash" "$R"
  expect_exit 2

t "BUG-116 control: reading a PR through 'gh api' is allowed"
  R=$(mk_repo)
  run_hook "$PB_HOOK" "gh api repos/acme/app/pulls/7" "$R"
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
if ! bug_gate BUG-117; then
  R=$(mk_repo)
  git -C "$R" checkout -qb feature/x
  run_hook "$PB_HOOK" "git commit -m \"docs: explain why $GPM is blocked\"" "$R"
  expect_exit 0
fi

t "BUG-117: grepping for the PR-merge command is not refused"
if ! bug_gate BUG-117; then
  R=$(mk_repo)
  run_hook "$PB_HOOK" "grep -rn \"never $GPM is\" commands/" "$R"
  expect_exit 0
fi
