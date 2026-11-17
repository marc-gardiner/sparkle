#!/usr/bin/env bash
# Pins the Agentic rows in the llm-security lens's checklist (ROADMAP.md Phase 87, Wave 4,
# docs/quality-programme-design.md § The OWASP Top 10 for Agentic Applications).
#
# context/api-llm-requirements.md holds one table of OWASP Top 10 for LLM Applications 2025
# rows, and carries the OWASP Top 10 for Agentic Applications 2026 in two ways: new rows for the
# risks the LLM rows did not cover (ASI03, ASI05, ASI06, ASI07, ASI08, ASI09, ASI10), and
# sharpened LLM rows for the ones they partly did (ASI01, ASI02, ASI04). A list under the table
# says, for each of the ten, which rows check it. No script reads this table, so this file is
# what stops a row being dropped, a cell being lost, or the list naming a row that is gone.
#
# Each check runs through a function that takes the file to read, so the controls below can
# prove it fails on a broken copy before the real file is trusted.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
REQ="$REPO_ROOT/context/api-llm-requirements.md"
LENS="$REPO_ROOT/context/lenses/llm-security.md"
REGISTRY="$REPO_ROOT/context/quality-registry.yaml"
URL="https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/"
ALL="01 02 03 04 05 06 07 08 09 10"
NEW="03 05 06 07 08 09 10"
SHARPENED="01 02 04"

# table_rows <file> -- the checklist's rows (a line opening `| [`), CR stripped.
table_rows() { tr -d '\r' < "$1" | grep '^| \['; }

# row_for <file> <id> -- the table row whose ID cell is that id, or nothing.
row_for() { table_rows "$1" | grep -F "| [$2](" | head -n 1; }

# cell <row> <n> -- the nth cell, trimmed (1 = ID, 5 = Blocker when).
cell() { printf '%s' "$1" | awk -F'|' -v n="$(($2 + 1))" '{ gsub(/^[ \t]+|[ \t]+$/, "", $n); print $n }'; }

# check_new_row <file> <NN> -- silent and 0 when ASINN:2026 has its own row, linked to the
# document, with every cell filled; otherwise one plain line and 1.
check_new_row() {
  local row n
  row=$(row_for "$1" "ASI$2:2026")
  [ -n "$row" ] || { echo "no row for ASI$2:2026"; return 1; }
  case "$row" in
    "| [ASI$2:2026]($URL) |"*) ;;
    *) echo "ASI$2:2026's ID cell does not link to $URL"; return 1 ;;
  esac
  for n in 2 3 4 5; do
    [ -n "$(cell "$row" "$n")" ] || { echo "ASI$2:2026's cell $n is empty"; return 1; }
  done
}

# check_shape <file> -- every row has the five cells the lens reads (ID, Risk, Applies when,
# What to check, Blocker when): 7 pieces split on `|`, so no cell holds a pipe of its own.
check_shape() {
  local bad
  bad=$(table_rows "$1" | awk -F'|' 'NF != 7 { print NR ": " NF - 2 " cells" }' | head -n 3)
  [ -z "$bad" ] || { echo "rows without five cells: $bad"; return 1; }
}

# check_cites <file> <NN> -- a sharpened LLM row names ASINN:2026 and links the document.
check_cites() {
  local row
  row=$(table_rows "$1" | grep -F "ASI$2:2026" | head -n 1)
  [ -n "$row" ] || { echo "no table row cites ASI$2:2026"; return 1; }
  case "$row" in
    *"($URL)"*) ;;
    *) echo "the row citing ASI$2:2026 does not link $URL"; return 1 ;;
  esac
}

# check_where <file> <NN> -- the list says where ASINN:2026 is checked, and every id it names
# is a row of the table.
check_where() {
  local line id
  line=$(tr -d '\r' < "$1" | grep -F -- "- ASI$2:2026 checked by " | head -n 1)
  [ -n "$line" ] || { echo "the 'checked by' list has no line for ASI$2:2026"; return 1; }
  for id in $(printf '%s' "${line#*checked by }" | grep -oE '(LLM|ASI)[0-9]+:20[0-9]+'); do
    [ -n "$(row_for "$1" "$id")" ] || { echo "ASI$2:2026 names $id, which has no row"; return 1; }
  done
}

# --- the real file ----------------------------------------------------------------------

t "the five-cell shape holds for every row"
  OUTPUT=$(check_shape "$REQ"); STATUS=$?
  expect_exit 0

for n in $NEW; do
  t "ASI$n:2026 has its own row, linked, every cell filled"
    OUTPUT=$(check_new_row "$REQ" "$n"); STATUS=$?
    expect_exit 0
