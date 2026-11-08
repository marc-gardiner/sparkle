#!/usr/bin/env bash
# Tests for scripts/quality-profile-svg.sh, the sparkle profile's pictures (ROADMAP.md Phase 87,
# Wave 3c item 1b; docs/quality-programme-design.md § 22 and § 24).
#
# The script draws a radar SVG (nine spokes, one per family, a ring for the targets, the
# project's shape over it) and one drill-down SVG per family, from scripts/quality-profile.sh's
# --rows output and nothing else. It never recomputes a distance or a state.
#
# The hand-written rows below hold every state the row format allows, so each one can be
# checked for its own look. Spoke order is row order: 1 behaves-correctly (hollow, 1.00),
# 2 performs-and-scales (advise-only), 3 stays-up (hollow, no distance), 4 protects-people-and-data
# (met, an overridden target), 5 usable-by-people (not-applied), 6 fits-surroundings (none-chosen),
# 7 easy-to-change (below 0.66, overridden), 8 evidence-quality (below 0.00), 9 ai-specific
# (none-chosen). The last case feeds the real scripts/quality-profile.sh's rows through it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SVG="$REPO_ROOT/scripts/quality-profile-svg.sh"
QP="$REPO_ROOT/scripts/quality-profile.sh"
TAB=$'\t'

# row <fields...> -- one tab-separated row.
row() { local IFS="$TAB"; printf '%s\n' "$*"; }

ROWS="$(
row family behaves-correctly hollow 1.00 functional-completeness
row dimension behaves-correctly functional-correctness enforce met 1.00 yes yes - task-c:no-spec -
row dimension behaves-correctly functional-completeness enforce hollow - - 0 - - "no reading"
row dimension behaves-correctly solves-real-problem advise hollow - - - advise,human-attested - "no attestation record yet"
row family performs-and-scales advise-only - -
row dimension performs-and-scales latency advise below 0.94 0.80 0.85 advise task-c:no-spec -
row family stays-up hollow - observability
row dimension stays-up observability enforce hollow - 0 0 - task-a:phase-1 "stale: 2 later task(s) recorded no reading"
row family protects-people-and-data met 1.00 code-security
row dimension protects-people-and-data code-security enforce met 1.00 1 2 overridden:0,threshold-was:0 task-c:no-spec -
row dimension protects-people-and-data llm-security enforce not-applied - - 0 - - "did not apply lately"
row na protects-people-and-data privacy "the product stores no personal data <& more>"
row family usable-by-people not-applied - -
row dimension usable-by-people accessibility enforce not-applied - - 0 - - "did not apply lately"
row family fits-surroundings none-chosen - -
row family easy-to-change below 0.66 readability-complexity
row dimension easy-to-change readability-complexity enforce below 0.66 3 2 overridden:0 task-c:no-spec -
row family evidence-quality below 0.00 test-effectiveness
row dimension evidence-quality test-effectiveness enforce below 0.00 no yes - task-c:no-spec -
row family ai-specific none-chosen - -
)"

# draw <rows-text> <out-dir> -- feed rows on stdin; sets OUTPUT and STATUS.
draw() { OUTPUT=$(printf '%s\n' "$1" | bash "$SVG" - --out "$2" 2>&1); STATUS=$?; }

# file_has <file> <substring> / file_lacks <file> <substring>
file_has() { if grep -qF -- "$2" "$1" 2>/dev/null; then _ok; else _no "expected $(basename "$1") to contain: $2" "$(cat "$1" 2>/dev/null)"; fi; }
file_lacks() { if grep -qF -- "$2" "$1" 2>/dev/null; then _no "expected $(basename "$1") NOT to contain: $2"; else _ok; fi; }

# line_of <file> <substring> -- the first line of <file> holding <substring>.
line_of() { grep -F -- "$2" "$1" | head -n 1; }

# attr <line> <name> -- an attribute's value on one SVG element line.
attr() { printf '%s\n' "$1" | sed -n "s/.* $2=\"\\([^\"]*\\)\".*/\\1/p"; }

D1="$TEST_TMP/one"; D2="$TEST_TMP/two"

