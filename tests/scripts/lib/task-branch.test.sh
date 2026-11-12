#!/usr/bin/env bash
# Tests for scripts/lib/task-branch.sh, the one reader of the task-branch prefixes (the TYPE
# VALUES in taxonomy://SCOUT_TASK_FIELDS). commit-guard C6-C9, scout-ready's in-progress lookup,
# scout-graph-check G4, worktree-setup.sh and hooks/dispatch-record.sh all ask it; their own
# tests cover what each does with the answer. This file pins the reader.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

ROOT_DIR="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
LIB="$ROOT_DIR/scripts/lib/task-branch.sh"

# tb <function> <args>... -- runs one function of the helper in a fresh shell.
tb() {
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; "$@" 2>&1)
  STATUS=$?
}

t "the types are the taxonomy's TYPE VALUES, in order"
  tb tb_types
  expect_exit 0
  OUTPUT=$(printf '%s' "$OUTPUT" | tr '\n' ' ')
  expect_out "feat fix refactor perf docs test build ci chore"

t "the transcript tool (Python) reads the same set from the same block"
  py=$(command -v python3 || command -v python)
  want=$(. "$LIB"; tb_types | tr '\n' ' ')
  got=$(cd "$ROOT_DIR/templates" && "$py" -c 'import claude_transcript_to_md as m; print(" ".join(m.task_branch_types()) + " ")' 2>&1 | tr -d '\r')
  [ -n "$py" ] && [ "$got" = "$want" ]; STATUS=$?
  OUTPUT="shell: [$want] python: [$got]"
  expect_exit 0

t "a task branch gives its slug, for every type"
  for ty in feat fix refactor perf docs test build ci chore; do
    tb tb_slug_of "$ty/login-form"
    expect_exit 0
    expect_out "login-form"
  done

t "a branch outside the set is not a task branch: feature/, task/, wip/, main, a bare type"
  for b in feature/login task/login wip/login main fix fix/ Feat/login; do
    tb tb_slug_of "$b"
    expect_exit 1
  done

t "the admin branches are not task branches, though chore is a type"
  for b in chore/sparkle-admin chore/sparkle-init chore/sparkle-learning; do
    tb tb_slug_of "$b"
    expect_exit 1
  done
  tb tb_slug_of chore/bump-deps
  expect_exit 0
  expect_out "bump-deps"

t "a missing taxonomy is exit 2, never 'not a task branch' (callers fail closed)"
  OUTPUT=$(TB_TAXONOMY="$TEST_TMP/none.md"; . "$LIB"; tb_slug_of fix/login; echo "rc=$?"; echo "$TB_WHY")
  STATUS=0
  expect_out "rc=2"
  expect_out "the taxonomy is missing"

t "a taxonomy with no TYPE VALUES block is exit 2 too"
  printf '## `taxonomy://SCOUT_TASK_FIELDS`\n\n```\nMODEL VALUES (exact strings, case-sensitive):\n  sonnet\n```\n' > "$TEST_TMP/notypes.md"
  OUTPUT=$(TB_TAXONOMY="$TEST_TMP/notypes.md"; . "$LIB"; tb_is_type feat; echo "rc=$?")
  STATUS=0
  expect_out "rc=2"

t "a CRLF taxonomy reads the same set"
  sed 's/$/\r/' "$ROOT_DIR/context/canonical-taxonomy.md" > "$TEST_TMP/crlf.md"
  OUTPUT=$(TB_TAXONOMY="$TEST_TMP/crlf.md"; . "$LIB"; tb_types | tr '\n' ' ')
  STATUS=0
  expect_out "feat fix refactor perf docs test build ci chore "

t "tb_find: a local branch, then one only on origin, then none"
  r=$(mk_repo tb)
  git -C "$r" branch fix/login
  tb tb_find "$r" login
  expect_exit 0
  expect_out "fix/login"
  git -C "$r" update-ref refs/remotes/origin/docs/notes fix/login
  tb tb_find "$r" notes
  expect_exit 0
  expect_out "origin/docs/notes"
  tb tb_find "$r" nothing
  expect_exit 1

t "tb_find: local and origin of one branch are one branch"
  git -C "$r" update-ref refs/remotes/origin/fix/login fix/login
  tb tb_find "$r" login
  expect_exit 0
  expect_out "fix/login"
  expect_no_out "origin"

t "tb_find: two types holding one slug is exit 2, naming both"
  git -C "$r" branch feat/login fix/login
  tb tb_find "$r" login
  expect_exit 2
  expect_out "task login is on more than one branch (feat/login fix/login)"

t "tb_find: feature/<slug> is not found"
  git -C "$r" branch feature/old fix/login
  tb tb_find "$r" old
  expect_exit 1

t "tb_containing: the slugs of the task branches that hold a commit, each once"
  r2=$(mk_repo tbc)
  git -C "$r2" checkout -qb fix/a
  commit_files "$r2" a.txt
  git -C "$r2" update-ref refs/remotes/origin/fix/a HEAD
  git -C "$r2" branch wip/a
  git -C "$r2" branch chore/sparkle-admin
  tb tb_containing "$r2" HEAD
  expect_exit 0
  [ "$OUTPUT" = "a" ]; STATUS=$?
  expect_exit 0
