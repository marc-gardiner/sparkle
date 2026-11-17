#!/usr/bin/env bash
# Tests for scripts/pr-title-scopes.sh: the scopes a project's own commits used for the files
# a PR changes (context/pr-conventions.md § Titles). A pure function of a git history.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

SCOPES="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/pr-title-scopes.sh"

run_scopes() { # run_scopes <repo> <args>...
  local repo="$1"; shift
  OUTPUT=$(cd "$repo" && bash "$SCOPES" "$@" 2>&1)
  STATUS=$?
}

# commit_as <repo> <subject> <file>... — one commit touching the files
commit_as() {
  local repo="$1" subject="$2"; shift 2
  local p
  for p in "$@"; do
    mkdir -p "$repo/$(dirname "$p")"
    printf '%s\n' "$subject" >> "$repo/$p"
  done
  git -C "$repo" add -A
  git -C "$repo" commit -qm "$subject"
}

# The fixture history: auth is used twice for src/auth, billing once for src/billing, one
# commit has no scope, one is not Conventional Commits, one is a merge-style subject.
R=$(mk_repo)
commit_as "$R" "feat(auth): add login" src/auth/login.ts
commit_as "$R" "fix(auth): trim the token" src/auth/login.ts src/auth/token.ts
commit_as "$R" "feat(billing): add invoices" src/billing/invoice.ts
commit_as "$R" "chore: bump deps" package.json
commit_as "$R" "Update the readme" README.md
commit_as "$R" "docs(site)!: rewrite the home page" site/index.md src/auth/login.ts

t "the scopes of the commits that touched a file, most used first"
  run_scopes "$R" --ref HEAD src/auth/login.ts
  expect_exit 0
  [ "$OUTPUT" = "$(printf 'auth\nsite')" ] && _ok || _no "expected auth then site" "$OUTPUT"

t "a file only one scope touched prints only that scope"
  run_scopes "$R" --ref HEAD src/billing/invoice.ts
  expect_exit 0
  [ "$OUTPUT" = "billing" ] && _ok || _no "expected billing" "$OUTPUT"

t "several files: the scope used on more of them ranks first"
  run_scopes "$R" --ref HEAD src/auth/login.ts src/auth/token.ts src/billing/invoice.ts
  expect_exit 0
  [ "$OUTPUT" = "$(printf 'auth\nbilling\nsite')" ] && _ok || _no "expected auth, billing, site" "$OUTPUT"

t "no scope fits: a file only an unscoped commit touched prints nothing"
  run_scopes "$R" --ref HEAD package.json README.md
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "no scope fits: a file no commit touched prints nothing"
  run_scopes "$R" --ref HEAD never/seen.ts
  expect_exit 0
  [ -z "$OUTPUT" ] && _ok || _no "expected no output" "$OUTPUT"

t "no scope is made up from the slug or the file name"
  run_scopes "$R" --ref HEAD src/auth/token.ts
  expect_exit 0
  expect_no_out "token"

t "--limit reads only the newest commits"
  run_scopes "$R" --ref HEAD --limit 1 src/auth/login.ts
  expect_exit 0
  [ "$OUTPUT" = "site" ] && _ok || _no "expected only site" "$OUTPUT"

t "with no files given, the branch's own changes against --ref are used"
  git -C "$R" branch -f base HEAD
  git -C "$R" checkout -qb work
  commit_as "$R" "wip" src/billing/invoice.ts
  run_scopes "$R" --ref base
  expect_exit 0
  [ "$OUTPUT" = "billing" ] && _ok || _no "expected billing" "$OUTPUT"

t "usage: an unknown flag exits 2"
  run_scopes "$R" --nope
  expect_exit 2

t "usage: a ref that does not exist exits 2"
  run_scopes "$R" --ref does-not-exist src/auth/login.ts
  expect_exit 2
  expect_out "ref not found"

t "usage: a --limit that is not a number exits 2"
  run_scopes "$R" --limit many src/auth/login.ts
  expect_exit 2
