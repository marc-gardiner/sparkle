#!/usr/bin/env bash
# Pins the OWASP Top 10:2025 rows in the code-security lens (ROADMAP.md Phase 87, Wave 4,
# docs/quality-programme-design.md § The OWASP Top 10:2025 in).
#
# context/lenses/code-security.md pins OWASP ASVS 5.0.0 and names the OWASP Top 10:2025 as a
# second standard. It holds two things the Top 10 adds: a `### OWASP Top 10:2025 rows` checklist of rows a reviewer
# can apply to a diff, each tagged with the Top 10 id and the ASVS requirement it matches, and a
# table that gives each of the ten categories a verdict (covered, partly covered, not checked)
# and says where it is checked. No script reads either, so this file is what stops a category
# being dropped, a row losing its source, or the table naming a lens or a script that is gone.
#
# Each check runs through a function that takes the file to read, so the controls below can
# prove it fails on a broken copy before the real file is trusted.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LENS="$REPO_ROOT/context/lenses/code-security.md"
REGISTRY="$REPO_ROOT/context/quality-registry.yaml"
API_REST="$REPO_ROOT/context/api-rest-requirements.md"
BASE="https://top10.owasp.org/2025/"
EDITION="https://top10.owasp.org/2025/"
ALL="01 02 03 04 05 06 07 08 09 10"

# page_of <NN> -- the official category page's path under $BASE.
page_of() {
  case "$1" in
    01) echo "A01_2025-Broken_Access_Control/" ;;
    02) echo "A02_2025-Security_Misconfiguration/" ;;
    03) echo "A03_2025-Software_Supply_Chain_Failures/" ;;
    04) echo "A04_2025-Cryptographic_Failures/" ;;
    05) echo "A05_2025-Injection/" ;;
    06) echo "A06_2025-Insecure_Design/" ;;
    07) echo "A07_2025-Authentication_Failures/" ;;
    08) echo "A08_2025-Software_or_Data_Integrity_Failures/" ;;
    09) echo "A09_2025-Security_Logging_and_Alerting_Failures/" ;;
    10) echo "A10_2025-Mishandling_of_Exceptional_Conditions/" ;;
  esac
}

# table_rows <file> -- the category table's rows (a line opening `| [A`), CR stripped.
table_rows() { tr -d '\r' < "$1" | grep '^| \[A'; }

# row_for <file> <NN> -- the row whose ID cell is AN:2025, or nothing.
row_for() { table_rows "$1" | grep -F "| [A$2:2025](" | head -n 1; }

# cell <row> <n> -- the nth cell, trimmed (1 = ID, 3 = Verdict, 5 = Not checked here).
cell() { printf '%s' "$1" | awk -F'|' -v n="$(($2 + 1))" '{ gsub(/^[ \t]+|[ \t]+$/, "", $n); print $n }'; }

# check_row <file> <NN> -- silent and 0 when A<NN>:2025 has its row, linked to its own
# category page, with all five cells filled and a verdict from the closed set; otherwise one
# plain line and 1.
check_row() {
  local row n v
  row=$(row_for "$1" "$2")
  [ -n "$row" ] || { echo "no row for A$2:2025"; return 1; }
  case "$row" in
    "| [A$2:2025]($BASE$(page_of "$2")) |"*) ;;
    *) echo "A$2:2025's ID cell does not link $BASE$(page_of "$2")"; return 1 ;;
  esac
  for n in 2 3 4 5; do
    [ -n "$(cell "$row" "$n")" ] || { echo "A$2:2025's cell $n is empty"; return 1; }
  done
  v=$(cell "$row" 3)
  case "$v" in
    covered|"partly covered"|"not checked") ;;
    *) echo "A$2:2025's verdict '$v' is not covered, partly covered or not checked"; return 1 ;;
  esac
}

# check_shape <file> -- every row has the five cells: 7 pieces split on `|`, so no cell holds a
# pipe of its own.
check_shape() {
  local bad
  bad=$(table_rows "$1" | awk -F'|' 'NF != 7 { print NR ": " NF - 2 " cells" }' | head -n 3)
  [ -z "$bad" ] || { echo "rows without five cells: $bad"; return 1; }
}

