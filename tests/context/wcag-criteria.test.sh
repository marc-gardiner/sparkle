#!/usr/bin/env bash
# Tests for context/wcag-criteria.md (ROADMAP.md Phase 87, Wave 1b) -- the table the E2E
# synthesizer reads to turn an axe-core tag such as `wcag143` into "1.4.3 Contrast (Minimum), AA".
#
# The table is checked against the vendored axe-core itself, not against a copy of it: every
# success-criterion tag the bundled axe can emit must have exactly one row, and the level axe
# gives each rule must agree with the levels the table gives its criteria. Refreshing
# vendor/axe.min.js without updating the table turns this red. The titles and levels were taken
# from the W3C Recommendation (https://www.w3.org/TR/WCAG22/); no offline test can re-check the
# titles, only their shape.
#
# The last cases check the wiring: the runner carries axe's tags, the synthesizer reads this
# table, and the report template has a line to put the answer in.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TABLE="$REPO_ROOT/context/wcag-criteria.md"
AXE="$REPO_ROOT/vendor/axe.min.js"

# Each source is read once, into arrays: a fork per tag is slow under Git Bash.
# Rows: `| `wcag143` | 1.4.3 | Contrast (Minimum) | AA |` -> "wcag143<TAB>1.4.3<TAB>Contrast (Minimum)<TAB>AA"
ROWS=()
if [ -f "$TABLE" ]; then
  mapfile -t ROWS < <(awk -F'|' '/^\| *`wcag[0-9]+` *\|/ {
    for (i = 2; i <= 5; i++) { gsub(/^ +| +$/, "", $i); gsub(/`/, "", $i) }
    print $2 "\t" $3 "\t" $4 "\t" $5
  }' "$TABLE")
fi
declare -A ROW_COUNT=() ROW_LEVEL=()
for r in "${ROWS[@]}"; do
  IFS=$'\t' read -r tag _ _ lvl <<< "$r"
  ROW_COUNT[$tag]=$(( ${ROW_COUNT[$tag]:-0} + 1 ))
  ROW_LEVEL[$tag]=$lvl
done

# AXE_RULES: one entry per axe rule, its tags comma-separated. AXE_SC: each criterion tag once.
mapfile -t AXE_RULES < <(grep -oE 'tags:\[[^]]*\]' "$AXE" | sed -E 's/^tags:\[//; s/\]$//; s/"//g')
mapfile -t AXE_SC < <(grep -oE '"wcag[0-9]{3,4}"' "$AXE" | tr -d '"' | sort -u)
declare -A IN_AXE=()
for tag in "${AXE_SC[@]}"; do IN_AXE[$tag]=1; done

declare -A LEVEL_OF_TAG=([wcag2a]=A [wcag21a]=A [wcag2aa]=AA [wcag21aa]=AA [wcag22aa]=AA
                         [wcag2aaa]=AAA [wcag2a-obsolete]=removed)
declare -A RANK=([A]=1 [AA]=2 [AAA]=3 [removed]=9)

t "the vendored axe-core parses into rules and success-criterion tags (no vacuous pass)"
  [ "${#AXE_RULES[@]}" -ge 90 ] && [ "${#AXE_SC[@]}" -ge 25 ] && STATUS=0 || STATUS=1
  OUTPUT="rules=${#AXE_RULES[@]} sc_tags=${#AXE_SC[@]}"
  expect_exit 0

t "the table exists and has rows"
  [ "${#ROWS[@]}" -ge 25 ] && STATUS=0 || STATUS=1
  OUTPUT="table=$TABLE rows=${#ROWS[@]}"
  expect_exit 0

t "every success-criterion tag axe can emit has exactly one row"
  missing=""
  for tag in "${AXE_SC[@]}"; do
    [ "${ROW_COUNT[$tag]:-0}" = 1 ] || missing="$missing $tag(rows=${ROW_COUNT[$tag]:-0})"
  done
  [ -z "$missing" ] && STATUS=0 || STATUS=1
  OUTPUT="missing or repeated:$missing"
  expect_exit 0

t "every row is a tag the vendored axe uses (no row the scanner cannot produce)"
  extra=""
  for tag in "${!ROW_COUNT[@]}"; do [ -n "${IN_AXE[$tag]:-}" ] || extra="$extra $tag"; done
  [ -z "$extra" ] && STATUS=0 || STATUS=1
  OUTPUT="not in axe:$extra"
  expect_exit 0

t "each row's tag is its criterion number with the dots removed (wcag1412 is 1.4.12)"
  bad=""
  for r in "${ROWS[@]}"; do
    IFS=$'\t' read -r tag sc title _ <<< "$r"
    [[ "$sc" =~ ^[1-4]\.[1-9]\.[0-9]{1,2}$ ]] || { bad="$bad $tag:$sc"; continue; }
    [ "wcag${sc//./}" = "$tag" ] || bad="$bad $tag:$sc"
    [ -n "$title" ] || bad="$bad $tag:no-title"
  done
  [ -z "$bad" ] && STATUS=0 || STATUS=1
  OUTPUT="bad:$bad"
  expect_exit 0

t "each row's level is A, AA, AAA or removed"
  bad=""
  for tag in "${!ROW_LEVEL[@]}"; do
    [ -n "${RANK[${ROW_LEVEL[$tag]:-none}]:-}" ] || bad="$bad $tag:${ROW_LEVEL[$tag]}"
  done
  [ -z "$bad" ] && STATUS=0 || STATUS=1
  OUTPUT="bad:$bad"
  expect_exit 0

t "each axe rule's level tag equals the lowest level the table gives its criteria"
  # scrollable-region-focusable is tagged wcag2a with 2.1.1 (A) and 2.1.3 (AAA): the rule's
  # level is its most-required criterion's. A rule tagged wcag2a-obsolete covers 4.1.1 only.
  bad=""
  for line in "${AXE_RULES[@]}"; do
    IFS=',' read -ra tags <<< "$line"
    rule_level="" ; low="" ; scs=""
    for tg in "${tags[@]}"; do
      [ -n "${LEVEL_OF_TAG[$tg]:-}" ] && rule_level=${LEVEL_OF_TAG[$tg]}
      if [[ "$tg" =~ ^wcag[0-9]{3,4}$ ]]; then
        scs="$scs $tg"
        lv=${ROW_LEVEL[$tg]:-none}
        if [ -z "$low" ] || [ "${RANK[$lv]:-0}" -lt "${RANK[$low]:-0}" ]; then low=$lv; fi
      fi
    done
    [ -z "$scs" ] && continue                      # best-practice / experimental-only rule
    [ "$rule_level" = "$low" ] || bad="$bad [$scs: axe=$rule_level table=$low]"
  done
  [ -z "$bad" ] && STATUS=0 || STATUS=1
  OUTPUT="disagree:$bad"
  expect_exit 0

t "the table pins WCAG 2.2 AA and links the W3C Recommendation"
  run_cmd cat "$TABLE"
  expect_out "**Target: WCAG 2.2 AA**"
  expect_out "(https://www.w3.org/TR/WCAG22/)"
  expect_out "**Scanner: axe-core 4.10.2**"

t "the runner carries axe's tags on each accessibility finding"
  run_cmd cat "$REPO_ROOT/agents/e2e-runner-agent.md"
  expect_out '"axe_tags"'

# axe ships target-size (2.5.8, its only WCAG 2.2 AA rule) switched off. Without this
# option the report claims a 2.2 AA target that one of its criteria is never checked for.
t "the runner turns on target-size, which axe ships switched off"
  run_cmd cat "$REPO_ROOT/agents/e2e-runner-agent.md"
  expect_out "'target-size': { enabled: true }"

t "the synthesizer reads this table to name the criterion"
  run_cmd cat "$REPO_ROOT/agents/e2e-synthesizer-agent.md"
  expect_out 'context/wcag-criteria.md'
  expect_out 'axe_tags'

t "the report template names the target and has a WCAG line per finding"
  run_cmd cat "$REPO_ROOT/templates/e2e-report-template.md"
  expect_out "**Accessibility target**: WCAG 2.2 AA"
  expect_out "- **WCAG**:"
