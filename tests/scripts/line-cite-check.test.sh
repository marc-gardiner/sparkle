#!/usr/bin/env bash
# Tests for scripts/line-cite-check.sh and the citation grammar it reads (scripts/lib/citations.awk),
# ROADMAP.md Phase 82: lasting docs name a file plus a function, heading or section, never a line.
#
# Fixtures are throwaway git repos: src/a.py, and lasting docs that each cite one of its lines.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$REPO_ROOT/scripts/line-cite-check.sh"
run_check() { run_cmd bash "$CHECK" "$@"; }

# mk_docs -- src/a.py, plus a README, docs/guide.md, .sparkle/architecture.md and
# .sparkle/roadmap/f.md, each citing one line of it. All committed.
mk_docs() {
  local d
  d=$(mk_repo "${1:-docs}")
  mkdir -p "$d/src" "$d/docs" "$d/.sparkle/roadmap"
  printf 'def a():\n    pass\n' > "$d/src/a.py"
  printf '# App\n\nStart at `src/a.py:1`.\n' > "$d/README.md"
  printf '# Guide\n\nIt ends in src/a.py:1-2, which see.\n' > "$d/docs/guide.md"
  printf '# Architecture\n\nsrc/a.py:2 holds the loop.\n' > "$d/.sparkle/architecture.md"
  printf 'See src/a.py:1.\n' > "$d/.sparkle/roadmap/f.md"
  git -C "$d" add -A && git -C "$d" commit -qm "docs"
  printf '%s' "$d"
}

# mk_clean -- the same docs naming the function instead: no line citation anywhere.
mk_clean() {
  local d
  d=$(mk_repo clean)
  mkdir -p "$d/src" "$d/docs"
  printf 'def a():\n    pass\n' > "$d/src/a.py"
  printf '# App\n\nStart at `a()` in `src/a.py`.\n' > "$d/README.md"
  printf '# Guide\n\nSee src/a.py, function a, and docs/guide.md § Guide.\n' > "$d/docs/guide.md"
  git -C "$d" add -A && git -C "$d" commit -qm "docs"
  printf '%s' "$d"
}

# --- found / none ---------------------------------------------------------------------------

t "found: every line citation in a lasting doc is listed, where it was written"
  T=$(mk_docs)
  run_check --repo "$T"
  expect_exit 1
  expect_out "line-cite-check: 4 line citation(s) in lasting docs"
  expect_out "  README.md:3  cites src/a.py:1 -- name the function, heading or section instead"
  expect_out "  docs/guide.md:3  cites src/a.py:1-2 --"
  expect_out "  .sparkle/architecture.md:3  cites src/a.py:2 --"
  expect_out "  .sparkle/roadmap/f.md:1  cites src/a.py:1 --"
  expect_out "VERDICT: 4 line citation(s) to replace"

t "none: docs that name the function and the section pass"
  T=$(mk_clean)
  run_check --repo "$T"
  expect_exit 0
  expect_out "line-cite-check: 0 line citation(s)"
  expect_out "VERDICT: no line citation"

t "found: a README in a sub-folder, and a doc not committed yet, are read"
  T=$(mk_clean)
  mkdir -p "$T/pkg"
  printf 'See src/a.py:2.\n' > "$T/pkg/README.md"
  printf 'See src/a.py:1.\n' > "$T/docs/new.md"
  run_check --repo "$T"
  expect_exit 1
  expect_out "pkg/README.md:1  cites src/a.py:2"
  expect_out "docs/new.md:1  cites src/a.py:1"

# --- scope ----------------------------------------------------------------------------------