# check_refs <file> <NN> -- every `API<n>:2023` row, `lens-id` and `scripts/x.sh` the row's
# cells 4 and 5 name exists: the API id in api-rest-requirements.md, the lens id as a registry
# dimension, the script on disk.
check_refs() {
  local row text tok
  row=$(row_for "$1" "$2")
  text="$(cell "$row" 4) $(cell "$row" 5)"
  for tok in $(printf '%s' "$text" | grep -oE 'API[0-9]+:2023' | sort -u); do
    grep -qF "| $tok |" "$API_REST" || { echo "A$2:2025 names $tok, which has no row"; return 1; }
  done
  for tok in $(printf '%s' "$text" | grep -oE '`[a-z][a-z-]*`' | tr -d '`' | sort -u); do
    grep -qE "^  - id: $tok\$" "$REGISTRY" || { echo "A$2:2025 names lens $tok, which is not a dimension"; return 1; }
  done
  for tok in $(printf '%s' "$text" | grep -oE 'scripts/[a-z-]+\.sh' | sort -u); do
    [ -f "$REPO_ROOT/$tok" ] || { echo "A$2:2025 names $tok, which does not exist"; return 1; }
  done
}

# rows7 <file> -- the checklist rows of § OWASP Top 10:2025 rows, one per line: a row opens with `□ ` and may
# run on over indented lines (the tag sits on the last), so the lines are joined and runs of
# spaces collapsed.
rows7() {
  tr -d '\r' < "$1" | awk '
    /^### OWASP Top 10:2025 rows/ { on = 1; next }
    /^##+ /     { if (row != "") print row; row = ""; on = 0 }
    !on         { next }
    /^□ /       { if (row != "") print row; row = $0; next }
    /^  +[^ ]/  { if (row != "") row = row " " $0; next }
    { if (row != "") print row; row = "" }
    END         { if (row != "") print row }' | sed -E 's/ +/ /g'
}

# check_why <file> <NN> -- a category whose verdict is not checked says why in cell 5 (more
# than a word), and one that is covered or partly covered has at least one row of the lens's § OWASP Top 10:2025 rows or § Authentication/Authorization
# tagged with its id.
check_why() {
  local row v
  row=$(row_for "$1" "$2")
  v=$(cell "$row" 3)
  if [ "$v" = "not checked" ]; then
    [ "$(cell "$row" 5 | wc -w)" -ge 8 ] || { echo "A$2:2025 is not checked and gives no reason"; return 1; }
  else
    rows7 "$1" | grep -qE "\[[^]]*A$2:2025[^]]*;" ||
      { echo "A$2:2025 is $v and no checklist row is tagged with it"; return 1; }
  fi
}

# check_section7 <file> -- every checklist row in the lens's § OWASP Top 10:2025 rows ends in a tag that names a Top 10 id and a
# source: an ASVS requirement and level, or `Sparkle`. Silent and 0, or the first untagged line.
check_section7() {
  local bad n
  n=$(rows7 "$1" | wc -l | tr -d ' ')
  [ "$n" -ge 20 ] || { echo "the OWASP Top 10:2025 rows section has only $n rows"; return 1; }
  bad=$(rows7 "$1" |
    grep -vE '\[A(0[1-9]|10):2025(, A(0[1-9]|10):2025)*; ([0-9]+\.[0-9]+\.[0-9]+ L[123](, )?)+\]$|\[A(0[1-9]|10):2025(, A(0[1-9]|10):2025)*; Sparkle\]$' | head -n 1)
  [ -z "$bad" ] || { echo "row without a Top 10 id and a source: $bad"; return 1; }
}

# --- the real file ----------------------------------------------------------------------

t "the five-cell shape holds for every row of the category table"
  OUTPUT=$(check_shape "$LENS"); STATUS=$?
  expect_exit 0

for n in $ALL; do
  t "A$n:2025 has its row: linked to its category page, every cell filled, a verdict from the set"
    OUTPUT=$(check_row "$LENS" "$n"); STATUS=$?
    expect_exit 0
  t "A$n:2025 names only API rows, lenses and scripts that exist"
    OUTPUT=$(check_refs "$LENS" "$n"); STATUS=$?
    expect_exit 0
  t "A$n:2025 is tagged on a checklist row, or says why it is not checked"
    OUTPUT=$(check_why "$LENS" "$n"); STATUS=$?
    expect_exit 0
done

t "the table holds exactly ten rows"
  OUTPUT=$(table_rows "$LENS" | wc -l | tr -d ' '); STATUS=0
  expect_out "10"

t "every row in the OWASP Top 10:2025 rows section cites a Top 10 id and a source"
  OUTPUT=$(check_section7 "$LENS"); STATUS=$?
  expect_exit 0

t "the original ASVS rows are all still there"
  miss=""
  for id in 2.2.2 1.2.4 1.2.5 5.3.2 11.2.1 8.3.1 16.2.5 13.3.1 12.2.1 16.5.1 1.3.2 12.3.2; do
    grep -qF "$id" "$LENS" || miss="$miss $id"
  done
  OUTPUT="$miss"; STATUS=$([ -z "$miss" ] && echo 0 || echo 1)
  expect_exit 0

