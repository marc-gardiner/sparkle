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

t "push with no upstream configured and no secret in its history is allowed (a first push is scanned, BUG-119)"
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

# --- bug hunt follow-ups (CHANGELOG.md 9.1.6, decisions 7 and 8) --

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

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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
  repo=$(mk_repo "push-service")
  stage_secret "$repo"
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-02 control: the same staged key under an ordinary path IS blocked"
  repo=$(mk_repo "ordinary")
  stage_secret "$repo"
  run_hook "git -C $repo commit -m x" "$repo"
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
  repo=$(mk_repo "leadingplus")
  printf '+%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
  git -C "$repo" add -A
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

# ---------------------------------------------------------------------------
# BUG-31  hooks/secrets-scan-guard.sh:54 and hooks/protected-branch-guard.sh:72
#         (same VERB_MATCH regex, shared root cause, two files) — FIXED, kept
#         as a regression test
#
# VERB_MATCH used to be:
#   (^|[;&|]|[[:space:]])git([[:space:]]+-C[[:space:]]+("[^"]+"|[^[:space:]]+))?[[:space:]]+(commit|push)([[:space:]]|$)
# (protected-branch-guard.sh's copy also included merge|rebase). The only
# thing tolerated between `git` and the subcommand was an optional `-C <path>`
# — the Phase 54 BUG-01/BUG-02 fix. Any OTHER global git flag (`-c key=val`,
# `--git-dir=`, `--no-pager`, ...) was not accounted for, so the whole
# alternation failed to match — not "misreads the verb", but "sees no git
# commit/push/merge/rebase at all" — and `[ -z "$VERB_MATCH" ] && exit 0`
# fired. Both hooks did zero I/O and allowed the command unconditionally.
#
# hooks/workflow-transition-guard.sh (removed in ROADMAP.md Phase 97) was NOT
# vulnerable to this shape: its
# verb pattern is `git[[:space:]]+([-a-zA-Z0-9=_/.]+[[:space:]]+)*commit`,
# which tolerates arbitrary flags before the subcommand. Both hooks now use
# an equivalently tolerant token group instead of the narrow `-C`-only one.
# ---------------------------------------------------------------------------

t "BUG-31: secrets-scan-guard.sh still scans a commit carrying a global git flag"
  repo=$(mk_repo "globalflag")
  printf 'aws_key=%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
  git -C "$repo" add -A
  run_hook "git -c commit.gpgsign=false -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-31 control: the same staged key with no global flag IS blocked"
  repo=$(mk_repo "noglobalflag")
  printf 'aws_key=%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
  git -C "$repo" add -A
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

# ---------------------------------------------------------------------------
# BUG-33  hooks/secrets-scan-guard.sh:134 — FIXED, kept as a regression test
#
# The generic "name = 'looks like a secret'" catch-all used to require the
# value to be wrapped in a quote character:
#   (api[_-]?key|secret|password|passwd|access[_-]?key|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'][A-Za-z0-9/+=_-]{8,}["']
# Real .env files and shell `export` lines are conventionally UNQUOTED
# (`DATABASE_PASSWORD=abcdefgh12345678ijklmnop`), which never matched. A
# secret in exactly the most common secret-file convention was never even
# considered by the "generic" catch-all whose whole documented purpose is to
# catch what the seven vendor-specific formats miss.
# ---------------------------------------------------------------------------

t "BUG-33: an unquoted .env-style password assignment is blocked"
  repo=$(mk_repo "unquoted")
  printf 'DATABASE_PASSWORD=abcdefgh12345678ijklmnop\n' > "$repo/.env"
  git -C "$repo" add -A
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "Generic secret-looking assignment"

t "BUG-33 control: the same password quoted IS blocked"
  repo=$(mk_repo "quoted")
  printf 'DATABASE_PASSWORD="abcdefgh12345678ijklmnop"\n' > "$repo/.env"
  git -C "$repo" add -A
  run_hook "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "Generic secret-looking assignment"

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the hook as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it.

# A fake AWS key, assembled so this file never carries the credential shape
# itself (the secrets hook must not fire on the test suite's own commits).
FAKE_AWS_KEY="AKIA""ABCDEFGHIJKLMNOP"

# stage_text <repo> <path> <text> -- writes <text> to <path> and stages it.
stage_text() {
  mkdir -p "$1/$(dirname "$2")"
  printf '%s\n' "$3" > "$1/$2"
  git -C "$1" add -- "$2"
}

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

