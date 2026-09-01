#!/usr/bin/env bash
# Repro tests for the PreToolUse guards. See .untracked/bug-hunt-2026-08-28.md.
#
# Each case asserts the guard's DOCUMENTED invariant, so each fails while the
# bug is unfixed and becomes a regression test the moment it is. BUG-01, 02 and
# 03 are fixed and their cases now run unconditionally; BUG-10 is still gated.

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-01  protected-branch-guard.sh — FIXED, kept as a regression test
#
# VERB used to be derived by grepping VERB_MATCH — which INCLUDES the
# `-C <path>` argument — for the words "merge"/"rebase"/"push", so a worktree
# path containing one of those words mis-typed the verb. For "push" and
# "rebase" the guard then took the section-3 branch and `exit 0`d, leaving
# invariant 1 ("never commit into a protected branch") unenforced entirely.
#
# Sparkle reached this on its own happy path: build-orchestrator-agent commits
# with `git -C "$WT"`, and $WT is named after the task slug — so a task called
# add-push-notifications or rebase-cleanup silently disabled the guard.
#
# The verb is now read from the subcommand token at the end of each match.
# ---------------------------------------------------------------------------

t "BUG-01: a commit onto a protected branch is blocked (worktree path contains 'push')"
  repo=$(mk_sparkle_repo "push-service")
  run_hook "$HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

t "BUG-01: a commit onto a protected branch is blocked (worktree path contains 'rebase')"
  repo=$(mk_sparkle_repo "rebase-cleanup")
  run_hook "$HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

t "BUG-01 control: the same commit under an ordinary path IS blocked"
  repo=$(mk_sparkle_repo "ordinary")
  run_hook "$HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2

t "BUG-01: the blocked verb is reported as the verb actually run"
  # A path containing "merge" still blocks, but names the wrong operation —
  # the same mis-typing, visible in the message rather than in the exit code.
  repo=$(mk_sparkle_repo "merge-helper")
  run_hook "$HOOK" "git -C $repo commit -m x" "$repo"
  expect_out "blocked a commit"

# ---------------------------------------------------------------------------
# BUG-02  secrets-scan-guard.sh — FIXED, kept as a regression test
#
# Same VERB-from-the-path defect, different blast radius. A `git commit` whose
# -C path contained "push" was scanned as a PUSH: the guard resolved @{u},
# found no upstream, and `exit 0`d -- so the staged diff, the content the
# commit was about to introduce, was never scanned for credentials at all.
# ---------------------------------------------------------------------------

# A credential-shaped string, assembled at run time from two halves.
#
# Written this way because the literal cannot appear in this file: Sparkle's own
# secrets-scan-guard is installed as a PreToolUse hook here and blocks any commit
# whose added content matches the AWS access-key shape -- it refused this very file,
# and the guard has no override, correctly. Splitting the literal is the remedy the
# guard's own message recommends. The fixture is still a real credential shape by the
# time it reaches the staged diff, which is what these cases exercise.
FAKE_AWS_KEY="AKIA""IOSFODNN7EXAMPLE"

stage_secret() { # stage_secret <repo>
  printf 'aws_key=%s\n' "$FAKE_AWS_KEY" > "$1/creds.txt"
  git -C "$1" add -A
}

t "BUG-02: a staged AWS key is blocked (worktree path contains 'push')"
  repo=$(mk_bare_repo "push-service")
  stage_secret "$repo"
  run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-02 control: the same staged key under an ordinary path IS blocked"
  repo=$(mk_bare_repo "ordinary")
  stage_secret "$repo"
  run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-03  secrets-scan-guard.sh — FIXED, kept as a regression test
#
# Added lines used to be selected with `grep -E '^\+[^+]'`, which dropped any
# added line whose own first character is '+' -- the diff renders it '++...'
# and the filter read that as a '+++' file header, so a credential on such a
# line was never scanned. The filter now excludes the three-character '+++ '
# header specifically, in one `added_lines` helper both diff paths read through.
# ---------------------------------------------------------------------------

t "BUG-03: an AWS key on an added line beginning with '+' is blocked"
  repo=$(mk_bare_repo "leadingplus")
  printf '+%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
  git -C "$repo" add -A
  run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

# ---------------------------------------------------------------------------
# BUG-10  protected-branch-guard.sh:105
#
# The rolling-branch check is `grep -qF "$b"` against the WHOLE command, so any
# branch name that merely CONTAINS "chore/sparkle-admin" or "sparkle-metadata"
# is treated as the shared branch itself. This gate has no override, so a
# force-push to a legitimately different branch cannot be completed at all.
# ---------------------------------------------------------------------------

t "BUG-10: force-pushing 'sparkle-metadata-backup' is not blocked as 'sparkle-metadata'"
if ! bug_gate BUG-10; then
  repo=$(mk_sparkle_repo "rolling")
  git -C "$repo" checkout -q -b feature/x
  run_hook "$HOOK" "git -C $repo push --force origin sparkle-metadata-backup" "$repo"
  expect_exit 0
fi

t "BUG-10 control: force-pushing the real 'sparkle-metadata' IS blocked"
if ! bug_gate BUG-10; then
  repo=$(mk_sparkle_repo "rolling2")
  git -C "$repo" checkout -q -b feature/x
  run_hook "$HOOK" "git -C $repo push --force origin sparkle-metadata" "$repo"
  expect_exit 2
fi
