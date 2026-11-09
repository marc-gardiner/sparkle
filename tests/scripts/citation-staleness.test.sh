#!/usr/bin/env bash
# Tests for scripts/citation-staleness.sh and the citation grammar it reads
# (scripts/lib/citations.awk), ROADMAP.md Phase 82's part merged from Phase 39.
#
# Fixtures are throwaway git repos: src/a.py with ten numbered lines, and docs/guide.md citing
# two of them, committed after it. Each case changes one thing.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$REPO_ROOT/scripts/citation-staleness.sh"
run_check() { run_cmd bash "$CHECK" "$@"; }

ten_lines() { local i; for i in 1 2 3 4 5 6 7 8 9 10; do printf 'line %s\n' "$i"; done; }

# mk_cites [infix] -- src/a.py committed first, then docs/guide.md citing src/a.py:3 and
# src/a.py:5-6 in a later commit (so the citing lines are newer than the cited ones).
mk_cites() {
  local d
  d=$(mk_repo "${1:-cites}")
  mkdir -p "$d/src" "$d/docs"
  ten_lines > "$d/src/a.py"
  git -C "$d" add -A && git -C "$d" commit -qm "code"
  printf '# Guide\n\nThe loop starts at `src/a.py:3`.\nIt ends in src/a.py:5-6, which see.\n' > "$d/docs/guide.md"
  git -C "$d" add -A && git -C "$d" commit -qm "docs"
  printf '%s' "$d"
}

# commit_all <repo> <message> -- a later commit, one second on so committer times differ.
commit_all() {
  local when
  when=$(( $(git -C "$1" log -1 --format=%ct) + 1 ))
  git -C "$1" add -A
  GIT_COMMITTER_DATE="@$when +0000" GIT_AUTHOR_DATE="@$when +0000" git -C "$1" commit -qm "$2"
}

# --- the grammar ------------------------------------------------------------------------------

t "grammar: both citations are read and a fresh repo flags nothing"
  T=$(mk_cites)
  run_check --repo "$T"
  expect_exit 0
  expect_out "citation-staleness: 2 citations, sweep"
  expect_out "VERDICT: no citation flagged"

t "grammar: colon-number text that is not a repo path is not a citation"
  T=$(mk_cites)
  printf '%s\n' 'localhost:8080 node:18 at 10:30' 'https://example.com/src/a.py:3' \
    'src/a.py:0 and src/a.py:5-3' '/src/a.py:3 ../src/a.py:3 xsrc/a.py:3' 'src/a.py:3x src/a.py:3_' \
    'src/../src/a.py:3 src//a.py:3 src/:3' \
    > "$T/docs/noise.md"
  commit_all "$T" "noise"
  run_check --repo "$T"
  expect_exit 0
  expect_out "2 citations, sweep"

t "grammar: ./path, a backticked path, path:N:col and a sentence-end full stop are read"
  T=$(mk_cites)
  printf '%s\n' 'See ./src/a.py:1, `src/a.py:2` and src/a.py:4:7.' 'Last: src/a.py:8.' > "$T/docs/more.md"
  commit_all "$T" "more"
  run_check --repo "$T"
  expect_exit 0
  expect_out "6 citations, sweep"

t "grammar: CRLF lines read the same as LF ones"
  T=$(mk_cites)
  sed -i 's/$/\r/' "$T/docs/guide.md"
  commit_all "$T" "crlf"
  run_check --repo "$T"
  expect_exit 0
  expect_out "2 citations, sweep"

t "scope: CHANGELOG.md, .sparkle/completed and .sparkle/tasks are records, not read"
  T=$(mk_cites)
  mkdir -p "$T/.sparkle/completed" "$T/.sparkle/tasks"
  printf 'src/a.py:99\n' > "$T/CHANGELOG.md"
  printf 'src/a.py:99\n' > "$T/.sparkle/completed/x-closeout.md"
  printf 'src/a.py:99\n' > "$T/.sparkle/tasks/x.md"
  commit_all "$T" "history"
  run_check --repo "$T"
  expect_exit 0
  expect_out "2 citations, sweep"

