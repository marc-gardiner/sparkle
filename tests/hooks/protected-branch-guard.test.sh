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
