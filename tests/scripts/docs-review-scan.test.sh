#!/usr/bin/env bash
# Tests for scripts/docs-review-scan.sh, the measuring half of /sparkle:docs-review: the doc list, the
# roles, the files loaded every session, the references (through doc-accuracy.sh --all), the
# doc-drift counts and the totals line. The findings (overlap, status, count, index, snapshot) are in
# docs-review-scan-findings.test.sh and --coverage in docs-review-scan-coverage.test.sh.
#
# Each case is a fresh repo D: files written with put, committed with base. A case that names a
# thing the script lists has a control beside it, a thing of the same kind it must leave out.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/docs-review-scan.sh"
DA="$REPO_ROOT/scripts/doc-accuracy.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }
mk_d() { D=$(mktemp -d "$TEST_TMP/d.XXXXXX"); git -C "$D" init -q; git -C "$D" config core.autocrlf false; }
put() { mkdir -p "$(dirname "$D/$1")"; printf '%s\n' "$2" > "$D/$1"; }
base() { gc "$D" add -A && gc "$D" commit -qm base; }
run_scan() { OUTPUT=$(cd "$D" && bash "$SCAN" "$@" 2>&1); STATUS=$?; }
# A fixture's line 1, as a variable: a literal path:N in a file reads as a line citation.
L1=1

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an unknown flag exits 2, with no scan line"
  mk_d; put README.md '# R'; base
  run_scan --force
  expect_exit 2
  expect_out "unknown argument '--force'"
  expect_no_out "scan: root"

t "usage: --role with a bad role exits 2"
  mk_d; put README.md '# R'; base
  run_scan --role other=README.md
  expect_exit 2
  expect_out "--role takes <forward|history|router>=<glob>"

t "usage: --role with no glob exits 2"
  mk_d; put README.md '# R'; base
  run_scan --role forward=
  expect_exit 2
  expect_out "--role takes"

t "usage: --scope with no value exits 2"
  mk_d; put README.md '# R'; base
  run_scan --scope
  expect_exit 2
  expect_out "--scope takes"

t "usage: a --drift file that is not there exits 2"
  mk_d; put README.md '# R'; base
  run_scan --drift "$D/no-such-drift.md"
  expect_exit 2
  expect_out "no such doc-drift file"

