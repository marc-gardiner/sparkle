#!/usr/bin/env bash
# Repro tests for hooks/secrets-scan-guard.sh and hooks/protected-branch-guard.sh.
# Found by the 2026-09-26 hunt (ROADMAP.md Phase 85). Not fixed yet.
#
# Every case below is gated behind bug_gate (tests/bug-hunt/gate.sh) so the
# ordinary `bash tests/run.sh` stays green. Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-31  hooks/secrets-scan-guard.sh:54 and hooks/protected-branch-guard.sh:72
#         (same VERB_MATCH regex, shared root cause, two files)
#
# VERB_MATCH is:
#   (^|[;&|]|[[:space:]])git([[:space:]]+-C[[:space:]]+("[^"]+"|[^[:space:]]+))?[[:space:]]+(commit|push)([[:space:]]|$)
# (protected-branch-guard.sh's copy also includes merge|rebase). The only
# thing tolerated between `git` and the subcommand is an optional `-C <path>`
# — the Phase 54 BUG-01/BUG-02 fix. Any OTHER global git flag (`-c key=val`,
# `--git-dir=`, `--no-pager`, ...) is not accounted for, so the whole
# alternation fails to match — not "misreads the verb", but "sees no git
# commit/push/merge/rebase at all" — and `[ -z "$VERB_MATCH" ] && exit 0`
# fires. Both hooks do zero I/O and allow the command unconditionally.
#
# hooks/workflow-transition-guard.sh:95 is NOT vulnerable to this shape: its
# verb pattern is `git[[:space:]]+([-a-zA-Z0-9=_/.]+[[:space:]]+)*commit`,
# which tolerates arbitrary flags before the subcommand. That pattern already
# exists in this codebase; secrets-scan-guard.sh and protected-branch-guard.sh
# just don't use it.
# ---------------------------------------------------------------------------

FAKE_AWS_KEY="AKIA""IOSFODNN7EXAMPLE"

t "BUG-31: secrets-scan-guard.sh still scans a commit carrying a global git flag"
  if bug_gate "BUG-31"; then
    repo=$(mk_bare_repo "globalflag")
    printf 'aws_key=%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
    git -C "$repo" add -A
    run_hook "$SECRETS_HOOK" "git -c commit.gpgsign=false -C $repo commit -m x" "$repo"
    expect_exit 2
    expect_out "AWS Access Key ID"
  fi

t "BUG-31 control: the same staged key with no global flag IS blocked"
  repo=$(mk_bare_repo "noglobalflag")
  printf 'aws_key=%s\n' "$FAKE_AWS_KEY" > "$repo/creds.txt"
  git -C "$repo" add -A
  run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "AWS Access Key ID"

t "BUG-31: protected-branch-guard.sh still blocks a commit carrying a global git flag"
  if bug_gate "BUG-31"; then
    repo=$(mk_sparkle_repo "globalflag2")
    run_hook "$HOOK" "git -c user.name=x -C $repo commit -m x" "$repo"
    expect_exit 2
    expect_out "protected_branches"
  fi

t "BUG-31 control: the same commit with no global flag IS blocked"
  repo=$(mk_sparkle_repo "noglobalflag2")
  run_hook "$HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "protected_branches"

# ---------------------------------------------------------------------------
# BUG-32  hooks/protected-branch-guard.sh:111
#
# Force-push detection is:
#   grep -qE -- '(^|[[:space:]])(-f|--force|--force-with-lease)([[:space:]=]|$)'
# `-f` is only matched as a standalone token. The combined short-flag form
# `-uf` (set-upstream + force in one token, an entirely ordinary git idiom)
# does not match `-f` bounded by whitespace on both sides, so IS_FORCE_PUSH
# stays 0 and the whole rolling-branch force-push block (section 3) is
# skipped — the command falls through to the bare `[ "$VERB" = "push" ] &&
# exit 0` and the force-push on a shared rolling branch is allowed.
# ---------------------------------------------------------------------------

t "BUG-32: a combined '-uf' force-push to a rolling branch is blocked"
  if bug_gate "BUG-32"; then
    repo=$(mk_sparkle_repo "combinedflag")
    git -C "$repo" checkout -q -b feature/x
    run_hook "$HOOK" "git -C $repo push -uf origin chore/sparkle-admin" "$repo"
    expect_exit 2
    expect_out "force-push"
  fi

t "BUG-32 control: '--force' (unambiguous long flag) to the same branch IS blocked"
  repo=$(mk_sparkle_repo "longflag")
  git -C "$repo" checkout -q -b feature/x
  run_hook "$HOOK" "git -C $repo push --force origin chore/sparkle-admin" "$repo"
  expect_exit 2
  expect_out "force-push"

# ---------------------------------------------------------------------------
# BUG-33  hooks/secrets-scan-guard.sh:134
#
# The generic "name = 'looks like a secret'" catch-all requires the value to
# be wrapped in a quote character:
#   (api[_-]?key|secret|password|passwd|access[_-]?key|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'][A-Za-z0-9/+=_-]{8,}["']
# Real .env files and shell `export` lines are conventionally UNQUOTED
# (`DATABASE_PASSWORD=abcdefgh12345678ijklmnop`), which never matches. A
# secret in exactly the most common secret-file convention is never even
# considered by the "generic" catch-all whose whole documented purpose is to
# catch what the seven vendor-specific formats miss.
# ---------------------------------------------------------------------------

t "BUG-33: an unquoted .env-style password assignment is blocked"
  if bug_gate "BUG-33"; then
    repo=$(mk_bare_repo "unquoted")
    printf 'DATABASE_PASSWORD=abcdefgh12345678ijklmnop\n' > "$repo/.env"
    git -C "$repo" add -A
    run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
    expect_exit 2
    expect_out "Generic secret-looking assignment"
  fi

t "BUG-33 control: the same password quoted IS blocked"
  repo=$(mk_bare_repo "quoted")
  printf 'DATABASE_PASSWORD="abcdefgh12345678ijklmnop"\n' > "$repo/.env"
  git -C "$repo" add -A
  run_hook "$SECRETS_HOOK" "git -C $repo commit -m x" "$repo"
  expect_exit 2
  expect_out "Generic secret-looking assignment"
