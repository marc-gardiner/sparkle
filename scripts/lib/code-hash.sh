# shellcheck shell=bash
# Sourced, not run. The code hash: which code a test run ran on, and which code a commit holds,
# as one value that can be compared.
#
# hooks/test-run-record.sh writes the hash of the working tree beside every test run it records,
# and scripts/commit-guard.sh's tests-proven compares the last run's hash with the hash of the commit under
# check. Equal means the tests ran on exactly the code the commit holds.
#
# What is hashed: the commit's tree as `git ls-tree -r` lists it (mode, object id, path per
# file), with every path under the top-level `.sparkle/` left out. The task file, the Trust Ledger
# and the evidence lines change after the tests run (build's Sparkle-files update and phase commit), and they are not code.
# The working tree is hashed through the same tree: `git add -A` into a copy of the index, then
# `git write-tree`, so it is the tree a `git add -A && git commit` would make (untracked files
# included, ignored ones not; line endings as git stores them). The real index is never touched.
#
# code_tree_worktree <dir> -- the tree id of <dir>'s work tree as `git add -A` would stage it.
#   Writes the tree and its blobs into the object store (unreachable objects, which git's own
#   gc removes). Exit 1 when <dir> is not in a git work tree or git fails.
# code_hash_tree <dir> <tree-ish> -- the code hash of <tree-ish> (a commit or a tree id).
# code_hash_worktree <dir> -- the code hash of <dir>'s work tree.

_code_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1
  else shasum -a 256 | cut -d' ' -f1; fi
}

code_tree_worktree() {
  local top idx tmp tree
  top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 1
  idx=$(git -C "$top" rev-parse --git-path index 2>/dev/null) || return 1
  case "$idx" in /*|[A-Za-z]:*) ;; *) idx="$top/$idx" ;; esac
  tmp=$(mktemp "${TMPDIR:-/tmp}/code-hash-index.XXXXXX") || return 1
  # A copy of the real index keeps git's file-status cache, so unchanged files are not re-read.
  # With no index yet, git starts from an empty one, but only when the file does not exist: an
  # empty file is not a valid index.
  if [ -f "$idx" ]; then cp "$idx" "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  else rm -f "$tmp"; fi
  if GIT_INDEX_FILE="$tmp" git -C "$top" add -A >/dev/null 2>&1; then
    tree=$(GIT_INDEX_FILE="$tmp" git -C "$top" write-tree 2>/dev/null)
  fi
  rm -f "$tmp" "$tmp.lock"
  [ -n "$tree" ] || return 1
  printf '%s\n' "$tree"
}

code_hash_tree() {
  local list
  list=$(git -C "$1" -c core.quotepath=false ls-tree -r --full-tree "$2" 2>/dev/null) || return 1
  printf '%s\n' "$list" | awk -F'\t' '
    { split($1, m, " "); if ($2 ~ /^\.sparkle\//) next; print m[1] " " m[3] "\t" $2 }' | _code_sha256
}

code_hash_worktree() {
  local tree
  tree=$(code_tree_worktree "$1") || return 1
  code_hash_tree "$1" "$tree"
}