t "scope: a pathspec narrows the citing files"
  T=$(mk_cites)
  printf 'src/a.py:99\n' > "$T/notes.md"
  commit_all "$T" "notes"
  run_check --repo "$T" -- docs
  expect_exit 0
  expect_out "2 citations, sweep"

# --- sweep: blame ---------------------------------------------------------------------------

t "sweep: a cited line changed in a later commit than the citing line is possibly stale"
  T=$(mk_cites)
  sed -i 's/^line 3$/line three/' "$T/src/a.py"
  commit_all "$T" "edit line 3"
  run_check --repo "$T"
  expect_exit 1
  expect_out "STALE    docs/guide.md:3 cites src/a.py:3 -- possibly stale"
  expect_no_out "src/a.py:5-6 --"
  expect_out "VERDICT: 1 citation(s) flagged"

t "sweep: one changed line inside a cited range flags the range"
  T=$(mk_cites)
  sed -i 's/^line 6$/line six/' "$T/src/a.py"
  commit_all "$T" "edit line 6"
  run_check --repo "$T"
  expect_exit 1
  expect_out "STALE    docs/guide.md:4 cites src/a.py:5-6"

t "sweep: a citing line re-committed after the code is not flagged"
  T=$(mk_cites)
  sed -i 's/^line 3$/line three/' "$T/src/a.py"
  commit_all "$T" "edit line 3"
  sed -i 's/starts at/begins at/' "$T/docs/guide.md"
  commit_all "$T" "recheck the claim"
  run_check --repo "$T"
  expect_exit 0

t "sweep: an uncommitted edit to a cited line is the newest of all"
  T=$(mk_cites)
  sed -i 's/^line 3$/line three/' "$T/src/a.py"
  run_check --repo "$T"
  expect_exit 1
  expect_out "changed in uncommitted"

t "sweep: an uncommitted cited line and an uncommitted citing line tie"
  T=$(mk_cites)
  sed -i 's/^line 3$/line three/' "$T/src/a.py"
  sed -i 's/starts at/begins at/' "$T/docs/guide.md"
  run_check --repo "$T"
  expect_exit 0

t "sweep: a cited file that is gone, or shorter than the cited line, is MISSING"
  T=$(mk_cites)
  printf '%s\n' 'Gone: src/gone.py:2. Short: src/a.py:11-12.' > "$T/docs/more.md"
  commit_all "$T" "more"
  run_check --repo "$T"
  expect_exit 1
  expect_out "MISSING  docs/more.md:1 cites src/gone.py:2 -- no such file"
  expect_out "MISSING  docs/more.md:1 cites src/a.py:11-12 -- src/a.py has 10 lines"

t "sweep: a cited file git does not track has no history, so it reads as uncommitted"
  T=$(mk_cites)
  ten_lines > "$T/src/new.py"
  printf 'See src/new.py:2.\n' > "$T/docs/new.md"
  git -C "$T" add docs/new.md && git -C "$T" commit -qm "cite an untracked file"
  run_check --repo "$T"
  expect_exit 1
  expect_out "STALE    docs/new.md:1 cites src/new.py:2 -- possibly stale: the cited lines changed in uncommitted"

t "sweep: a repo path with a space in it works"
  T=$(mk_cites "with space")
  sed -i 's/^line 3$/line three/' "$T/src/a.py"
  commit_all "$T" "edit line 3"
  run_check --repo "$T"
  expect_exit 1
  expect_out "cites src/a.py:3 -- possibly stale"

# --- --base: carried through the diff -------------------------------------------------------

t "base: lines added above the cited lines MOVE them, and the new numbers are printed"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  { printf 'new 1\nnew 2\n'; ten_lines; } > "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "2 of 2 citations point into files changed since"
  expect_out "MOVED    docs/guide.md:3 cites src/a.py:3 -- those lines are now src/a.py:5"
  expect_out "MOVED    docs/guide.md:4 cites src/a.py:5-6 -- those lines are now src/a.py:7-8"

t "base: lines removed above the cited lines MOVE them up"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  sed -i '/^line 1$/d' "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "cites src/a.py:3 -- those lines are now src/a.py:2"

