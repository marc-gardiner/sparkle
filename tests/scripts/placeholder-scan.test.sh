#!/usr/bin/env bash
# Tests for scripts/placeholder-scan.sh — the advisory check that reports how
# much of a Sparkle file is still its template.
#
# Runs against the REAL templates/product-template.md by default, so a change to
# the template's shape shows up here rather than as a silently empty report.
#
# The two properties that matter and are pinned hardest:
#   1. A project's OWN bracketed prose is not a placeholder. The check compares
#      against the template rather than grepping for brackets precisely so this
#      holds; without it the check fires on real content and gets ignored.
#   2. A commented-out exemplar is not unfilled, and an uncommented one that was
#      never filled in is.
#
# product.md's `**Assessed**: no` NFR groups, and the separate count the scan
# kept for them, went in ROADMAP.md Phase 87 Wave 2 item 3: quality targets live
# in .sparkle/quality.md now (docs/quality-programme-design.md § 4).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
SCAN="${PLACEHOLDER_SCAN:-$ROOT/scripts/placeholder-scan.sh}"
TPL="$ROOT/templates/product-template.md"

run_scan() {
  OUTPUT=$(bash "$SCAN" "$@" 2>&1)
  STATUS=$?
}

mk() {  # mk <name> <content>
  printf '%s\n' "$2" > "$TEST_TMP/$1"
  TARGET="$TEST_TMP/$1"
}

# --- usage and error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2"
  run_scan
  expect_exit 2
  expect_out "usage"

t "usage: a flag exits 2 — the check is advisory and has none"
  run_scan --fix
  expect_exit 2
  expect_out "no flags"

t "usage: missing file exits 2"
  run_scan "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "file not found"

t "usage: too many arguments exits 2"
  mk "a.md" "x"
  run_scan "$TARGET" "$TPL" extra
  expect_exit 2
  expect_out "too many arguments"

t "usage: an unresolvable template exits 2 rather than reporting nothing"
  mk "orphan.md" "x"
  run_scan "$TARGET" "$TEST_TMP/no-such-template.md"
  expect_exit 2
  expect_out "template not found"

t "the template is inferred from the file's basename"
  cp "$TPL" "$TEST_TMP/product.md"
  run_scan "$TEST_TMP/product.md"
  expect_exit 1
  expect_out "product-template.md"

# --- the core signal --------------------------------------------------------

t "a verbatim template copy reports unfilled lines and exits 1"
  cp "$TPL" "$TEST_TMP/fresh.md"
  run_scan "$TEST_TMP/fresh.md" "$TPL"
  expect_exit 1
  expect_out "unfilled template line(s)"

t "unfilled lines are attributed to their section"
  cp "$TPL" "$TEST_TMP/sec.md"
  run_scan "$TEST_TMP/sec.md" "$TPL"
  expect_out "§ Project Foundation"

t "the section label carries no leading hashes"
  cp "$TPL" "$TEST_TMP/sec2.md"
  run_scan "$TEST_TMP/sec2.md" "$TPL"
  expect_out "§ Primary Users"
  expect_no_out "§ ### Primary Users"

t "a filled-in line stops being counted"
  cp "$TPL" "$TEST_TMP/filled-one.md"
  before=$(bash "$SCAN" "$TEST_TMP/filled-one.md" "$TPL" | sed -nE 's/^VERDICT: ([0-9]+) unfilled.*/\1/p')
  sed -i.bak -E 's/^- \*\*Project Name\*\*.*/- **Project Name**: acme-api/' "$TEST_TMP/filled-one.md"
  after=$(bash "$SCAN" "$TEST_TMP/filled-one.md" "$TPL" | sed -nE 's/^VERDICT: ([0-9]+) unfilled.*/\1/p')
  if [ -n "$before" ] && [ -n "$after" ] && [ "$after" -eq $((before - 1)) ]; then
    OUTPUT="counted down"; STATUS=0
  else
    OUTPUT="before=$before after=$after"; STATUS=1
  fi
  expect_exit 0

t "a fully-filled file exits 0"
  # Every template line replaced, so nothing is byte-identical any more.
  sed -E 's/\[[^]]*\]/real value/g' "$TPL" > "$TEST_TMP/done.md"
  run_scan "$TEST_TMP/done.md" "$TPL"
  expect_exit 0
  expect_out "no unfilled template lines"

# --- false-positive resistance ----------------------------------------------

t "a project's own bracketed prose is not a placeholder"
  mk "own.md" $'# Product Brief\n\n## Product Overview\n\n- **Name**: Acme [internal codename Bluebird]\n'
  run_scan "$TARGET" "$TPL"
  expect_exit 0

t "a markdown link is not a placeholder"
  mk "link.md" $'## Product Overview\n\n- See the [rollout plan](https://example.invalid/plan).\n'
  run_scan "$TARGET" "$TPL"
  expect_exit 0

t "a list item starting with '-' does not abort the scan"
  # Regression: the template-membership test shelled out to grep, which parsed
  # a leading "-" in the line as a flag and killed the run mid-file.
  mk "dash.md" $'## Key Functionality\n\n- [Core capability 1]\n'
  run_scan "$TARGET" "$TPL"
  expect_exit 1
  expect_no_out "invalid option"
  expect_no_out "Usage: grep"