done

for n in $SHARPENED; do
  t "ASI$n:2026 is cited, with the link, by the LLM row that was sharpened for it"
    OUTPUT=$(check_cites "$REQ" "$n"); STATUS=$?
    expect_exit 0
done

for n in $ALL; do
  t "the 'checked by' list covers ASI$n:2026 and names only rows that exist"
    OUTPUT=$(check_where "$REQ" "$n"); STATUS=$?
    expect_exit 0
done

t "the LLM rows are all still there"
  miss=""
  for n in 01 02 03 04 05 06 07 08 09 10; do
    [ -n "$(row_for "$REQ" "LLM$n:2025")" ] || miss="$miss LLM$n:2025"
  done
  OUTPUT="$miss"; STATUS=$([ -z "$miss" ] && echo 0 || echo 1)
  expect_exit 0

t "the pinned-standard line names the Agentic Top 10, its version and the check date"
  grep -F -A3 "Second pinned standard" "$REQ" > "$TEST_TMP/pinned.txt"
  grep -qF "OWASP Top 10 for Agentic Applications" "$TEST_TMP/pinned.txt" &&
    grep -qF "($URL)" "$TEST_TMP/pinned.txt" &&
    grep -qF "version 2026, December 2025" "$TEST_TMP/pinned.txt" &&
    grep -qF "2026-11-08" "$TEST_TMP/pinned.txt"
  STATUS=$?; OUTPUT=""
  expect_exit 0

t "the lens reads both tables and its report names the Agentic standard"
  grep -qF "OWASP Top 10 for Agentic Applications" "$LENS" &&
    grep -qF "ASI" "$LENS" && grep -qF "api-llm-requirements.md" "$LENS"
  STATUS=$?; OUTPUT=""
  expect_exit 0

t "the registry's llm-security standard names the Agentic Top 10 beside the LLM one"
  awk '/- id: llm-security/ { on = 1 } on && /default_standard:/ { print; exit }' "$REGISTRY" |
    grep -F "LLM Applications 2025" | grep -qF "Agentic Applications 2026"
  STATUS=$?; OUTPUT=""
  expect_exit 0

# --- controls: each check fails on a broken copy ----------------------------------------

break_copy() { # break_copy <name> <sed script> -- a copy of the requirements, edited
  local f="$TEST_TMP/$1.md"
  sed "$2" "$REQ" > "$f"
  printf '%s' "$f"
}

t "control: a dropped ASI07 row is reported"
  f=$(break_copy drop07 '/^| \[ASI07:2026\]/d')
  OUTPUT=$(check_new_row "$f" 07); STATUS=$?
  expect_exit 1
  expect_out "no row for ASI07:2026"

t "control: a row that loses its link is reported"
  f=$(break_copy nolink "s#^| \[ASI05:2026\]($URL)#| [ASI05:2026](https://example.com/x)#")
  OUTPUT=$(check_new_row "$f" 05); STATUS=$?
  expect_exit 1
  expect_out "does not link"

t "control: an emptied Blocker cell is reported"
  f="$TEST_TMP/blank.md"
  awk -F'|' -v OFS='|' '/^\| \[ASI09:2026\]/ { $6 = " " } { print }' "$REQ" > "$f"
  OUTPUT=$(check_new_row "$f" 09); STATUS=$?
  expect_exit 1
  expect_out "cell 5 is empty"

t "control: a row with an extra pipe is reported by the shape check"
  f=$(break_copy pipe 's/^\(| \[ASI08:2026\].*\) |$/\1 | extra |/')
  OUTPUT=$(check_shape "$f"); STATUS=$?
  expect_exit 1
  expect_out "cells"

t "control: a sharpened row that stops citing its ASI id is reported"
  f=$(break_copy uncited 's/ASI01:2026/ASI-one/g')
  OUTPUT=$(check_cites "$f" 01); STATUS=$?
  expect_exit 1
  expect_out "no table row cites ASI01:2026"

t "control: a 'checked by' line that names a deleted row is reported"
  f=$(break_copy gone '/^| \[LLM08:2025\]/d')
  OUTPUT=$(check_where "$f" 06); STATUS=$?
  expect_exit 1
  expect_out "has no row"

t "control: a missing 'checked by' line is reported"
  f=$(break_copy nowhere '/- ASI10:2026 checked by /d')
  OUTPUT=$(check_where "$f" 10); STATUS=$?
  expect_exit 1
  expect_out "no line for ASI10:2026"
