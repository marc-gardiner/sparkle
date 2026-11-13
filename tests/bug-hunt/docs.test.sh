#!/usr/bin/env bash
# Repro cases for scripts/doc-accuracy.sh and scripts/readings-record.sh, found by the 2026-11-13
# bug hunt; not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/docs

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
DA="$ROOT/scripts/doc-accuracy.sh"
REC="$ROOT/scripts/readings-record.sh"
TAB=$'\t'

mk_d() { D=$(mktemp -d "$TEST_TMP/d.XXXXXX"); git -C "$D" init -q; git -C "$D" config core.autocrlf false; }
put() { mkdir -p "$(dirname "$D/$1")"; printf '%s\n' "$2" > "$D/$1"; }
# base -- commit a stub README as the base; the case then writes its README over it, so the doc is a changed one.
base() { put README.md '# stub'; git -C "$D" add -A && git -C "$D" -c user.name=t -c user.email=t@example.com commit -qm base; }
run_da() { OUTPUT=$(bash "$DA" "$D" 2>&1); STATUS=$?; }

# ---------------------------------------------------------------------------------------------
# Control (runs always): a link to a heading that exists resolves, and one to a missing file is
# counted.
# ---------------------------------------------------------------------------------------------
t "control: a link to a real heading resolves; a link to a missing file is counted"
  mk_d
  base
  put README.md $'# Title\n\n## Real Heading\n\n[ok](#real-heading) [bad](gone.md)'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:5: link gone.md"
  expect_no_out "real-heading"

# ---------------------------------------------------------------------------------------------
# BUG-310  scripts/doc-accuracy.sh EXTRACT_AWK reference-definition rule (lines ~338-344)
#
# Any line that starts `[label]: ` is read as a link reference definition and the first word
# after it is a link target. A GitHub footnote definition `[^1]: Some text.` has that shape, so
# `Footnote` is looked up as a file and counted unresolved. Footnotes are GitHub Flavored
# Markdown (https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#footnotes),
# so a README that uses one is reported as holding a broken reference that is not one.
# ---------------------------------------------------------------------------------------------
t "BUG-310: a footnote definition '[^1]: Footnote text.' is not a link reference"
  if bug_gate "BUG-310"; then
    mk_d
    base
    put README.md $'# Title\n\nA claim.[^1]\n\n[^1]: Footnote text goes here.'
    run_da
    [ "$STATUS" -eq 0 ] && _ok || _no "a footnote was counted as an unresolved link (exit $STATUS)" "$OUTPUT"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-311  scripts/doc-accuracy.sh ANCHOR_AWK fence close (lines ~380-384)
#
# EXTRACT_AWK closes a fence only on a line of the same character that is at least as long as
# the opener (length(trim(t)) >= flen). ANCHOR_AWK closes on ANY fence line of three or more
# of the character, so a 4-backtick block that shows a 3-backtick block inside it ends at the
# inner closer, and the outer closer then OPENS a fence. Every heading after it is skipped, so
# a link to a real heading below it is counted as an unresolved anchor.
# ---------------------------------------------------------------------------------------------
t "BUG-311: a heading after a 4-backtick block that holds a 3-backtick block is still an anchor"
  if bug_gate "BUG-311"; then
    mk_d
    FOUR='````'
    base
    put README.md "# Title

A fenced block, written as Markdown:

${FOUR}md
\`\`\`js
x = 1
\`\`\`
${FOUR}

## Real Heading

[ok](#real-heading)"
    run_da
    [ "$STATUS" -eq 0 ] && _ok || _no "a link to a heading below a nested fence was counted unresolved (exit $STATUS)" "$OUTPUT"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-312  scripts/readings-record.sh + scripts/lib/readings.sh readings_evidence_split
#
# A tab inside an evidence line is accepted at record time (the six ' | ' fields are checked, a
# tab is not). The stored line is tab-separated, so the tab adds a field: readings_split reads
# the tail as a `counts` field that is not <key>=<n> pairs and rejects the line. build() runs
# readings_split on the file's last line before every later append, so one such line makes every
# later run for that dimension die "the last line ... cannot be read" until someone edits the
# readings branch by hand. The tab can come from a checker's `not covered — <why>`, which copies
# a line of a tool's output.
# ---------------------------------------------------------------------------------------------
new_proj() {
  P=$(mk_repo proj)
  git -C "$P" branch -qM main
  O=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare "$O"
  git -C "$O" symbolic-ref HEAD refs/heads/main
  git -C "$P" remote add origin "$O"
  git -C "$P" push -q origin main
}
rec() { OUTPUT=$(cd "$P" && bash "$REC" "$@" 2>&1); STATUS=$?; }

t "control: two runs for a dimension append two lines"
  new_proj
  printf '%s\n' 'supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass' > "$TEST_TMP/ok1"
  rec --date 2026-11-06 --run 1 --from "$TEST_TMP/ok1" supply-chain
  expect_exit 0
  rec --date 2026-11-07 --run 2 --from "$TEST_TMP/ok1" supply-chain
  expect_exit 0

t "BUG-312: an evidence line with a tab inside it does not stop the next day's run being recorded"
  if bug_gate "BUG-312"; then
    new_proj
    printf 'supply-chain | enforce | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner:%scommand not found\n' "$TAB" > "$TEST_TMP/tab1"
    printf '%s\n' 'supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass' > "$TEST_TMP/ok2"
    rec --date 2026-11-06 --run 1 --from "$TEST_TMP/tab1" supply-chain
    rec --date 2026-11-07 --run 2 --from "$TEST_TMP/ok2" supply-chain
    [ "$STATUS" -eq 0 ] && _ok || _no "the next run was refused after a tab line was recorded (exit $STATUS)" "$OUTPUT"
  fi