t "P0: the rows draw, exit 0"
draw "$ROWS" "$D1"
expect_exit 0

t "P1: a radar and one drill-down per family, ten files, and the paths are listed"
n=$(find "$D1" -name '*.svg' | wc -l | tr -d ' ')
if [ "$n" = 10 ] && [ -f "$D1/radar.svg" ]; then _ok; else _no "expected radar.svg + 9 family files, got $n" "$(ls "$D1")"; fi
for f in behaves-correctly performs-and-scales stays-up protects-people-and-data usable-by-people fits-surroundings easy-to-change evidence-quality ai-specific; do
  [ -f "$D1/family-$f.svg" ] || _no "missing family-$f.svg" "$(ls "$D1")"
done
expect_out "$D1/radar.svg"
expect_out "$D1/family-ai-specific.svg"

t "S1: the same rows give byte-identical SVGs"
draw "$ROWS" "$D2"
same=1
for f in "$D1"/*.svg; do cmp -s "$f" "$D2/$(basename "$f")" || { same=0; _no "differs: $(basename "$f")"; }; done
[ "$same" = 1 ] && _ok

t "S2: CRLF rows draw the same bytes as LF rows"
D3="$TEST_TMP/crlf"
OUTPUT=$(printf '%s\n' "$ROWS" | sed 's/$/\r/' | bash "$SVG" - --out "$D3" 2>&1); STATUS=$?
if [ "$STATUS" = 0 ] && cmp -s "$D1/radar.svg" "$D3/radar.svg" && cmp -s "$D1/family-stays-up.svg" "$D3/family-stays-up.svg"; then _ok; else _no "CRLF rows drew differently (exit $STATUS)" "$OUTPUT"; fi

t "S3: the rows can come from a file as well as stdin"
D4="$TEST_TMP/fromfile"
printf '%s\n' "$ROWS" > "$TEST_TMP/rows.tsv"
run_cmd bash "$SVG" "$TEST_TMP/rows.tsv" --out "$D4"
if [ "$STATUS" = 0 ] && cmp -s "$D1/radar.svg" "$D4/radar.svg"; then _ok; else _no "file input drew differently (exit $STATUS)" "$OUTPUT"; fi

RADAR="$D1/radar.svg"

t "R1: nine spokes, one per family, in row order"
spokes=$(grep -c 'class="spoke spoke-' "$RADAR")
order=$(grep -o 'data-family="[^"]*"' "$RADAR" | sed 's/data-family="//; s/"$//' | tr '\n' ' ')
if [ "$spokes" = 9 ] && [ "$order" = "behaves-correctly performs-and-scales stays-up protects-people-and-data usable-by-people fits-surroundings easy-to-change evidence-quality ai-specific " ]; then _ok
else _no "spokes: $spokes, order: $order"; fi

t "R2: a ring for the targets"
file_has "$RADAR" 'class="target-ring"'

t "R3: each family state has a look of its own (stroke and dash pattern), on its spoke"
looks=""
for st in met below hollow advise-only not-applied none-chosen; do
  l=$(line_of "$RADAR" "class=\"spoke spoke-$st\"")
  [ -n "$l" ] || _no "no spoke drawn for state $st"
  looks+="$(attr "$l" stroke)|$(attr "$l" stroke-dasharray)"$'\n'
done
distinct=$(printf '%s' "$looks" | sort -u | grep -c .)
if [ "$distinct" = 6 ]; then _ok; else _no "expected 6 distinct looks, got $distinct" "$looks"; fi

t "R4: hollow, advise-only, not-applied and none-chosen spokes are each dashed differently"
dashes=""
for st in hollow advise-only not-applied none-chosen; do
  dashes+="$(attr "$(line_of "$RADAR" "class=\"spoke spoke-$st\"")" stroke-dasharray)"$'\n'
done
if [ "$(printf '%s' "$dashes" | sort -u | grep -c .)" = 4 ] && ! printf '%s' "$dashes" | grep -qx none; then _ok; else _no "dash patterns not distinct" "$dashes"; fi

t "R5: a point sits at the row's distance along its spoke (0.66 on spoke 7 of 9)"
# spoke 7 points at 150 degrees; the ring's radius is 200 around (380, 330):
# x = 380 + 0.66*200*cos(150) = 265.7, y = 330 + 0.66*200*sin(150) = 396.0
file_has "$RADAR" 'class="point point-below" cx="265.7" cy="396.0"'

t "R6: a met family's point is on the ring, filled; a hollow family's point is open"
file_has "$RADAR" 'class="point point-met" cx="553.2" cy="430.0"'
l=$(line_of "$RADAR" 'class="point point-hollow"')
if [ "$(attr "$l" fill)" = "#ffffff" ] && [ "$(attr "$(line_of "$RADAR" 'class="point point-met"')" fill)" != "#ffffff" ]; then _ok
else _no "the hollow point is not open, or the met point is" "$l"; fi

t "R7: a family with no distance has no point"
for f in performs-and-scales stays-up usable-by-people fits-surroundings ai-specific; do
  g=$(sed -n "/data-family=\"$f\"/,/<\/g>/p" "$RADAR")
  case "$g" in *'class="point'*) _no "$f has a point but no distance" "$g" ;; esac
done
_ok

t "R8: the shape joins only neighbouring spokes that both have a distance"
# Distances on spokes 1, 4, 7 and 8; only 7 and 8 are neighbours (8 is at 0.00, the centre).
file_has "$RADAR" 'class="shape" d="M 265.7 396.0 L 380.0 330.0"'

t "R9: a closed shape when every family has a distance"
CLOSED=$(printf '%s\n' "$ROWS" | awk -F'\t' 'BEGIN{OFS="\t"} $1=="family"{$3="met";$4="1.00"} $1!="family"{next} {print}')
draw "$CLOSED" "$TEST_TMP/closed"
file_has "$TEST_TMP/closed/radar.svg" 'class="shape shape-closed"'
file_has "$TEST_TMP/closed/radar.svg" ' Z"'

t "R10: an overridden target is marked on its family's ring, and only there"
marks=$(grep -o 'class="overridden" data-for="[^"]*"' "$RADAR" | sed 's/.*data-for="//; s/"$//' | tr '\n' ' ')
if [ "$marks" = "protects-people-and-data easy-to-change " ]; then _ok; else _no "overridden marks on: $marks"; fi

t "R11: no composite score: no overall number, count, grade or badge"
bad=$(grep -Eio 'score|grade|badge|sparkles: (yes|no)|[0-9]+ (of|/) [0-9]+' "$D1"/*.svg | head -n 3)
if [ -z "$bad" ]; then _ok; else _no "composite wording found" "$bad"; fi

t "D1: each drill-down holds its family's dimension rows, in row order"
ids=$(grep -o 'data-dimension="[^"]*"' "$D1/family-behaves-correctly.svg" | sed 's/data-dimension="//; s/"$//' | tr '\n' ' ')
if [ "$ids" = "functional-correctness functional-completeness solves-real-problem " ]; then _ok; else _no "dimensions: $ids"; fi

t "D2: a bar's length is the row's distance (0.66 of 380)"
file_has "$D1/family-easy-to-change.svg" 'class="bar bar-below" x="260" y="96" width="250.8"'

t "D3: met, below, hollow and not-applied bars each look different"
looks=""
for st in met below hollow not-applied; do
  f=$(grep -lF "class=\"bar bar-$st" "$D1"/family-*.svg | head -n 1)
  [ -n "$f" ] || _no "no bar drawn for state $st"
  l=$(line_of "$f" "class=\"bar bar-$st")
  looks+="$(attr "$l" fill)|$(attr "$l" stroke)|$(attr "$l" stroke-dasharray)"$'\n'
done
if [ "$(printf '%s' "$looks" | sort -u | grep -c .)" = 4 ]; then _ok; else _no "bar looks not distinct" "$looks"; fi

t "D4: an advise dimension's bar is pale and marked advise; an enforced one is not"
l=$(line_of "$D1/family-performs-and-scales.svg" 'class="bar bar-below advise"')
if [ "$(attr "$l" fill-opacity)" = "0.35" ]; then _ok; else _no "advise bar not pale" "$l"; fi
file_lacks "$D1/family-easy-to-change.svg" 'class="bar bar-below advise"'

t "D5: an overridden target's tick is dashed and names the registry's default"
l=$(line_of "$D1/family-easy-to-change.svg" 'class="target target-overridden"')
if [ -n "$(attr "$l" stroke-dasharray)" ]; then _ok; else _no "overridden tick not dashed" "$l"; fi
file_has "$D1/family-easy-to-change.svg" "target 2, looser than the registry's 0"
file_lacks "$D1/family-evidence-quality.svg" 'target-overridden'

t "D6: a none-chosen family's drill-down says so, and draws no bar"
file_has "$D1/family-fits-surroundings.svg" 'class="none-chosen"'
file_lacks "$D1/family-fits-surroundings.svg" 'class="bar'

t "D7: the drill-down shows the row's text as it is: reading, target, from, flags, note"
file_has "$D1/family-protects-people-and-data.svg" "measured 1; target 2; from task-c:no-spec; target 2 is looser than the registry's 0; target was 0 when measured"
file_has "$D1/family-behaves-correctly.svg" 'advise: shown, not counted; human-attested; no attestation record yet'
file_has "$D1/family-behaves-correctly.svg" 'Family: hollow, fresh ones at 1.00, decided by functional-completeness'

t "D8: an n/a dimension is listed with its reason, escaped"
file_has "$D1/family-protects-people-and-data.svg" 'class="na"'
file_has "$D1/family-protects-people-and-data.svg" 'privacy: the product stores no personal data &lt;&amp; more&gt;'

t "X1: every SVG is well-formed XML"
PY=""
for c in python3 python; do "$c" -c 'import sys' > /dev/null 2>&1 && { PY="$c"; break; }; done
if [ -z "$PY" ]; then _no "no Python to parse the SVGs with"
else
  out=$("$PY" -c 'import sys, xml.dom.minidom as m
for p in sys.argv[1:]:
    m.parse(p)
print("parsed", len(sys.argv) - 1)' "$D1"/*.svg 2>&1)
  if [ "$out" = "parsed 10" ]; then _ok; else _no "an SVG does not parse" "$out"; fi
fi

# --- rows that break the contract: FAIL (exit 1), nothing written --------------------------
bad_rows() { # bad_rows <name> <rows> <expected message part>
  local d="$TEST_TMP/bad-$1"
  draw "$2" "$d"
  expect_exit 1
  expect_out "$3"
  if [ -n "$(find "$d" -name '*.svg' 2>/dev/null)" ]; then _no "an SVG was written for bad rows"; else _ok; fi
  if [ -e "$d" ]; then _no "the folder was made for bad rows: the rows are checked before anything is written"; else _ok; fi
}

t "E1: a row with the wrong number of fields"
bad_rows fields "$(printf '%s\n' "$ROWS" | sed '2s/\t-$//')" "11 fields"

t "E2: a state the row format does not have"
bad_rows state "${ROWS/family${TAB}stays-up${TAB}hollow/family${TAB}stays-up${TAB}sparkling}" "state 'sparkling'"

t "E3: a distance that is not 1.00 or cut to two places"
bad_rows dist "${ROWS/below${TAB}0.66${TAB}3/below${TAB}0.666${TAB}3}" "distance '0.666'"

t "E4: not nine families"
bad_rows eight "$(printf '%s\n' "$ROWS" | grep -v "ai-specific")" "nine family rows"

t "E5: a dimension row under another family's row"
bad_rows misplaced "${ROWS/dimension${TAB}stays-up${TAB}observability/dimension${TAB}ai-specific${TAB}observability}" "not under its family"

t "E6: a family name that is not a slug cannot name a file"
bad_rows slug "${ROWS/family${TAB}ai-specific/family${TAB}../x}" "not a slug"

t "E7: an empty field, or a kind of row the format does not have"
bad_rows empty "${ROWS/yes${TAB}yes${TAB}-${TAB}task-c/yes${TAB}${TAB}-${TAB}task-c}" "empty field"
bad_rows kind "$(printf '%s\n%s\n' "$ROWS" "total${TAB}9")" "row kind 'total'"

t "E8: no rows at all"
bad_rows none "" "nine family rows"

t "E9: an unknown mode on a dimension row"
bad_rows mode "${ROWS/latency${TAB}advise${TAB}below/latency${TAB}watch${TAB}below}" "mode 'watch'"

t "E10: a family named twice"
bad_rows twice "$(printf '%s\n' "$ROWS" | sed 's/^family\tai-specific/family\tfits-surroundings/')" "appears twice"

# --- gap rows (design record § 63): checked, never drawn -----------------------------------
GAPS="$(
row gap evidence-quality test-effectiveness enforce below fix 1 0.00
row gap behaves-correctly solves-real-problem advise hollow build - -
)"

t "G1: gap rows after the families are accepted and change no picture"
D5="$TEST_TMP/gaps"
draw "$(printf '%s\n%s\n' "$ROWS" "$GAPS")" "$D5"
expect_exit 0
same=1
for f in "$D1"/*.svg; do cmp -s "$f" "$D5/$(basename "$f")" || { same=0; _no "gap rows changed $(basename "$f")"; }; done
[ "$same" = 1 ] && _ok

t "G2: a gap row with a cost, state, mode or field count the format does not have"
bad_rows gapcost "$(printf '%s\n%s\n' "$ROWS" "$(row gap evidence-quality test-effectiveness enforce below cheap 1 0.00)")" "gap cost 'cheap'"
bad_rows gapstate "$(printf '%s\n%s\n' "$ROWS" "$(row gap evidence-quality test-effectiveness enforce met fix 1 0.00)")" "gap state 'met'"
bad_rows gapmode "$(printf '%s\n%s\n' "$ROWS" "$(row gap evidence-quality test-effectiveness watch below fix 1 0.00)")" "gap mode 'watch'"
bad_rows gapfields "$(printf '%s\n%s\n' "$ROWS" "$(row gap evidence-quality test-effectiveness enforce below fix 1)")" "a gap row has 8 fields"
bad_rows gapdist "$(printf '%s\n%s\n' "$ROWS" "$(row gap evidence-quality test-effectiveness enforce below fix 1 0.5)")" "distance '0.5'"

# --- usage ---------------------------------------------------------------------------------
t "U1: no rows argument is a usage error (exit 2)"
run_cmd bash "$SVG"
expect_exit 2
expect_out "usage"

t "U2: a rows file that does not exist is an error (exit 2)"
run_cmd bash "$SVG" "$TEST_TMP/nope.tsv"
expect_exit 2
expect_out "nope.tsv"

t "U3: there is no override flag"
run_cmd bash "$SVG" - --force
expect_exit 2
expect_out "no override"

t "U4: without --out, the pictures go to .sparkle/.local/profile/ under the current folder"
w="$TEST_TMP/proj"; mkdir -p "$w"
OUTPUT=$(cd "$w" && printf '%s\n' "$ROWS" | bash "$SVG" - 2>&1); STATUS=$?
if [ "$STATUS" = 0 ] && [ -f "$w/.sparkle/.local/profile/radar.svg" ] && [ -f "$w/.sparkle/.local/profile/family-stays-up.svg" ]; then _ok
else _no "not written to the default folder (exit $STATUS)" "$OUTPUT"; fi

# --- the real rows -------------------------------------------------------------------------
t "I1: the real scripts/quality-profile.sh --rows draw, byte-identically, nine spokes"
r=$(mk_repo real)
git -C "$r" branch -q dev
OUTPUT=$(cd "$r" && bash "$QP" --ref dev --rows | bash "$SVG" - --out out1 2>&1); STATUS=$?
expect_exit 0
OUTPUT=$(cd "$r" && bash "$QP" --ref dev --rows | bash "$SVG" - --out out2 2>&1)
if cmp -s "$r/out1/radar.svg" "$r/out2/radar.svg" && [ "$(grep -c 'class="spoke spoke-' "$r/out1/radar.svg")" = 9 ] \
   && [ "$(find "$r/out1" -name 'family-*.svg' | wc -l | tr -d ' ')" = 9 ]; then _ok
else _no "real rows did not draw nine spokes byte-identically" "$(ls "$r/out1" 2>&1)"; fi