t "usage: a folder that is no git work tree exits 2"
  D=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  OUTPUT=$(bash "$SCAN" --root "$D" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "not a git work tree"

t "usage: --root names the repo, whatever the current directory is"
  mk_d; put README.md '# R'; base
  OUTPUT=$(cd "$TEST_TMP" && bash "$SCAN" --root "$D" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "doc: README.md 4 other name"

# ---------------------------------------------------------------------------
# The docs and their sizes
# ---------------------------------------------------------------------------

t "docs: Markdown, MDX and reST are read; other files and untracked docs are not"
  mk_d
  put README.md 'abc'
  put docs/guide.md '# G'
  put notes.mdx '# N'
  put doc.rst 'D'
  put plain.txt 'not a doc'
  base
  put untracked.md 'not tracked'
  run_scan
  expect_exit 0
  expect_out "doc: README.md 4 other name"
  expect_out "doc: docs/guide.md"
  expect_out "doc: notes.mdx"
  expect_out "doc: doc.rst"
  expect_out "docs: 4 doc(s), 14 byte(s)"
  expect_no_out "plain.txt"
  expect_no_out "untracked.md"

t "docs: a folder named for someone else's files or the project's own tooling is left out"
  mk_d
  put README.md '# R'
  for p in node_modules/x/README.md vendor/a.md third_party/a.md dist/a.md build/a.md target/a.md \
           test/fixtures/a.md testdata/a.md src/__snapshots__/a.md .sparkle/tasks/a.md; do
    put "$p" '# not a doc of the project'
  done
  base
  run_scan
  expect_exit 0
  expect_out "docs: 1 doc(s)"
  for p in node_modules/x/README.md vendor/a.md third_party/a.md dist/a.md build/a.md target/a.md \
           test/fixtures/a.md testdata/a.md src/__snapshots__/a.md .sparkle/tasks/a.md; do
    expect_no_out "doc: $p"
  done

t "docs: a folder whose name only contains one of those words is kept (control)"
  mk_d
  put README.md '# R'
  put rebuild/a.md '# a'
  put vendors/a.md '# a'
  put buildings/a.md '# a'
  base
  run_scan
  expect_exit 0
  expect_out "doc: rebuild/a.md"
  expect_out "doc: vendors/a.md"
  expect_out "doc: buildings/a.md"

t "docs: a tracked doc that was deleted from the working tree is not listed"
  mk_d; put README.md '# R'; put gone.md '# g'; base
  rm "$D/gone.md"
  run_scan
  expect_exit 0
  expect_out "docs: 1 doc(s)"
  expect_no_out "doc: gone.md"

t "docs: largest first, and a tie by path"
  mk_d
  put small.md 'a'
  put b.md '0123456789012345678901234567890'
  put c.md '0123456789012345678901234567890'
  put big.md '0123456789012345678901234567890123456789'
  base
  run_scan
  expect_exit 0
  expect_out "doc: big.md 41 other name
doc: b.md 32 other name
doc: c.md 32 other name
doc: small.md 2 other name"

t "docs: the byte count is bytes, not characters"
  mk_d; put README.md 'é'; base
  run_scan
  expect_out "doc: README.md 3 other name"

t "docs: a path with a space is read"
  mk_d; put "my docs/a b.md" 'abc'; base
  run_scan
  expect_exit 0
  expect_out "doc: my docs/a b.md 4 other name"

t "scan: the first line names the root and the scope"
  mk_d; put README.md '# R'; base
  run_scan
  expect_out "scan: root "
  expect_out " scope all"

# ---------------------------------------------------------------------------
# The scope
# ---------------------------------------------------------------------------

t "scope: a folder limits the docs to it"
  mk_d; put README.md '# R'; put docs/a.md '# a'; put docs/sub/b.md '# b'; put other/c.md '# c'; base
  run_scan --scope docs
  expect_exit 0
  expect_out " scope docs"
  expect_out "doc: docs/a.md"
  expect_out "doc: docs/sub/b.md"
  expect_out "docs: 2 doc(s)"
  expect_no_out "doc: README.md"
  expect_no_out "doc: other/c.md"

t "scope: a trailing slash and a leading ./ do not change the folder"
  mk_d; put README.md '# R'; put docs/a.md '# a'; base
  run_scan --scope ./docs/
  expect_exit 0
  expect_out "docs: 1 doc(s)"
  expect_out "doc: docs/a.md"

t "scope: a glob limits the docs"
  mk_d; put README.md '# R'; put docs/a.md '# a'; put docs/b.txt.md '# b'; put docs/sub/c.md '# c'; base
  run_scan --scope 'docs/*.md'
  expect_exit 0
  expect_out "doc: docs/a.md"
  expect_out "doc: docs/b.txt.md"
  expect_no_out "doc: README.md"

t "scope: one file"
  mk_d; put README.md '# R'; put docs/a.md '# a'; base
  run_scan --scope README.md
  expect_exit 0
  expect_out "docs: 1 doc(s)"
  expect_out "doc: README.md"
  expect_no_out "doc: docs/a.md"

t "scope: the files loaded every session are not limited by it"
  mk_d; put README.md '# R'; put docs/a.md '# a'; put CLAUDE.md 'rules'; base
  run_scan --scope docs
  expect_out "loaded: CLAUDE.md 6"

# ---------------------------------------------------------------------------
# Roles
# ---------------------------------------------------------------------------

t "roles: a role comes from the file name, in any folder and any case"
  mk_d
  put README.md '# R'
  put ROADMAP.md '# r'; put docs/todo.md '# t'; put PLAN-launch.md '# p'; put BACKLOG.md '# b'
  put CHANGELOG.md '# c'; put docs/History.md '# h'; put RELEASES.md '# r'; put NEWS.md '# n'
  put docs/INDEX.md '# i'; put SUMMARY.md '# s'; put MEMORY.md '# m'
  base
  run_scan
  expect_exit 0
  expect_out "doc: README.md 4 other name"
  expect_out "ROADMAP.md 4 forward name"
  expect_out "docs/todo.md 4 forward name"
  expect_out "PLAN-launch.md 4 forward name"
  expect_out "BACKLOG.md 4 forward name"
  expect_out "CHANGELOG.md 4 history name"
  expect_out "docs/History.md 4 history name"
  expect_out "RELEASES.md 4 history name"
  expect_out "NEWS.md 4 history name"
  expect_out "docs/INDEX.md 4 router name"
  expect_out "SUMMARY.md 4 router name"
  expect_out "MEMORY.md 4 router name"

t "roles: a --role flag wins over the name and says so"
  mk_d; put README.md '# R'; put ROADMAP.md '# r'; base
  run_scan --role router=ROADMAP.md --role forward=README.md
  expect_exit 0
  expect_out "doc: README.md 4 forward flag"
  expect_out "doc: ROADMAP.md 4 router flag"

t "roles: a --role glob matches a path or a file name"
  mk_d; put docs/a.md '# a'; put docs/b.md '# b'; put other/c.md '# c'; put x/d.md '# d'; base
  run_scan --role 'history=docs/*' --role 'router=d.md'
  expect_exit 0
  expect_out "doc: docs/a.md 4 history flag"
  expect_out "doc: docs/b.md 4 history flag"
  expect_out "doc: x/d.md 4 router flag"
  expect_out "doc: other/c.md 4 other name"

# ---------------------------------------------------------------------------
# Loaded every session
# ---------------------------------------------------------------------------

t "loaded: each file a session loads is listed with its bytes, in order, and totalled"
  mk_d
  put README.md '# R'
  put CLAUDE.md 'aaaa'
  put AGENTS.md 'bb'
  put .cursorrules 'c'
  put MEMORY.md 'dddddd'
  put .sparkle/profile.md 'eeeeeeee'
  put .sparkle/agent-rules-index.md 'f'
  base
  put CLAUDE.local.md 'untracked-and-still-loaded'
  run_scan
  expect_exit 0
  expect_out "loaded: CLAUDE.md 5
loaded: CLAUDE.local.md 27
loaded: AGENTS.md 3
loaded: .cursorrules 2
loaded: MEMORY.md 7
loaded: .sparkle/profile.md 9
loaded: .sparkle/agent-rules-index.md 2
loaded-total: 7 file(s), 55 byte(s)"

t "loaded: a file that is not there is not listed, and none is a total of nothing"
  mk_d; put README.md '# R'; base
  run_scan
  expect_exit 0
  expect_no_out "loaded: "
  expect_out "loaded-total: 0 file(s), 0 byte(s)"

t "loaded: only the root counts, not a nested CLAUDE.md"
  mk_d; put README.md '# R'; put sub/CLAUDE.md 'rules'; put sub/MEMORY.md 'memory'; base
  run_scan
  expect_exit 0
  expect_no_out "loaded: sub"
  expect_out "loaded-total: 0 file(s), 0 byte(s)"

# ---------------------------------------------------------------------------
# References: doc-accuracy.sh --all, and no second parser
# ---------------------------------------------------------------------------

t "refs: a broken reference in a doc nothing changed is named and counted"
  mk_d
  put README.md '[gone](gone.md) and [fine](docs/a.md)'
  put docs/a.md '# A'
  base
  run_scan
  expect_exit 0
  expect_out "unresolved: README.md:${L1}: link gone.md"
  expect_no_out "docs/a.md:${L1}"
  expect_out "refs: 1 unresolved reference(s) in 2 doc(s)"
  expect_out "refs-scope: 2 of 2 doc(s)"
  expect_out "refs 1)"

t "refs: no broken reference is a count of 0 and no unresolved line"
  mk_d; put README.md '[fine](docs/a.md)'; put docs/a.md '# A'; base
  run_scan
  expect_exit 0
  expect_no_out "unresolved:"
  expect_out "refs: 0 unresolved reference(s) in 2 doc(s)"

t "refs: a scope keeps the unresolved lines of other docs out"
  mk_d
  put README.md '[gone](gone.md)'
  put docs/a.md '[gone](gone2.md)'
  base
  run_scan --scope docs
  expect_exit 0
  expect_out "unresolved: docs/a.md:${L1}: link gone2.md"
  expect_no_out "unresolved: README.md"
  expect_out "refs: 1 unresolved reference(s) in 1 doc(s)"
  expect_out "refs-scope: 1 of 1 doc(s)"

t "refs: the docs it counts as read are the docs doc-accuracy.sh checks whole"
  mk_d
  put README.md '# R'; put CONTRIBUTING.md '# C'; put docs/a.md '# a'; put doc/b.md '# b'
  put docs/CHANGELOG.md '# c'; put ROADMAP.md '# r'; put pkg/README.md '# p'; put notes.md '# n'
  put docs/x.mdx '# x'; put docs/y.rst 'y'
  base
  DOCS_CHECKED=$(bash "$DA" --all "$D" | sed -n 's/^docs_checked: \([0-9]*\) .*/\1/p')
  run_scan
  expect_exit 0
  expect_out "refs-scope: $DOCS_CHECKED of 10 doc(s)"
  expect_out "refs-scope: 5 of 10 doc(s)"
  expect_out "refs: 0 unresolved reference(s) in 5 doc(s)"

t "refs: doc-accuracy.sh needing a newer bash is said on the refs line, and the scan still runs"
  mk_d; put README.md '[gone](gone.md)'; put ROADMAP.md 'Phase 1 DONE'; base
  FAKE="$TEST_TMP/fake-bash-4"; mkdir -p "$FAKE"
  printf '#!/bin/sh\necho "doc-accuracy: needs bash 4 or later (this is bash 3.2.57)" >&2\nexit 2\n' > "$FAKE/bash"
  chmod +x "$FAKE/bash"
  OUTPUT=$(cd "$D" && PATH="$FAKE:$PATH" "$BASH" "$SCAN" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "refs: not covered — doc-accuracy.sh needs bash 4 or later (this is bash 3.2.57)"
  expect_no_out "unresolved:"
  expect_out "refs-scope: 1 of 2 doc(s)"
  expect_out "status: ROADMAP.md:${L1} DONE"
  expect_out "status 1, count 0, index 0, snapshot 0, refs 0)"

t "refs: a reading doc-accuracy.sh could not make is passed on as not covered"
  mk_d; put README.md '# R'; base
  FAKE="$TEST_TMP/fake-bash-jq"; mkdir -p "$FAKE"
  printf '#!/bin/sh\necho "docs: not covered — jq not found, so package.json scripts could not be read"\nexit 2\n' > "$FAKE/bash"
  chmod +x "$FAKE/bash"
  OUTPUT=$(cd "$D" && PATH="$FAKE:$PATH" "$BASH" "$SCAN" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "refs: not covered — jq not found, so package.json scripts could not be read"

t "refs: no doc doc-accuracy.sh reads is 0 of the docs, not a failure"
  mk_d; put notes/a.md '[gone](gone.md)'; base
  run_scan
  expect_exit 0
  expect_out "refs: 0 unresolved reference(s) in 0 doc(s)"
  expect_out "refs-scope: 0 of 1 doc(s)"

t "refs: the scan has no reference parser of its own"
  if grep -n -E 'resolve_(link|path|file|script)|has_anchor|npm run' "$SCAN" | grep -v '^[0-9]*:#' >/dev/null; then
    _no "the scan carries reference-resolving code: it must call doc-accuracy.sh"
  else
    _ok
  fi
  if grep -q 'doc-accuracy.sh" --all' "$SCAN"; then _ok; else _no "the scan does not call doc-accuracy.sh --all"; fi

# ---------------------------------------------------------------------------
# The doc-drift file
# ---------------------------------------------------------------------------

DRIFT_BODY='---
version: next
status: proposed
priority: low
created: 2026-11-10
---

# Fix where the docs disagree with the code

## Why it matters
- `README.md` § A — says 3; the code shows 4
- `docs/a.md` § B — says x; the code shows y
  dismissed: fixed by /sparkle:docs-review 2026-11-17
- `docs/c.md` § C — says p; the code shows q
  dismissed: kept on purpose
- `docs/d.md` § D — says r; the code shows s
- `docs/e.md` § E — says t; the code shows u
dismissed: fixed by /sparkle:docs-review 2026-11-18
- `docs/f.md` § F — says v; the code shows w
  dismissed: fixed by hand

## Something else
- not a mismatch, and not counted'

t "drift: open, fixed and dismissed entries are counted, and a bullet outside the section is not"
  mk_d; put README.md '# R'; base
  printf '%s\n' "$DRIFT_BODY" > "$TEST_TMP/doc-drift.md"
  run_scan --drift "$TEST_TMP/doc-drift.md"
  expect_exit 0
  expect_out "drift: 2 open, 2 fixed, 2 dismissed"

t "drift: no --drift flag means no drift line"
  mk_d; put README.md '# R'; base
  run_scan
  expect_exit 0
  expect_no_out "drift:"

t "drift: a file with no entry is 0 open, 0 fixed, 0 dismissed, and its entries are not findings"
  mk_d; put README.md '# R'; base
  printf '# Fix\n\n## Why it matters\n' > "$TEST_TMP/empty-drift.md"
  run_scan --drift "$TEST_TMP/empty-drift.md"
  expect_exit 0
  expect_out "drift: 0 open, 0 fixed, 0 dismissed"
  printf '%s\n' "$DRIFT_BODY" > "$TEST_TMP/doc-drift.md"
  run_scan --drift "$TEST_TMP/doc-drift.md"
  expect_out "scan: 0 finding(s)"

# ---------------------------------------------------------------------------
# What it does to the repo
# ---------------------------------------------------------------------------

t "writes nothing: the repo is as it was and no temp file is left behind"
  mk_d
  put README.md '[gone](gone.md)'; put ROADMAP.md 'Phase 1 DONE'; put CLAUDE.md 'x'
  base
  TMP_SEEN="$TEST_TMP/scan-tmp"; mkdir -p "$TMP_SEEN"
  OUTPUT=$(cd "$D" && TMPDIR="$TMP_SEEN" bash "$SCAN" 2>&1); STATUS=$?
  expect_exit 0
  if [ -z "$(git -C "$D" status --porcelain)" ]; then _ok; else _no "the scan changed the repo" "$(git -C "$D" status --porcelain)"; fi
  if [ -z "$(ls -A "$TMP_SEEN")" ]; then _ok; else _no "the scan left temp files" "$(ls -A "$TMP_SEEN")"; fi

t "runs on a repo with no commit yet"
  mk_d; put README.md '[gone](gone.md)'; gc "$D" add -A
  run_scan
  expect_exit 0
  expect_out "doc: README.md"
  expect_out "unresolved: README.md:${L1}: link gone.md"

# ---------------------------------------------------------------------------
# Bash 3.2: the scan uses nothing newer
# ---------------------------------------------------------------------------

t "bash 3.2: no associative array, mapfile, case-changing expansion or other bash 4 feature"
  BAD=$(grep -n -E 'declare -A|typeset -A|local -A|mapfile|readarray|\$\{[A-Za-z_0-9]+(,,|\^\^)|&>>|\|&|coproc|;;&|;&|\$EPOCHSECONDS|\$\{!' "$SCAN" | grep -v '^[0-9]*:[[:space:]]*#' || true)
  if [ -z "$BAD" ]; then _ok; else _no "bash 4 features in the scan" "$BAD"; fi

t "exit codes: the scan has one exit 1, --coverage's FAIL, and no other"
  EXIT1=$(grep -c -E '^[[:space:]]*exit 1' "$SCAN")
  if [ "$EXIT1" = 1 ]; then _ok; else _no "expected one exit 1 in the scan, found $EXIT1"; fi
