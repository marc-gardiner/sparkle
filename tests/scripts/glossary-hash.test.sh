#!/usr/bin/env bash
# Tests for scripts/glossary-hash.sh (ROADMAP.md Phase 16 item 4) — the
# canonical terms_input_hash computation both the c4-glossary-aggregator
# agent (when it writes the hash) and /sparkle:doctor's C14 (when it checks
# staleness) must share, so they cannot silently drift into two different
# algorithms.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

# mk_c4_repo — a throwaway git repo with a .sparkle/c4/{code,components}/
# tree, tracked and committed (the script reads via `git ls-files`, so an
# untracked file must NOT affect the hash).
mk_c4_repo() {
  local repo; repo=$(mk_repo)
  mkdir -p "$repo/.sparkle/c4/code" "$repo/.sparkle/c4/components"
  printf '%s' "$repo"
}

write_code_doc() {  # write_code_doc <repo> <name> <terms-body>
  local repo="$1" name="$2" body="$3"
  cat > "$repo/.sparkle/c4/code/$name" <<EOF
## Overview
irrelevant

## Terms
$body

## Source Files
irrelevant
EOF
}

write_component_doc() {  # write_component_doc <repo> <name> <glossary-body>
  local repo="$1" name="$2" body="$3"
  cat > "$repo/.sparkle/c4/components/$name" <<EOF
## Overview
irrelevant

## Glossary (Bounded Context)
$body

## Component Diagram
irrelevant
EOF
}

git_commit_all() {
  git -C "$1" add -A
  git -C "$1" commit -qm "c4 update"
}

run_hash() {
  OUTPUT=$(bash "$GLOSSARY_HASH" "$@" 2>&1)
  STATUS=$?
}

t "usage error with no repo root"
  run_hash
  expect_exit 2

t "usage error for a non-directory root"
  run_hash "$TEST_TMP/does-not-exist-at-all"
  expect_exit 2

t "no c4-code docs tracked at all: prints the empty-input hash, exits 0"
  repo=$(mk_c4_repo)
  run_hash "$repo"
  expect_exit 0
  expect_out "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"

t "one code doc, tracked: hash is deterministic across repeated runs"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; first="$OUTPUT"
  run_hash "$repo"; second="$OUTPUT"
  [ -n "$first" ] && [ "$first" = "$second" ] && _ok || _no "expected a stable, non-empty hash across runs (got '$first' vs '$second')"

t "an untracked (uncommitted) code doc does not change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-scratch.md" '| `Whatever` | entity | 1 |'
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" = "$after" ] && _ok || _no "untracked file changed the hash: '$before' vs '$after'"

t "committing that same doc DOES change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-scratch.md" '| `Whatever` | entity | 1 |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "expected a committed new Terms section to change the hash"

t "editing content OUTSIDE the ## Terms section does not change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  sed -i 's/irrelevant/CHANGED THE OVERVIEW/' "$repo/.sparkle/c4/code/c4-code-billing.md"
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" = "$after" ] && _ok || _no "a change outside ## Terms should not move the hash: '$before' vs '$after'"

t "editing content INSIDE the ## Terms section changes the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 4 |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "a change inside ## Terms should move the hash"

t "component docs' ## Glossary (Bounded Context) section is included too"
  repo=$(mk_c4_repo)
  run_hash "$repo"; before="$OUTPUT"
  write_component_doc "$repo" "c4-component-billing.md" '| `Order` | fulfillment | Shipping order |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "expected a committed component Glossary section to change the hash"
