#!/usr/bin/env bash
# Tests for the findings of scripts/docs-review-scan.sh: shared runs of words (overlap), status
# marks in a forward doc, stated counts that do not match their list (count), over-long router
# entries (index), self-disclaiming snapshots (snapshot), and the totals line. The doc list, roles,
# references and drift are in docs-review-scan.test.sh.
#
# Each finding has a control beside it: the same text where it must not be found (a short run, a
# doc of another role, a count that matches, a fenced block).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/docs-review-scan.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }
mk_d() { D=$(mktemp -d "$TEST_TMP/d.XXXXXX"); git -C "$D" init -q; git -C "$D" config core.autocrlf false; }
put() { mkdir -p "$(dirname "$D/$1")"; printf '%s\n' "$2" > "$D/$1"; }
base() { gc "$D" add -A && gc "$D" commit -qm base; }
run_scan() { OUTPUT=$(cd "$D" && bash "$SCAN" "$@" 2>&1); STATUS=$?; }
nlines() { printf '%s\n' "$OUTPUT" | grep -c "$1"; }
# Line numbers of the fixture, as variables: a literal path:N in a file reads as a line citation.
L2=2 L3=3 L4=4 L5=5 L6=6 L7=7 L8=8 L9=9 L11=11 L12=12

S20='the quick brown fox jumps over the lazy dog while seven bright owls sing quietly beside a frozen mountain lake'
S14='the quick brown fox jumps over the lazy dog while seven bright owls sing'
S13='the quick brown fox jumps over the lazy dog while seven bright owls'

# ---------------------------------------------------------------------------
# Overlap
# ---------------------------------------------------------------------------

t "overlap: a 20-word run two docs share is one line with both places and the word count"
  mk_d; put a.md "$(printf 'Intro one.\n\n%s' "$S20")"; put b.md "$(printf 'Other text here.\n\n%s' "$S20")"; base
  run_scan
  expect_exit 0
  expect_out "overlap: a.md:3 b.md:3 20 words"
  expect_out "overlap 1,"

t "overlap: 14 words is a run, 13 is not (control)"
  # Each doc ends with words of its own, so a run is never the last thing in a doc.
  mk_d; put a.md "$(printf 'Intro one.\n\n%s\n\nEnd of a.' "$S14")"; put b.md "$(printf 'Other text here.\n\n%s\n\nOther closing line.' "$S14")"; base
  run_scan
  expect_out "overlap: a.md:3 b.md:3 14 words"
  mk_d; put a.md "$(printf 'Intro one.\n\n%s\n\nEnd of a.' "$S13")"; put b.md "$(printf 'Other text here.\n\n%s\n\nOther closing line.' "$S13")"; base
  run_scan
  expect_no_out "overlap: "
  expect_out "overlap 0,"

t "overlap: case, punctuation and markup do not hide a shared run"
  mk_d
  put a.md "$(printf 'Intro one.\n\n%s' "$S14")"
  put b.md "$(printf 'Other text here.\n\n**The Quick** brown fox, jumps over `the` lazy dog; while seven bright owls sing.')"
  base
  run_scan
  expect_out "overlap: a.md:3 b.md:3 14 words"

t "overlap: a link target is not read, so the same sentence with a different link still shares its words"
  mk_d
  put a.md "$(printf 'Intro one.\n\nthe quick brown fox [jumps](docs/one.md) over the lazy dog while seven bright owls sing quietly beside a frozen mountain lake')"
  put b.md "$(printf 'Other text here.\n\nthe quick brown fox [jumps](docs/two.md) over the lazy dog while seven bright owls sing quietly beside a frozen mountain lake')"
  base
  run_scan
  expect_out "overlap: a.md:3 b.md:3 20 words"

t "overlap: the same run twice in one doc is not an overlap (control)"
  mk_d; put a.md "$(printf '%s\n\nMiddle text.\n\n%s' "$S20" "$S20")"; put b.md 'Nothing in common here.'; base
  run_scan
  expect_no_out "overlap: "

t "overlap: a run inside a fenced block is not read (control)"
  mk_d
  put a.md "$(printf 'Intro one.\n\n```\n%s\n```' "$S20")"
  put b.md "$(printf 'Other text here.\n\n```\n%s\n```' "$S20")"
  base
  run_scan
  expect_no_out "overlap: "