t "base: an edited cited line is STALE; an untouched citation below no edit is not"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  sed -i 's/^line 5$/line five/' "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "STALE    docs/guide.md:4 cites src/a.py:5-6 -- this change edited or deleted a cited line"
  expect_no_out "cites src/a.py:3 --"

t "base: a line added inside a cited range is STALE"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  sed -i 's/^line 5$/line 5\ninserted/' "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "STALE    docs/guide.md:4 cites src/a.py:5-6"

t "base: lines added just below a cited range change nothing"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  sed -i 's/^line 6$/line 6\ninserted/' "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 0

t "base: a change committed since the base reads the same as an uncommitted one"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  sed -i 's/^line 5$/line five/' "$T/src/a.py"
  commit_all "$T" "edit"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "cites src/a.py:5-6 -- this change edited"

t "base: a citation whose own line the change rewrote is taken as written against the new file"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  { printf 'new 1\n'; ten_lines; } > "$T/src/a.py"
  sed -i 's/src\/a.py:3/src\/a.py:4/' "$T/docs/guide.md"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_no_out "docs/guide.md:3 cites"
  expect_out "docs/guide.md:4 cites src/a.py:5-6 -- those lines are now src/a.py:6-7"

t "base: a cited file the change deleted is MISSING"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  git -C "$T" rm -q src/a.py
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "MISSING  docs/guide.md:3 cites src/a.py:3 -- this change deleted src/a.py"

t "base: a citation already past the end at the base is not this change's doing"
  T=$(mk_cites)
  printf 'Old: src/a.py:40\n' > "$T/docs/old.md"
  commit_all "$T" "old"
  B=$(git -C "$T" rev-parse HEAD)
  { printf 'new 1\n'; ten_lines; } > "$T/src/a.py"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_no_out "src/a.py:40"

t "base: citations into files the change left alone are out of scope"
  T=$(mk_cites)
  B=$(git -C "$T" rev-parse HEAD)
  printf 'other\n' > "$T/src/b.py"
  git -C "$T" add src/b.py
  run_check --repo "$T" --base "$B"
  expect_exit 0
  expect_out "0 of 2 citations point into files changed since"

t "base: a removed '-- ' line and an added '++ ' line are content, not file headers"
  T=$(mk_cites)
  printf '%s\n' a '-- old' b c d e f g > "$T/src/q.sql"
  printf 'See src/q.sql:7.\n' > "$T/docs/sql.md"
  commit_all "$T" "sql"
  B=$(git -C "$T" rev-parse HEAD)
  printf '%s\n' a '++ new' b c d added1 added2 e f g > "$T/src/q.sql"
  run_check --repo "$T" --base "$B"
  expect_exit 1
  expect_out "cites src/q.sql:7 -- those lines are now src/q.sql:9"

t "base: an added '++ ' line does not hide which later lines of its file the change added"
  T=$(mk_cites)
  printf '%s\n' a '-- old' b > "$T/src/q.sql"
  printf '%s\n' x y > "$T/docs/sql.md"
  commit_all "$T" "sql"
  B=$(git -C "$T" rev-parse HEAD)
  printf '%s\n' a '-- new' b > "$T/src/q.sql"
  printf '%s\n' '++ added' x y 'See src/q.sql:2.' > "$T/docs/sql.md"
  run_check --repo "$T" --base "$B"
  expect_exit 0
  expect_no_out "docs/sql.md:4"

# --- usage ----------------------------------------------------------------------------------

t "usage: an unknown flag exits 2 (advisory, no override flag)"
  T=$(mk_cites)
  run_check --repo "$T" --force
  expect_exit 2
  expect_out "no override flag"

t "usage: a --base that is not a commit exits 2"
  T=$(mk_cites)
  run_check --repo "$T" --base no-such-rev
  expect_exit 2
  expect_out "is not a commit"

t "usage: a directory that is not a git repo exits 2"
  T=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  GIT_CEILING_DIRECTORIES="$TEST_TMP" run_check --repo "$T"
  expect_exit 2
  expect_out "not a git repository"

t "usage: a stray argument exits 2"
  T=$(mk_cites)
  run_check --repo "$T" docs
  expect_exit 2
  expect_out "usage:"