t "the header names the Top 10:2025, its link and the check date, beside ASVS 5.0.0"
  head -n 20 "$LENS" > "$TEST_TMP/head.txt"
  grep -qF "OWASP ASVS 5.0.0" "$TEST_TMP/head.txt" &&
    grep -qF "OWASP Top 10:2025" "$TEST_TMP/head.txt" &&
    grep -qF "($EDITION)" "$TEST_TMP/head.txt" &&
    grep -qF "2026-11-08" "$TEST_TMP/head.txt"
  STATUS=$?; OUTPUT=""
  expect_exit 0

t "the registry's code-security standard names ASVS 5.0.0 and the Top 10:2025"
  awk '/- id: code-security/ { on = 1 } on && /default_standard:/ { print; exit }' "$REGISTRY" |
    grep -F "OWASP ASVS 5.0.0" | grep -qF "OWASP Top 10:2025"
  STATUS=$?; OUTPUT=""
  expect_exit 0

t "the registry's pinned-standards comment lists the Top 10:2025 with its link"
  grep -F "OWASP Top 10:2025" "$REGISTRY" | grep -qF "$EDITION"
  STATUS=$?; OUTPUT=""
  expect_exit 0

# --- controls: each check fails on a broken copy ----------------------------------------

break_copy() { # break_copy <name> <sed script> -- a copy of the lens, edited
  local f="$TEST_TMP/$1.md"
  sed "$2" "$LENS" > "$f"
  printf '%s' "$f"
}

t "control: a dropped A07 row is reported"
  f=$(break_copy drop07 '/^| \[A07:2025\]/d')
  OUTPUT=$(check_row "$f" 07); STATUS=$?
  expect_exit 1
  expect_out "no row for A07:2025"

t "control: a row that loses its link is reported"
  f=$(break_copy nolink "s#^| \[A05:2025\](${BASE}[^)]*)#| [A05:2025](https://example.com/x)#")
  OUTPUT=$(check_row "$f" 05); STATUS=$?
  expect_exit 1
  expect_out "does not link"

t "control: an emptied Checked-by cell is reported"
  f="$TEST_TMP/blank.md"
  awk -F'|' -v OFS='|' '/^\| \[A09:2025\]/ { $5 = " " } { print }' "$LENS" > "$f"
  OUTPUT=$(check_row "$f" 09); STATUS=$?
  expect_exit 1
  expect_out "cell 4 is empty"

t "control: a verdict outside the set is reported"
  f=$(break_copy badverdict '/^| \[A04:2025\]/s/| covered |/| mostly fine |/')
  OUTPUT=$(check_row "$f" 04); STATUS=$?
  expect_exit 1
  expect_out "is not covered, partly covered or not checked"

t "control: a row with an extra pipe is reported by the shape check"
  f=$(break_copy pipe 's/^\(| \[A08:2025\].*\) |$/\1 | extra |/')
  OUTPUT=$(check_shape "$f"); STATUS=$?
  expect_exit 1
  expect_out "cells"

t "control: a row naming a lens that is not a dimension is reported"
  f=$(break_copy badlens '/^| \[A09:2025\]/s/`observability`/`observability-gone`/')
  OUTPUT=$(check_refs "$f" 09); STATUS=$?
  expect_exit 1
  expect_out "is not a dimension"

t "control: a row naming an API id that has no row is reported"
  f=$(break_copy badapi '/^| \[A01:2025\]/s/API7:2023/API77:2023/')
  OUTPUT=$(check_refs "$f" 01); STATUS=$?
  expect_exit 1
  expect_out "has no row"

t "control: a row naming a script that does not exist is reported"
  f=$(break_copy badscript '/^| \[A03:2025\]/s#scripts/dependency-audit.sh#scripts/dependency-gone.sh#')
  OUTPUT=$(check_refs "$f" 03); STATUS=$?
  expect_exit 1
  expect_out "does not exist"

t "control: a not-checked category with no reason is reported"
  f="$TEST_TMP/noreason.md"
  awk -F'|' -v OFS='|' '/^\| \[A06:2025\]/ { $6 = " no " } { print }' "$LENS" > "$f"
  OUTPUT=$(check_why "$f" 06); STATUS=$?
  expect_exit 1
  expect_out "gives no reason"

t "control: a category with no tagged checklist row is reported"
  f=$(break_copy untagged 's/A10:2025; /A-ten; /')
  OUTPUT=$(check_why "$f" 10); STATUS=$?
  expect_exit 1
  expect_out "no checklist row is tagged"

t "control: an OWASP Top 10:2025 rows row without a source is reported"
  f=$(break_copy nosource 's/\[A04:2025; 11\.5\.1 L2\]$//')
  OUTPUT=$(check_section7 "$f"); STATUS=$?
  expect_exit 1
  expect_out "without a Top 10 id and a source"