t "overlap: the first 50 runs are listed and the rest are counted"
  mk_d
  : > "$TEST_TMP/oa.md"; : > "$TEST_TMP/ob.md"
  i=1
  while [ "$i" -le 52 ]; do
    w=""
    for c in a b c d e f g h i j k l m n; do w="$w tok$i$c"; done
    printf '%s\n\n' "$w" >> "$TEST_TMP/oa.md"
    printf '%s\n\nzz%s\n\n' "$w" "$i" >> "$TEST_TMP/ob.md"
    i=$((i + 1))
  done
  cp "$TEST_TMP/oa.md" "$D/a.md"; cp "$TEST_TMP/ob.md" "$D/b.md"; base
  run_scan
  expect_exit 0
  N=$(nlines '^overlap: ')
  if [ "$N" = 51 ]; then _ok; else _no "expected 50 run lines and one more-line, got $N" "$OUTPUT"; fi
  expect_out "overlap: ... and 2 more"
  expect_out "(overlap 52,"

# ---------------------------------------------------------------------------
# Status marks in a forward doc
# ---------------------------------------------------------------------------

STATUS_BODY='# Roadmap
- [x] shipped thing
- [ ] open thing
Phase 4 DONE
Phase 5 MERGED in #12
Phase 6 built 2026-11-10
UNDONE is not a mark
Merged in lower case is not a mark
- [X] upper-case x counts
```
- [x] in a code block
DONE
```
The end'

t "status: [x], DONE, MERGED and built <date> in a forward doc, each with its line"
  mk_d; put ROADMAP.md "$STATUS_BODY"; base
  run_scan
  expect_exit 0
  expect_out "status: ROADMAP.md:${L2} [x]"
  expect_out "status: ROADMAP.md:${L4} DONE"
  expect_out "status: ROADMAP.md:${L5} MERGED"
  expect_out "status: ROADMAP.md:${L6} built 2026-11-10"
  expect_out "status: ROADMAP.md:${L9} [x]"
  expect_out "status 5,"

t "status: an open box, a word that only contains DONE, lower-case merged and a fenced line are not marks (control)"
  mk_d; put ROADMAP.md "$STATUS_BODY"; base
  run_scan
  expect_no_out "status: ROADMAP.md:${L3} "
  expect_no_out "status: ROADMAP.md:${L7} "
  expect_no_out "status: ROADMAP.md:${L8} "
  expect_no_out "status: ROADMAP.md:${L11} "
  expect_no_out "status: ROADMAP.md:${L12} "

t "status: the same marks in a doc that is not forward are not findings (control)"
  mk_d; put notes.md "$STATUS_BODY"; put CHANGELOG.md "$STATUS_BODY"; base
  run_scan
  expect_exit 0
  expect_no_out "status: "
  expect_out "status 0,"

t "status: --role makes any doc forward, so the project's own rule decides"
  mk_d; put notes.md "$STATUS_BODY"; base
  run_scan --role forward=notes.md
  expect_out "status: notes.md:2 [x]"

# ---------------------------------------------------------------------------
# Stated counts
# ---------------------------------------------------------------------------

t "count: a number that differs from the list after it is named"
  mk_d; put c1.md 'Sparkle has 3 agents:

- a
- b
- c
- d'; base
  run_scan
  expect_exit 0
  expect_out "count: c1.md:1 says 3 agents, found 4"
  expect_out "count 1,"

t "count: a number that matches is not named (control)"
  mk_d; put c1.md 'Sparkle has 3 agents:

- a
- b
- c'; base
  run_scan
  expect_no_out "count: "

t "count: a table is counted by its data rows"
  mk_d; put c1.md 'The 2 modes:
| mode | what |
|---|---|
| a | x |
| b | y |
| c | z |'; base
  run_scan
  expect_out "count: c1.md:1 says 2 modes, found 3"
  mk_d; put c1.md 'The 3 modes:
| mode | what |
|---|---|
| a | x |
| b | y |
| c | z |'; base
  run_scan
  expect_no_out "count: "

t "count: a number word and a numbered list"
  mk_d; put c1.md 'Five commands:
1. a
2. b'; base
  run_scan
  expect_out "count: c1.md:1 says 5 commands, found 2"

t "count: the line must end in a colon (control)"
  mk_d; put c1.md 'There are 3 agents
- a
- b'; put c2.md 'There are 3 agents here.

- a
- b'; base
  run_scan
  expect_no_out "count: "

t "count: a time or size is not a count of what follows (control)"
  mk_d; put c1.md 'It takes 30 seconds:
