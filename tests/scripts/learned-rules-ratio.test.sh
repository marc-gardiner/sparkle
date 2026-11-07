#!/usr/bin/env bash
# Tests for scripts/learned-rules-ratio.sh (ROADMAP.md Phase 88, the cheap half): the close-out's
# line of learned rules by `kind`, checks landed and rules retired for a check.
#
# The properties pinned: a rule with no `kind`, or a value outside the closed set, counts as
# judgment and is shown as unclassified; a retired rule is not active, read as rules-index.sh reads
# it (a comment after an empty superseded_by does not retire); "this task" means changed since
# --base, so a rule already retired there is not counted again; one check retiring two rules is
# one check landed.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
GUARD="${LEARNED_RULES_RATIO:-$REPO_ROOT/scripts/learned-rules-ratio.sh}"

L=.sparkle/agent-rules/_learned

# rule <repo> <name> <frontmatter-lines> -- writes $L/<name>.md, not committed.
rule() {
  mkdir -p "$1/$L"
  printf -- '---\n%s\n---\n- a bullet\n' "$3" > "$1/$L/$2.md"
}

base() { git -C "$1" add -A && git -C "$1" commit -qm base; }

run_r() { run_guard --base "$BASE" "$R/$L"; }

# --- usage ---------------------------------------------------------------------------------

t "usage: no --base exits 2"
  R=$(mk_repo); rule "$R" a 'kind: judgment'
  run_guard "$R/$L"
  expect_exit 2
  expect_out "usage"

t "usage: a --base that is not a commit exits 2"
  run_guard --base no-such-ref "$R/$L"
  expect_exit 2
  expect_out "not a commit"

t "usage: an unknown flag exits 2"
  run_guard --base HEAD --all "$R/$L"
  expect_exit 2

# --- by kind -------------------------------------------------------------------------------

t "kind: checkable and judgment are counted, and an unclassified rule reads as judgment"
  R=$(mk_repo); BASE=HEAD
  rule "$R" a 'kind: checkable'
  rule "$R" b 'kind: judgment'
  rule "$R" c 'priority: low'
  run_r
  expect_exit 0
  expect_out "- Learned rules: 3 active (checkable 1, judgment 2, of which 1 unclassified); checks landed this task: 0; rules retired for a check this task: 0."

t "kind: the line says where the last two numbers come from"
  expect_out "The last two read superseded_by: check:<path>, which no Sparkle step sets yet."

t "kind: a value outside the closed set is unclassified, and a comment after it is not part of it"
  R=$(mk_repo); BASE=HEAD
  rule "$R" a 'kind: checkable   # names the diff'
  rule "$R" b 'kind: maybe'
  run_r
  expect_out "2 active (checkable 1, judgment 1, of which 1 unclassified)"

t "kind control: a markdown file with no frontmatter is not a rule"
  R=$(mk_repo); BASE=HEAD
  rule "$R" a 'kind: judgment'
  printf 'notes\n' > "$R/$L/README.md"
  run_r
  expect_out "1 active (checkable 0, judgment 1, of which 0 unclassified)"

t "kind: a CRLF rule file is read"
  R=$(mk_repo); BASE=HEAD
  mkdir -p "$R/$L"; printf -- '---\r\nkind: checkable\r\n---\r\n' > "$R/$L/a.md"
  run_r
  expect_out "1 active (checkable 1, judgment 0"

t "kind: no _learned folder prints zeros and says so"
  R=$(mk_repo); BASE=HEAD
  run_r
  expect_exit 0
  expect_out "- Learned rules: 0 active (no _learned/ folder)"

# --- retired -------------------------------------------------------------------------------

t "retired: a rule merged away or expired is not active"
  R=$(mk_repo); BASE=HEAD
  rule "$R" a 'kind: judgment'
  rule "$R" b $'kind: checkable\nsuperseded_by: a'
  rule "$R" c 'superseded_by: "expired"'
  run_r
  expect_out "1 active (checkable 0, judgment 1, of which 0 unclassified)"
  expect_out "rules retired for a check this task: 0"

t "retired control: an empty superseded_by with a comment does not retire (BUG-208's reading)"
  R=$(mk_repo); BASE=HEAD
  rule "$R" a $'kind: judgment\nsuperseded_by:     # set when merged'
  run_r
  expect_out "1 active"

t "retired: rules retired for a check since --base are counted, and one check is one landed"
  R=$(mk_repo)
  rule "$R" a 'kind: checkable'; rule "$R" b 'kind: checkable'; rule "$R" c 'kind: judgment'
  base "$R"; BASE=$(git -C "$R" rev-parse HEAD)
  rule "$R" a $'kind: checkable\nsuperseded_by: check:scripts/no-raw-sql.sh'
  rule "$R" b $'kind: checkable\nsuperseded_by: check:scripts/no-raw-sql.sh   # landed'
  run_r
  expect_out "1 active (checkable 0, judgment 1, of which 0 unclassified); checks landed this task: 1; rules retired for a check this task: 2."

t "retired control: a rule already retired for a check at --base is not counted again"
  R=$(mk_repo)
  rule "$R" a $'kind: checkable\nsuperseded_by: check:scripts/old.sh'
  base "$R"; BASE=$(git -C "$R" rev-parse HEAD)
  rule "$R" b $'kind: checkable\nsuperseded_by: check:scripts/new.sh'
  run_r
  expect_out "checks landed this task: 1; rules retired for a check this task: 1."

t "retired control: a rule merged into another rule is not retired for a check"
  R=$(mk_repo)
  rule "$R" a 'kind: checkable'
  base "$R"; BASE=$(git -C "$R" rev-parse HEAD)
  rule "$R" a $'kind: checkable\nsuperseded_by: b'
  run_r
  expect_out "checks landed this task: 0; rules retired for a check this task: 0."