t "BUG-100: a staged secret is still caught when the commit message mentions 'push'"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook 'git commit -m "fix the push step"' "$R"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-100 control: the same staged secret with a plain message is caught"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook 'git commit -m "prepare it"' "$R"
  expect_exit 2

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

t "BUG-102: 'git commit --amend -C HEAD' with a staged secret is caught"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "git commit --amend -C HEAD" "$R"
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

t "BUG-103: '(git commit -m x)' with a staged secret is caught"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "(git commit -m x)" "$R"
  expect_exit 2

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
  R=$(mk_repo)
  mk_pushed "$R"
  B=$(git -C "$R" symbolic-ref --short HEAD)
  git -C "$R" checkout -qb leaky
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  git -C "$R" checkout -q "$B"
  run_hook "git push origin leaky" "$R"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-106 control: pushing the current branch that carries a secret commit is blocked"
  R=$(mk_repo)
  mk_pushed "$R"
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  run_hook "git push" "$R"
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
  R=$(mk_repo)
  git -C "$R" config color.ui always
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "git commit -m x" "$R"
  expect_exit 2

t "BUG-107: an outgoing secret is caught on push when the repo sets color.diff=always"
  R=$(mk_repo)
  mk_pushed "$R"
  git -C "$R" config color.diff always
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  run_hook "git push" "$R"
  expect_exit 2

t "BUG-107 control: color.ui=never still catches the staged secret"
  R=$(mk_repo)
  git -C "$R" config color.ui never
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "git commit -m x" "$R"
  expect_exit 2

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
  R=$(mk_repo)
  stage_text "$R" key.asc "-----BEGIN PGP ""PRIVATE KEY BLOCK-----"
  run_hook "git commit -m x" "$R"
  expect_exit 2
  expect_out "Private key block"

t "BUG-112: a staged PKCS#8 encrypted private key is caught"
  R=$(mk_repo)
  stage_text "$R" key.pem "-----BEGIN ENCRYPTED ""PRIVATE KEY-----"
  run_hook "git commit -m x" "$R"
  expect_exit 2

t "BUG-112 control: a staged RSA private key is caught"
  R=$(mk_repo)
  stage_text "$R" key.pem "-----BEGIN RSA ""PRIVATE KEY-----"
  run_hook "git commit -m x" "$R"
  expect_exit 2

t "BUG-100: a staged secret is caught when a read-only git command comes first ('git status && git commit')"
  R=$(mk_repo)
  stage_text "$R" app.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  run_hook "git status && git commit -m x" "$R"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-119  hooks/secrets-scan-guard.sh (scan, push branch)
#
# A branch's first push was never scanned: with no upstream, `@{u}` did not
# resolve and the hook allowed "rather than guess a range" (the remediation
# document's INFO-1). Every Sparkle task branch's first push is `git push -u`,
# so its commits were covered only by the commit-time scan. The push range is
# now the pushed refs minus every remote-tracking ref, which needs no upstream.
# ---------------------------------------------------------------------------

t "BUG-119: a branch's first push (no upstream yet) carrying a secret commit is blocked"
  R=$(mk_repo)
  mk_pushed "$R"
  git -C "$R" checkout -qb feature/leaky
  stage_text "$R" leaked.env "AWS_ACCESS_KEY_ID=$FAKE_AWS_KEY"
  git -C "$R" commit -qm "add env"
  run_hook "git push -u origin feature/leaky" "$R"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-119 control: a branch's first push with clean commits is allowed"
  R=$(mk_repo)
  mk_pushed "$R"
  git -C "$R" checkout -qb feature/clean
  commit_files "$R" clean.txt
  run_hook "git push -u origin feature/clean" "$R"
  expect_exit 0

# --- bug hunt 2026-11-07 ----------------------------------------------------------
#
# Each case below was red against the hook as it stood (a gated repro in
# tests/bug-hunt/, run with SPARKLE_BUGHUNT=1), and turned green with its fix.
# CHANGELOG.md 19.23.0 (Fixed) names each bug's mechanism and fix.

# ---------------------------------------------------------------------------
# BUG-273  hooks/lib/hook-common.sh hook_git_parse()
#
# `--git-dir`/`--work-tree` were skipped and never used, so a commit run with
# `--git-dir=<repo>/.git` from another repository scanned the OTHER repository's
# index, and a credential staged in <repo> was committed unread.
# ---------------------------------------------------------------------------

