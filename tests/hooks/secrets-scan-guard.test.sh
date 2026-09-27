#!/usr/bin/env bash
# Tests for hooks/secrets-scan-guard.sh — the PreToolUse backstop that blocks
# a git commit/push whose ADDED content matches a known credential shape.
#
# Same convention as tests/hooks/protected-branch-guard.test.sh: pipe real
# Claude Code PreToolUse JSON into the script against throwaway git repos, no
# mocking. Exit 2 = Claude Code's unconditional block signal; exit 0 = no
# decision, fall through to the normal permission flow.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

HOOK="${SECRETS_HOOK:-$(cd "$(dirname "$ASSERT")/../.." && pwd)/hooks/secrets-scan-guard.sh}"

# run_hook <command> <cwd> — builds the PreToolUse JSON via jq and pipes it
# to the hook. Sets STATUS and OUTPUT (stdout+stderr merged).
run_hook() {
  local cmd="$1" cwd="$2" json
  json=$(jq -n --arg cmd "$cmd" --arg cwd "$cwd" \
    '{tool_name:"Bash", tool_input:{command:$cmd}, cwd:$cwd}')
  OUTPUT=$(printf '%s' "$json" | bash "$HOOK" 2>&1)
  STATUS=$?
}

# stage <repo> <path> <content> — writes and `git add`s a file, without
# committing (for the commit-time checks, which scan the staged diff).
# Resets index AND working tree to HEAD first: run_hook never actually runs
# the git command it checks, so a prior case's staged-but-never-committed
# scratch file would otherwise still be sitting in the working tree and
# `git add -A` would re-stage it alongside this case's file.
stage() {
  local repo="$1" p="$2" content="$3"
  git -C "$repo" reset -q --hard
  git -C "$repo" clean -qfd
  mkdir -p "$repo/$(dirname "$p")"
  printf '%s\n' "$content" > "$repo/$p"
  git -C "$repo" add -A
}

# --- fast path: not a commit/push at all ------------------------------------

t "a non-commit, non-push git command is allowed without touching the filesystem"
  REPO=$(mk_repo)
  run_hook "git status" "$REPO"
  expect_exit 0

t "an unrelated command is allowed"
  run_hook "echo hello" "$REPO"
  expect_exit 0

# --- commit: scans staged (added) content -----------------------------------

t "a commit with no secret-shaped staged content is allowed"
  stage "$REPO" README.md "just some prose"
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 0

t "a commit introducing an AWS access key ID is blocked (exit 2)"
  stage "$REPO" config.env "AWS_ACCESS_KEY_ID=AKIAABCDEFGHIJKLMNOP"
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "a commit introducing a private key block is blocked"
  stage "$REPO" id_rsa "-----BEGIN RSA PRIVATE KEY-----"
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "Private key block"

t "a commit introducing a GitHub token is blocked"
  stage "$REPO" .env "GITHUB_TOKEN=ghp_123456789012345678901234567890123456"
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "GitHub token"

t "a commit introducing a generic quoted secret assignment is blocked"
  stage "$REPO" settings.py "API_KEY = \"sk-thisIsALongEnoughFakeToken123\""
  run_hook "git -C \"$REPO\" commit -m test" "$REPO"
  expect_exit 2
  expect_out "Generic secret-looking assignment"

t "removing a secret (deleted line only) is allowed — deletions never block"
  DEL_REPO=$(mk_repo)
  commit_files "$DEL_REPO" config.env
  write_file "$DEL_REPO" config.env "AWS_ACCESS_KEY_ID=AKIAABCDEFGHIJKLMNOP"
  git -C "$DEL_REPO" add -A
  git -C "$DEL_REPO" commit -qm "add secret before hook existed"
  # Now remove it — the diff for THIS commit has only a '-' line.
  write_file "$DEL_REPO" config.env "removed"
  git -C "$DEL_REPO" add -A
  run_hook "git -C \"$DEL_REPO\" commit -m \"remove secret\"" "$DEL_REPO"
  expect_exit 0

t "an unstaged secret (written but not git add'ed) does not block — nothing is being committed"
  UNSTAGED_REPO=$(mk_repo)
  write_file "$UNSTAGED_REPO" config.env "AWS_ACCESS_KEY_ID=AKIAABCDEFGHIJKLMNOP"
  run_hook "git -C \"$UNSTAGED_REPO\" commit -m test -- unrelated.txt" "$UNSTAGED_REPO"
  expect_exit 0

t "a non-git directory is allowed"
  NOTGIT="$TEST_TMP/not-a-repo-secrets"
  mkdir -p "$NOTGIT"
  run_hook "git -C \"$NOTGIT\" commit -m test" "$NOTGIT"
  expect_exit 0

t "cwd is used when no -C is present in the command"
  stage "$REPO" again.env "AWS_ACCESS_KEY_ID=AKIAZZZZZZZZZZZZZZZZ"
  run_hook "git commit -m test" "$REPO"
  expect_exit 2

# --- push: scans commits ahead of the resolved upstream ---------------------

t "push with no upstream configured is allowed — nothing safe to bound the scan by"
  PUSH_REPO=$(mk_repo)
  run_hook "git -C \"$PUSH_REPO\" push -u origin main" "$PUSH_REPO"
  expect_exit 0

