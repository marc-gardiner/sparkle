#!/usr/bin/env bash
# Scout's script half (ROADMAP.md Phase 89): measure the files one task touches.
#
# Scout's model half traces a request to the files it will change. This script
# turns that file list into numbers, so a task's size comes from a measurement
# and not from the model's estimate of its own work.
#
# Usage:
#   scout-measure.sh [--root <dir>] <file>...
#     --root <dir>  the repository to measure in (default: the git top level of
#                   the current directory)
#     <file>        a path relative to the root. A file that does not exist yet
#                   (the task will create it) measures 0 tokens and state "new".
#                   An existing directory is refused (exit 2): list its files.
#
# Output, tab-separated, one line per file then one total line:
#   file   tokens   dependents   tests   state
#   total  <sum>    <distinct>   <distinct>   -
# and, after the total, one more line when the task lists two or more files and one of them
# is more than half the total tokens:
#   large  <file>   <tokens>     <percent>%   -
# Scout marks that task in its approval table (context/scout.md § Approval): its size, and so its
# model, may come from one big file the task only edits a little, and the human can lower
# the model there. A flag, not a cap: nothing yet says what a cap should be. A one-file task
# gets no line, because its measured_tokens already is that file's size.
#
# How each number is counted, and how it is wrong:
#
#   tokens      ceil(bytes * 2 / 5). Anthropic's models overview says 1M tokens is
#               "roughly ... 2.5M Unicode characters on the current tokenizer"
#               (https://platform.claude.com/docs/en/about-claude/models/overview,
#               § Compare models, Context window note). Bytes stand in for
#               characters, which over-counts non-ASCII text; for a budget,
#               over-counting is the safe direction. There is no tokenizer in bash.
#               scripts/scout-misses.sh reports it beside real context use.
#
#   dependents  tracked files, other than the file itself, other than test
#               files and other than markdown files (.md, .mdx, .markdown: docs
#               name a file without depending on it), that contain the file's name stem as a whole word. The stem
#               is the basename without its last extension; a generic stem
#               (index, main, mod, __init__, init) is replaced by its directory's
#               name. This is a name match, not a parse: it over-counts a common
#               name and misses a dynamic import. One rule for every language,
#               on purpose — a per-language parser in bash would be a third copy
#               of logic that already drifts.
#
#   tests       tracked test files that contain the same stem as a whole word. A
#               test file is one under a test/, tests/, spec/ or __tests__/
#               directory, or named test_*, *_test.*, *.test.*, *.spec.*, *Test.*
#               or *Tests.*. A test file also counts when it contains the file's
#               own folder path (src/auth for src/auth/login.ts) as a whole
#               word: a golden, snapshot or approval test names a folder and
#               checks every file in it, so a new file in that folder is covered
#               without its stem appearing anywhere. A folder with no slash in
#               its path (a top-level folder, or the root) is not used: its name
#               is too common a word to mean "tests this file".
#
# The total's dependents and tests are distinct files across the whole list, so
# a file two inputs share is counted once.
#
# No model, no judgment. Exit 0 = measured, 2 = usage/error.

set -uo pipefail

die() { printf 'scout-measure: %s\n' "$1" >&2; exit 2; }

ROOT=""
FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --root)
      [ $# -ge 2 ] || die "--root requires a directory"
      ROOT="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the only flag is --root" ;;
    *) FILES+=("$1"); shift ;;
  esac
done

[ "${#FILES[@]}" -gt 0 ] || die "usage: scout-measure.sh [--root <dir>] <file>..."

if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
[ -d "$ROOT" ] || die "--root is not a directory: $ROOT"
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: $ROOT"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/scout-measure.XXXXXX") || die "cannot create a temp directory"
trap 'rm -rf "$WORK"' EXIT

# is_test_path, stem_of and stem_hits: the name-stem rule described in the header, shared with
# scripts/testability-scan.sh so the two agree on what "has a test" means.
# shellcheck source=lib/stem-match.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/stem-match.sh"

: > "$WORK/all-deps"
: > "$WORK/all-tests"
total_tokens=0
big_tokens=0
big_file=""

printf 'file\ttokens\tdependents\ttests\tstate\n'

for f in "${FILES[@]}"; do
  while [[ "$f" == ./* ]]; do f="${f#./}"; done
  # A glob or an absolute path names real files, but `[ -f ]` below would call it "new" and 0
  # tokens, and the gate would copy that 0 (BUG-442). Refuse it: one relative path per file.
  case "$f" in
    /* | [A-Za-z]:[/\\]* | *[\*\?\[]*) die "$f is not a plain path — list each file as a path relative to the repo root" ;;
  esac
  # An existing directory is not a file the task creates: `[ -f ]` alone called it
  # "new" and 0 tokens, and the gate copied that 0 (bug hunt 2026-11-06, BUG-200).
  [ -d "$ROOT/$f" ] && die "$f is a directory — list the files the task touches"
  if [ -f "$ROOT/$f" ]; then
    state="exists"
    bytes=$(wc -c < "$ROOT/$f" | tr -d '[:space:]')
  else
    state="new"
    bytes=0
  fi
  tokens=$(( (bytes * 2 + 4) / 5 ))
  total_tokens=$((total_tokens + tokens))
  if [ "$tokens" -gt "$big_tokens" ]; then big_tokens=$tokens; big_file=$f; fi

  stem=$(stem_of "$f")
  : > "$WORK/deps"
  : > "$WORK/tests"
  # -z keeps a path with spaces or newlines as one record. git grep exits 1 when
  # nothing matches, which is a count of zero here, not an error.
  while IFS= read -r -d '' hit; do
    [ "$hit" = "$f" ] && continue
    if is_test_path "$hit"; then
      printf '%s\n' "$hit" >> "$WORK/tests"
    else
      case "$hit" in
        *.md|*.mdx|*.markdown) ;;
        *) printf '%s\n' "$hit" >> "$WORK/deps" ;;
      esac
    fi
  done < <(stem_hits "$ROOT" "$stem")

  # Tests that name the file's own folder path (golden, snapshot and approval tests).
  dir="${f%/*}"
  if [ "$dir" != "$f" ] && [[ "$dir" == */* ]]; then
    while IFS= read -r -d '' hit; do
      [ "$hit" = "$f" ] && continue
      is_test_path "$hit" && printf '%s\n' "$hit" >> "$WORK/tests"
    done < <(git -C "$ROOT" grep -z -l -w -F -I -e "$dir" -- . 2>/dev/null || true)
  fi

  deps=$(sort -u "$WORK/deps" | grep -c . || true)
  tests=$(sort -u "$WORK/tests" | grep -c . || true)
  cat "$WORK/deps" >> "$WORK/all-deps"
  cat "$WORK/tests" >> "$WORK/all-tests"

  printf '%s\t%s\t%s\t%s\t%s\n' "$f" "$tokens" "$deps" "$tests" "$state"
done

total_deps=$(sort -u "$WORK/all-deps" | grep -c . || true)
total_tests=$(sort -u "$WORK/all-tests" | grep -c . || true)
printf 'total\t%s\t%s\t%s\t-\n' "$total_tokens" "$total_deps" "$total_tests"
if [ "${#FILES[@]}" -ge 2 ] && [ $((big_tokens * 2)) -gt "$total_tokens" ]; then
  printf 'large\t%s\t%s\t%s%%\t-\n' "$big_file" "$big_tokens" "$((big_tokens * 100 / total_tokens))"
fi
exit 0