t "a line matching the template but carrying no placeholder is not counted"
  mk "heading-only.md" $'## Product Overview\n\n## Key Functionality\n'
  run_scan "$TARGET" "$TPL"
  expect_exit 0

# --- commented exemplars ------------------------------------------------------

# A template of its own, so this pins the scan and not the product template's
# current content.
printf '## Targets\n\n<!--\n- **Response Time**: [Target latency, e.g., p95 < 200ms]\n-->\n' > "$TEST_TMP/exemplar.tpl.md"

t "commented-out exemplars are not counted as unfilled content"
  mk "commented.md" $'## Targets\n\n<!--\n- **Response Time**: [Target latency, e.g., p95 < 200ms]\n-->\n'
  run_scan "$TARGET" "$TEST_TMP/exemplar.tpl.md"
  expect_exit 0
  expect_no_out "Response Time"

t "uncommenting an exemplar without filling it DOES count"
  # The other direction: once a field is live in the document, an unreplaced
  # exemplar is a real gap again.
  mk "uncommented.md" $'## Targets\n\n- **Response Time**: [Target latency, e.g., p95 < 200ms]\n'
  run_scan "$TARGET" "$TEST_TMP/exemplar.tpl.md"
  expect_exit 1
  expect_out "Response Time"

# --- the NFR groups moved to quality.md (Phase 87 Wave 2 item 3) --------------

t "the shipped product template has no NFR groups left"
  if grep -qE '^## Non-Functional Requirements|\*\*Assessed\*\*' "$TPL"; then
    OUTPUT="templates/product-template.md still carries an NFR group"; STATUS=1
  else
    OUTPUT="none"; STATUS=0
  fi
  expect_exit 0

t "a leftover '**Assessed**: no' line in an old product.md is neither counted nor reported"
  mk "assessed.md" $'## Non-Functional Requirements\n\n### Performance\n\n**Assessed**: no\n'
  run_scan "$TARGET" "$TPL"
  expect_exit 0
  expect_out "no unfilled template lines"
  expect_no_out "Assessed"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

PS78="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/placeholder-scan.sh"

t "BUG-78: an unfilled template line carrying an inline comment is counted"
  printf '# T\n\n**ID**: [the-id]  <!-- kebab-case -->\n' > "$TEST_TMP/b78.tpl.md"
  printf '# T\n\n**ID**: [the-id]  <!-- kebab-case -->\n' > "$TEST_TMP/b78.md"
  run_cmd bash "$PS78" "$TEST_TMP/b78.md" "$TEST_TMP/b78.tpl.md"
  expect_exit 1
  expect_out "1 unfilled template line(s)"

t "BUG-78: the shipped journey template's own Journey ID line is reported when unfilled"
  cp "$(cd "$(dirname "$ASSERT")/../.." && pwd)/templates/journey-template.md" "$TEST_TMP/journey.md"
  run_cmd bash "$PS78" "$TEST_TMP/journey.md"
  expect_out "**Journey ID**: [journey-id]"

t "BUG-78 control: the same line FILLED in, comment kept, is not counted"
  printf '# T\n\n**ID**: checkout-flow  <!-- kebab-case -->\n' > "$TEST_TMP/b78ok.md"
  run_cmd bash "$PS78" "$TEST_TMP/b78ok.md" "$TEST_TMP/b78.tpl.md"
  expect_exit 0

t "BUG-78 control: a placeholder that lives only INSIDE the comment is not counted"
  printf '# T\n\n**ID**: done <!-- [the-id] -->\n' > "$TEST_TMP/b78c.tpl.md"
  cp "$TEST_TMP/b78c.tpl.md" "$TEST_TMP/b78c.md"
  run_cmd bash "$PS78" "$TEST_TMP/b78c.md" "$TEST_TMP/b78c.tpl.md"
  expect_exit 0

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-09  placeholder-scan.sh:63
#
# has_placeholder is documented as excluding markdown links: "a [bracketed]
# span not immediately followed by '(', so a markdown link [text](url) is not
# mistaken for one". The regex is `\[[^]]+\](\(|$|[^(])` -- whose first
# alternative is the very '(' the comment says to exclude, so it matches
# everything. Code and comment say opposite things.
# ---------------------------------------------------------------------------

t "BUG-09: a markdown link is not counted as an unfilled placeholder"
  mkdir -p "$TEST_TMP/ps"
  printf '# Doc\n\nSee [the guide](https://example.com/guide) for details.\n' \
    > "$TEST_TMP/ps/x-template.md"
  cp "$TEST_TMP/ps/x-template.md" "$TEST_TMP/ps/x.md"
  run_cmd bash "$PLACEHOLDER_SCAN" "$TEST_TMP/ps/x.md" "$TEST_TMP/ps/x-template.md"
  expect_exit 0
  expect_out "no unfilled template lines"

t "BUG-09 control: a real bracketed placeholder is still counted"
  mkdir -p "$TEST_TMP/ps2"
  printf '# Doc\n\n**Uptime Target**: [SLA, e.g. 99.9%%]\n' > "$TEST_TMP/ps2/y-template.md"
  cp "$TEST_TMP/ps2/y-template.md" "$TEST_TMP/ps2/y.md"
  run_cmd bash "$PLACEHOLDER_SCAN" "$TEST_TMP/ps2/y.md" "$TEST_TMP/ps2/y-template.md"
  expect_exit 1