t "push with an upstream and no secret in the outgoing range is allowed"
  # Simulate an upstream by pointing branch.<name>.{remote,merge} at a second
  # local branch — "." is git's pseudo-remote for "this same repository",
  # so @{u} resolves without a real remote being configured.
  PUSH_BRANCH=$(git -C "$PUSH_REPO" symbolic-ref --short HEAD)
  git -C "$PUSH_REPO" branch upstream-sim
  git -C "$PUSH_REPO" config branch."$PUSH_BRANCH".remote .
  git -C "$PUSH_REPO" config branch."$PUSH_BRANCH".merge refs/heads/upstream-sim
  commit_files "$PUSH_REPO" harmless.txt
  run_hook "git -C \"$PUSH_REPO\" push" "$PUSH_REPO"
  expect_exit 0

t "push with an upstream and a secret in the outgoing range is blocked"
  write_file "$PUSH_REPO" leaked.env "AWS_ACCESS_KEY_ID=AKIAABCDEFGHIJKLMNOP"
  git -C "$PUSH_REPO" add -A
  git -C "$PUSH_REPO" commit -qm "leak"
  run_hook "git -C \"$PUSH_REPO\" push" "$PUSH_REPO"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "push with zero outgoing commits (already up to date) is allowed"
  git -C "$PUSH_REPO" branch -f upstream-sim HEAD
  run_hook "git -C \"$PUSH_REPO\" push" "$PUSH_REPO"
  expect_exit 0

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-61: 'git commit && git push' still scans the staged diff the commit introduces"
  R61=$(mk_repo)
  stage "$R61" creds.env "AKIAABCDEFGHIJKLMNOP"
  run_hook "git commit -m wip && git push" "$R61"
  expect_exit 2
  expect_out "blocked a commit"

t "BUG-61 control: the same compound command over clean staged content is allowed"
  stage "$R61" notes.md "just prose"
  run_hook "git commit -m wip && git push" "$R61"
  expect_exit 0

t "BUG-62: 'git commit -am' scans the tracked changes it is about to stage"
  R62=$(mk_repo)
  commit_files "$R62" app.env
  printf 'AKIAABCDEFGHIJKLMNOP\n' > "$R62/app.env"     # modified, NOT staged
  run_hook "git commit -am wip" "$R62"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-62: 'git commit --all' is scanned the same way"
  run_hook "git commit --all -m wip" "$R62"
  expect_exit 2

t "BUG-62 control: a plain 'git commit' still ignores unstaged changes"
  run_hook "git commit -m wip" "$R62"
  expect_exit 0

t "BUG-62 control: '-a' inside the commit MESSAGE is not the --all flag"
  run_hook "git commit -m 'drop -a flag'" "$R62"
  expect_exit 0

# --- bug hunt follow-ups (docs/bug-hunt-2026-09-27-decisions.md, items 7 and 8) --

t "a commit that names a path scans that path's unstaged content"
  RP=$(mk_repo)
  commit_files "$RP" app.env
  printf 'AKIAABCDEFGHIJKLMNOP\n' > "$RP/app.env"      # modified, NOT staged
  run_hook "git commit app.env -m wip" "$RP"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "the path may follow a quoted message, or come after --"
  run_hook "git commit -m \"wip\" app.env" "$RP"
  expect_exit 2
  run_hook "git commit -m wip -- app.env" "$RP"
  expect_exit 2

t "a glob pathspec is read as a path, not expanded"
  run_hook "git commit -m wip '*.env'" "$RP"
  expect_exit 2

t "control: -m's value is not a path, even in a flag cluster or after --author"
  run_hook "git commit -m app.env" "$RP"
  expect_exit 0
  run_hook "git commit -sm wip" "$RP"
  expect_exit 0
  run_hook "git commit --author 'A <a@b.c>' -m wip" "$RP"
  expect_exit 0
  run_hook "git commit -m wip 2>&1" "$RP"
  expect_exit 0

# merge_with_resolved <repo> <resolution> — a feature branch and main each change
# the same line of conflict.txt; the merge is committed with <resolution> as the
# hand-resolved content, and an upstream is set to the pre-merge main so the merge
# is the only outgoing commit.
merge_with_resolved() {
  local r="$1" base
  base=$(git -C "$r" rev-parse --abbrev-ref HEAD)
  printf 'one\n' > "$r/conflict.txt"; git -C "$r" add -A; git -C "$r" commit -qm base
  git -C "$r" checkout -qb side
  printf 'side\n' > "$r/conflict.txt"; git -C "$r" commit -qam side
  git -C "$r" checkout -q "$base"
  printf 'main\n' > "$r/conflict.txt"; git -C "$r" commit -qam main
  git -C "$r" branch -f upstream-sim HEAD
  git -C "$r" config branch."$base".remote .
  git -C "$r" config branch."$base".merge refs/heads/upstream-sim
  git -C "$r" merge -q side >/dev/null 2>&1
  printf '%s\n' "$2" > "$r/conflict.txt"; git -C "$r" add -A; git -C "$r" commit -qm merged
}

t "push scans content typed while resolving a merge conflict"
  RM=$(mk_repo)
  merge_with_resolved "$RM" "AKIAABCDEFGHIJKLMNOP"
  run_hook "git push" "$RM"
  expect_exit 2
  expect_out "blocked a push"

t "control: a merge resolved with clean content pushes"
  RM2=$(mk_repo)
  merge_with_resolved "$RM2" "main and side"
  run_hook "git push" "$RM2"
  expect_exit 0