# mk_leak_pair -- repo LEAKR with a credential staged, and an unrelated clean repo CLEANR.
mk_leak_pair() {
  LEAKR=$(mk_repo leak); CLEANR=$(mk_repo clean)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" > "$LEAKR/leak.txt"
  git -C "$LEAKR" add leak.txt
}

t "BUG-273 control: 'git -C <repo> commit' with a staged credential is blocked"
  mk_leak_pair
  run_hook "git -C $LEAKR commit -m x" "$CLEANR"
  expect_exit 2

t "BUG-273 control: a plain commit in the clean repository is allowed"
  mk_leak_pair
  run_hook "git commit -m x" "$CLEANR"
  expect_exit 0

t "BUG-273: 'git --git-dir=<repo>/.git --work-tree=<repo> commit' with a staged credential is blocked"
  mk_leak_pair
  run_hook "git --git-dir=$LEAKR/.git --work-tree=$LEAKR commit -m x" "$CLEANR"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-273: 'GIT_DIR=<repo>/.git git commit' with a staged credential is blocked"
  mk_leak_pair
  run_hook "GIT_DIR=$LEAKR/.git git commit -m x" "$CLEANR"
  expect_exit 2

t "BUG-273: 'env GIT_DIR=<repo>/.git git commit' with a staged credential is blocked"
  mk_leak_pair
  run_hook "env GIT_DIR=$LEAKR/.git GIT_WORK_TREE=$LEAKR git commit -m x" "$CLEANR"
  expect_exit 2

# ---------------------------------------------------------------------------
# BUG-276  hooks/secrets-scan-guard.sh scan(), added_before(), untracked_lines()
#
# The hook runs BEFORE the Bash command, and for a plain `git commit` it scanned
# only what was staged at that moment. In `git add leak.txt && git commit -m x` --
# the shape Sparkle's own instructions use (context/build-steps/spec-dropped.md) --
# nothing is staged yet when the hook looks, so the credential the `add` was about
# to stage was never read and the commit landed. A commit that an earlier
# `git add`/`git stage` in the same command feeds now also scans the unstaged diff
# and every untracked file that is not ignored.
# ---------------------------------------------------------------------------

# mk_unstaged_leak -- a repo with a credential in a new, unstaged file. Sets ULR.
mk_unstaged_leak() {
  ULR=$(mk_repo uleak)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" > "$ULR/leak.txt"
}

t "BUG-276 control: 'git commit -am x' over a tracked file now holding a credential is blocked"
  ULR=$(mk_repo uleak)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" >> "$ULR/.baseline"   # .baseline is tracked by mk_repo
  run_hook "git commit -am x" "$ULR"
  expect_exit 2

t "BUG-276 control: a plain 'git commit' with nothing staged ignores an untracked credential"
  mk_unstaged_leak
  run_hook "git commit -m x" "$ULR"
  expect_exit 0

t "BUG-276: 'git add leak.txt && git commit -m x' with a credential in leak.txt is blocked"
  mk_unstaged_leak
  run_hook "git add leak.txt && git commit -m x" "$ULR"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-276: 'git add -A; git commit -m x' with a credential in an untracked file is blocked"
  mk_unstaged_leak
  run_hook "git add -A; git commit -m x" "$ULR"
  expect_exit 2

t "BUG-276: 'git stage leak.txt && git commit -m x' is blocked the same way"
  mk_unstaged_leak
  run_hook "git stage leak.txt && git commit -m x" "$ULR"
  expect_exit 2

t "BUG-276: 'git add -u && git commit' over a tracked file now holding a credential is blocked"
  ULR=$(mk_repo uleak)
  printf 'key = "%s"\n' "$FAKE_AWS_KEY" >> "$ULR/.baseline"
  run_hook "git add -u && git commit -m x" "$ULR"
  expect_exit 2

t "BUG-276 control: an ignored file holding a credential does not block 'git add -A && git commit'"
  mk_unstaged_leak
  printf 'leak.txt\n' > "$ULR/.gitignore"
  run_hook "git add -A && git commit -m x" "$ULR"
  expect_exit 0

t "BUG-276 control: an add in another repository does not widen this one's scan"
  mk_unstaged_leak
  OTHER=$(mk_repo other)
  run_hook "git -C $OTHER add -A && git commit -m x" "$ULR"
  expect_exit 0