- a
- b'; base
  run_scan
  expect_no_out "count: "

t "count: only the first number in the line is a claim (control)"
  mk_d; put c1.md 'Three of the ten commands:
- a
- b
- c
- d'; base
  run_scan
  expect_no_out "count: "

t "count: a loose list and a list with nested items are counted by their top level (control)"
  mk_d
  put c1.md 'The 3 agents:

- a

- b

- c'
  put c2.md 'The 3 agents:
- a
  - sub one
  - sub two
- b
  - sub
- c'
  base
  run_scan
  expect_no_out "count: "

t "count: an intro inside a fenced block is not read (control)"
  mk_d; put c1.md '```
Sparkle has 3 agents:
- a
```'; base
  run_scan
  expect_no_out "count: "

# ---------------------------------------------------------------------------
# Router entries
# ---------------------------------------------------------------------------

X1198=$(printf '%*s' 1198 '' | tr ' ' x)
X1199=$(printf '%*s' 1199 '' | tr ' ' x)

t "index: a router entry over 1200 characters is named, one of exactly 1200 is not"
  mk_d
  put MEMORY.md "- [a](a.md) — short
- $X1198
- $X1199
- also short"
  base
  run_scan
  expect_exit 0
  expect_out "index: MEMORY.md:3 1201 chars"
  expect_no_out "index: MEMORY.md:1 "
  expect_no_out "index: MEMORY.md:2 "
  expect_no_out "index: MEMORY.md:4 "
  expect_out "index 1,"

t "index: an entry that runs over several lines is measured whole"
  mk_d
  put INDEX.md "- starts short
  $X1198
  and goes on"
  base
  run_scan
  expect_out "index: INDEX.md:1 "

t "index: a long paragraph and a long table row in a router doc are entries too"
  mk_d
  put INDEX.md "$X1199 and more

| a | $X1199 |"
  base
  run_scan
  expect_out "index: INDEX.md:1 "
  expect_out "index: INDEX.md:3 "

t "index: a long entry in a doc that is not a router is not named (control)"
  mk_d; put notes.md "- $X1199"; base
  run_scan
  expect_no_out "index: "

t "index: --role router makes any doc a router"
  mk_d; put notes.md "- $X1199"; base
  run_scan --role router=notes.md
  expect_out "index: notes.md:1 1201 chars"

# ---------------------------------------------------------------------------
# Snapshots
# ---------------------------------------------------------------------------

t "snapshot: a doc that says it is dated or stale is named, with the phrase and its line"
  mk_d
  put s.md 'This is a dated snapshot of the repo.
Figures are stale after the next release.
At the time of writing there were 12.
It may be out of date.'
  base
  run_scan
  expect_exit 0
  expect_out "snapshot: s.md:1 dated snapshot"
  expect_out "snapshot: s.md:2 figures are stale"
  expect_out "snapshot: s.md:3 at the time of writing"
  expect_out "snapshot: s.md:4 may be out of date"
  expect_out "snapshot 4,"

t "snapshot: a doc that says nothing of the kind, and a fenced mention, are not named (control)"
  mk_d
  put s.md 'Nothing here is dated.
```
This is a dated snapshot, in a block.
```'
  base
  run_scan
  expect_no_out "snapshot: "

# ---------------------------------------------------------------------------
# Totals
# ---------------------------------------------------------------------------

t "totals: the last line is the sum of every class, one finding of each here"
  mk_d
  put ROADMAP.md '- [x] done'
  put s.md 'A dated snapshot.'
  put README.md '[gone](gone.md)'
  put MEMORY.md "- $X1199"
  put c1.md 'Sparkle has 3 agents:
- a
- b'
  put o1.md "$(printf 'Intro one.\n\n%s' "$S20")"
  put o2.md "$(printf 'Other text here.\n\n%s' "$S20")"
  base
  run_scan
  expect_exit 0
  expect_out "scan: 6 finding(s) (overlap 1, status 1, count 1, index 1, snapshot 1, refs 1)"
  LAST=$(printf '%s\n' "$OUTPUT" | tail -n 1)
  case "$LAST" in "scan: 6 finding(s)"*) _ok ;; *) _no "the totals line is not the last line" "$LAST" ;; esac

t "totals: a repo with nothing to find says 0"
  mk_d; put README.md '# R'; base
  run_scan
  expect_out "scan: 0 finding(s) (overlap 0, status 0, count 0, index 0, snapshot 0, refs 0)"