t "excluded: CHANGELOGs, Sparkle's records, node_modules and vendor are never read"
  T=$(mk_clean)
  mkdir -p "$T/.sparkle/completed" "$T/.sparkle/reflection" "$T/.sparkle/tasks" \
    "$T/.sparkle/research" "$T/docs/node_modules/x" "$T/docs/vendor"
  for f in CHANGELOG.md docs/CHANGELOG.md .sparkle/completed/x-closeout.md \
    .sparkle/reflection/x-capture.md .sparkle/tasks/x.md .sparkle/research/x-options.md \
    docs/node_modules/x/README.md docs/vendor/README.md; do
    printf 'See src/a.py:1.\n' > "$T/$f"
  done
  git -C "$T" add -A && git -C "$T" commit -qm "records"
  run_check --repo "$T"
  expect_exit 0
  run_check --repo "$T" .sparkle docs CHANGELOG.md
  expect_exit 0

t "scope: files that are not lasting docs are not read by default"
  T=$(mk_clean)
  printf 'See src/a.py:1.\n' > "$T/ROADMAP.md"
  printf '# src/a.py:1\n' > "$T/src/notes.py"
  mkdir -p "$T/.sparkle"
  printf 'See src/a.py:1.\n' > "$T/.sparkle/sparkle-config.md"
  run_check --repo "$T"
  expect_exit 0

t "explicit paths: only the files and folders named are read"
  T=$(mk_docs)
  printf 'Plan: src/a.py:2.\n' > "$T/ROADMAP.md"
  run_check --repo "$T" ROADMAP.md docs
  expect_exit 1
  expect_out "2 line citation(s)"
  expect_out "ROADMAP.md:1  cites src/a.py:2"
  expect_out "docs/guide.md:3"
  expect_no_out "README.md:3"

# --- the grammar ----------------------------------------------------------------------------

t "URL: a link, host:port, a commit-pinned GitHub link and a scheme:path are not citations"
  T=$(mk_clean)
  printf '%s\n' 'https://example.com/src/a.py:3' '[a](https://example.com:8080/src/a.py)' \
    'https://github.com/o/r/blob/0123abc/src/a.py#L12' 'http://localhost:8080/docs' \
    'mailto:src/a.py:1 and HEAD:src/a.py:2' > "$T/docs/links.md"
  run_check --repo "$T"
  expect_exit 0

t "grammar: colon-number text that is not a repo path is not a citation"
  T=$(mk_clean)
  printf '%s\n' 'localhost:8080 node:18 at 10:30' 'src/a.py:0 and src/a.py:5-3' \
    '/src/a.py:3 ../src/a.py:3 xsrc/a.py:3' 'src/a.py:3x src/a.py:3_' \
    'src/../src/a.py:3 src//a.py:3 src/:3' > "$T/docs/noise.md"
  run_check --repo "$T"
  expect_exit 0

t "grammar: ./path, a backticked path, path:N:col and a sentence-end full stop are read"
  T=$(mk_clean)
  printf '%s\n' 'See ./src/a.py:1, `src/a.py:2` and src/a.py:1:7.' 'Last: src/a.py:2.' > "$T/docs/more.md"
  run_check --repo "$T"
  expect_exit 1
  expect_out "4 line citation(s)"

t "grammar: CRLF lines read the same as LF ones"
  T=$(mk_docs)
  sed -i 's/$/\r/' "$T/docs/guide.md"
  run_check --repo "$T"
  expect_exit 1
  expect_out "docs/guide.md:3  cites src/a.py:1-2 --"

t "a repo path with a space in it works"
  T=$(mk_docs "with space")
  run_check --repo "$T"
  expect_exit 1
  expect_out "4 line citation(s)"

# --- usage (exit 2) -------------------------------------------------------------------------

t "usage: an unknown flag exits 2 (advisory, no override flag)"
  T=$(mk_docs)
  run_check --repo "$T" --force
  expect_exit 2
  expect_out "no override flag"

t "usage: a named path that is not in the repo exits 2, not a pass"
  T=$(mk_docs)
  run_check --repo "$T" no-such-doc.md
  expect_exit 2
  expect_out "no such file or folder in the repo: no-such-doc.md"

t "usage: a directory that is not a git repo exits 2"
  T=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  GIT_CEILING_DIRECTORIES="$TEST_TMP" run_check --repo "$T"
  expect_exit 2
  expect_out "not a git repository"
