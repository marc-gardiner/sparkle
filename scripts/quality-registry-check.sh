#!/usr/bin/env bash
# The gate on the quality registry, context/quality-registry.yaml (ROADMAP.md Phase 87, Wave 2
# item 2). The same class of check as scripts/reference-guard.sh: a claim the plugin makes
# about itself, held to what is really on disk.
#
# The registry lists every quality dimension: the question it asks, the files that check it,
# and what an unmodified project gets. Later items read it (the project's topology, the
# evidence lines, the generated CI), so an entry naming a checker that is gone, or two entries
# fighting over one id or one checker, would quietly turn into a wrong verdict there. The
# closed sets come from taxonomy://QUALITY_DIMENSIONS in context/canonical-taxonomy.md, read at
# run time through scripts/lib/taxonomy-sets.sh, so they are never restated here.
#
# Usage: quality-registry-check.sh [plugin-root]
#   plugin-root  the directory holding context/quality-registry.yaml and
#                context/canonical-taxonomy.md (default: the root this script ships in).
#                Checker paths are resolved against it.
#
# ERROR checks (any one fails the gate):
#   Q1 shape    the file has a `dimensions:` list, and every line in it is `  - key: value`
#               or `    key: value`
#   Q2 fields   every entry has every field in REGISTRY FIELDS, no field outside REGISTRY
#               FIELDS and OPTIONAL FIELDS, and no field twice
#   Q3 id       every id is in the closed set, appears once, and every id in the closed set
#               has an entry
#   Q4 family   the family is in the closed set and is the one the id sits under
#   Q5 values   applies_when, evidence, default_mode, cadence, unit and direction are in their
#               closed sets; applies_when and checker are inline [lists], applies_when is not
#               empty and `always` stands alone in it; unit, threshold and direction are set
#               together or not at all; asks is not empty; default_standard is a named
#               standard or `none — <reason>`; fallback is true or false
#   Q6 checker  every checker path exists under the plugin root
#   Q7 shared   no checker path is listed by two dimensions
#   Q8 fallback at most one entry claims `fallback: true`
#   Q9 enforce  a dimension enforced by default names at least one checker
#   Q10 stale   the `stale_after:` block names how old a scheduled reading may be, once each for
#               nightly and weekly (`<n> days`) and release (`<n> releases`), n a whole number
#               from 1, and nothing else (scripts/lib/readings.sh reads it for the profile;
#               docs/quality-programme-design.md § Scheduled readings get a home)
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL, 2 = usage/error.

set -uo pipefail

die() { printf 'quality-registry-check: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    -*) die "unknown flag '$1' — this gate takes one argument, the plugin root, and has no override flags" ;;
    *) [ -z "$ROOT" ] || die "one plugin root only (got '$ROOT' and '$1')"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || ROOT="$SCRIPT_DIR/.."
[ -d "$ROOT" ] || die "not a directory: $ROOT"
REGISTRY="$ROOT/context/quality-registry.yaml"
TAXONOMY="$ROOT/context/canonical-taxonomy.md"
[ -f "$REGISTRY" ] || die "registry not found: $REGISTRY"

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load_quality "$TAXONOMY" "quality-registry-check" || exit 2

# --- parse ------------------------------------------------------------------

declare -A VAL LINE_OF KEYS
FAILS=()
fail() { FAILS+=("$1"); }
N=0
NOLIST=0

while IFS=$'\t' read -r kind a b c d; do
  case "$kind" in
    NOLIST) NOLIST=1 ;;
    BAD) fail "Q1 shape     line $a: cannot read '$b' (expected '  - key: value' or '    key: value')" ;;
    F)
      [ "$a" -gt "$N" ] && N="$a"
      if [ -n "${LINE_OF[$a:$c]+x}" ]; then
        fail "Q2 fields    entry $a: '$c' appears twice (lines ${LINE_OF[$a:$c]} and $b)"
      else
        VAL[$a:$c]="$d"; LINE_OF[$a:$c]="$b"; KEYS[$a]="${KEYS[$a]:-} $c"
      fi ;;
  esac
done < <(awk -f "$SCRIPT_DIR/lib/quality-registry-parse.awk" "$REGISTRY")

if [ "$NOLIST" = 1 ] || [ "$N" -eq 0 ]; then
  fail "Q1 shape     no 'dimensions:' list with entries in $REGISTRY"
fi

# split_list <inline-list> — fills ITEMS with the list's items, trimmed; empty for []. Returns 1
# when the value is not an inline list at all. Pure bash on purpose: one subprocess per entry
# made a run take over a minute under Git Bash on Windows.
split_list() {
  local v="$1" p parts
  ITEMS=()
  [[ "$v" == \[*\] ]] || return 1
  v="${v#[}"; v="${v%]}"
  IFS=',' read -ra parts <<< "$v"
  for p in "${parts[@]}"; do
    p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"
    [ -n "$p" ] && ITEMS+=("$p")
  done
  return 0
}

# in_set <value> <field> <SET> — Q5 for a single-valued field.
in_set() {
  local who="$1" field="$2" set="$3" v="${VAL[$i:$2]:-}"
  taxonomy_in_list "$v" "$set" \
    || fail "Q5 values    $who: unknown $field '$v' — expected one of: $(taxonomy_join "$set")"
}

declare -A ID_AT OWNER
FALLBACKS=()

for ((i = 1; i <= N; i++)); do
  id="${VAL[$i:id]:-}"
  who="${id:-entry $i}"

  # Q2: fields
  for f in "${QUALITY_FIELDS[@]}"; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || fail "Q2 fields    $who: no $f"
  done
  for f in ${KEYS[$i]:-}; do
    taxonomy_in_list "$f" QUALITY_FIELDS || taxonomy_in_list "$f" QUALITY_OPTIONAL_FIELDS \
      || fail "Q2 fields    $who: unknown field '$f' (line ${LINE_OF[$i:$f]}) — expected one of: $(taxonomy_join QUALITY_FIELDS), $(taxonomy_join QUALITY_OPTIONAL_FIELDS)"
  done

  # Q3: id
  if [ -n "$id" ]; then
    if ! taxonomy_in_list "$id" QUALITY_IDS; then
      fail "Q3 id        unknown id '$id' (line ${LINE_OF[$i:id]}) — the ids are taxonomy://QUALITY_DIMENSIONS"
    elif [ -n "${ID_AT[$id]+x}" ]; then
      fail "Q3 id        $id appears twice (lines ${ID_AT[$id]} and ${LINE_OF[$i:id]})"
    fi
    [ -n "${ID_AT[$id]+x}" ] || ID_AT[$id]="${LINE_OF[$i:id]}"
  fi

  # Q4: family
  fam="${VAL[$i:family]:-}"
  if [ -n "${LINE_OF[$i:family]+x}" ]; then
    if ! taxonomy_in_list "$fam" QUALITY_FAMILIES; then
      fail "Q4 family    $who: unknown family '$fam' — expected one of: $(taxonomy_join QUALITY_FAMILIES)"
    elif [ -n "${QUALITY_FAMILY_OF[$id]+x}" ] && [ "${QUALITY_FAMILY_OF[$id]}" != "$fam" ]; then
      fail "Q4 family    $id sits under ${QUALITY_FAMILY_OF[$id]}, not $fam"
    fi
  fi

  # Q5: values
  [ -n "${LINE_OF[$i:evidence]+x}" ] && in_set "$who" evidence QUALITY_EVIDENCE
  [ -n "${LINE_OF[$i:default_mode]+x}" ] && in_set "$who" default_mode QUALITY_MODES
  [ -n "${LINE_OF[$i:cadence]+x}" ] && in_set "$who" cadence QUALITY_CADENCES
  [ -n "${LINE_OF[$i:asks]+x}" ] && [ -z "${VAL[$i:asks]}" ] \
    && fail "Q5 values    $who: asks is empty — write the one-line question the dimension answers"

  if [ -n "${LINE_OF[$i:applies_when]+x}" ]; then
    if split_list "${VAL[$i:applies_when]}"; then
      [ "${#ITEMS[@]}" -gt 0 ] || fail "Q5 values    $who: applies_when is empty — name a surface, or [always]"
      for s in "${ITEMS[@]}"; do
        taxonomy_in_list "$s" QUALITY_SURFACES \
          || fail "Q5 values    $who: unknown applies_when '$s' — expected one of: $(taxonomy_join QUALITY_SURFACES)"
      done
      if [ "${#ITEMS[@]}" -gt 1 ] && taxonomy_in_list always ITEMS; then
        fail "Q5 values    $who: applies_when ${VAL[$i:applies_when]} — always stands alone"
      fi
    else
      fail "Q5 values    $who: applies_when '${VAL[$i:applies_when]}' is not an inline [list]"
    fi
  fi

  unit="${VAL[$i:unit]:-}" thr="${VAL[$i:threshold]:-}" dir="${VAL[$i:direction]:-}"
  set_count=0
  for v in "$unit" "$thr" "$dir"; do [ -n "$v" ] && set_count=$((set_count + 1)); done
  if [ "$set_count" -ne 0 ] && [ "$set_count" -ne 3 ]; then
    fail "Q5 values    $who: unit, threshold and direction are set together or not at all (unit '$unit', threshold '$thr', direction '$dir')"
  fi
  [ -n "$unit" ] && in_set "$who" unit QUALITY_UNITS
  [ -n "$dir" ] && in_set "$who" direction QUALITY_DIRECTIONS

  if [ -n "${LINE_OF[$i:default_standard]+x}" ]; then
    std="${VAL[$i:default_standard]}"
    if [ -z "$std" ]; then
      fail "Q5 values    $who: default_standard is empty — name a pinned standard, or write 'none — <reason>'"
    elif [[ "$std" == none* ]] && ! [[ "$std" =~ ^none\ —\ .*[^[:space:]] ]]; then
      fail "Q5 values    $who: default_standard '$std' — write it as 'none — <reason>'"
    fi
  fi

  if [ -n "${LINE_OF[$i:fallback]+x}" ]; then
    case "${VAL[$i:fallback]}" in
      true) FALLBACKS+=("$who") ;;
      false) ;;
      *) fail "Q5 values    $who: fallback '${VAL[$i:fallback]}' — it is true or false" ;;
    esac
  fi

  # Q6, Q7, Q9: checker
  if [ -n "${LINE_OF[$i:checker]+x}" ]; then
    if split_list "${VAL[$i:checker]}"; then
      for p in "${ITEMS[@]}"; do
        [ -f "$ROOT/$p" ] || fail "Q6 checker   $who: $p does not exist"
        if [ -n "${OWNER[$p]+x}" ] && [ "${OWNER[$p]}" != "$who" ]; then
          fail "Q7 shared    $p is a checker of both ${OWNER[$p]} and $who — a checker belongs to one dimension"
        fi
        [ -n "${OWNER[$p]+x}" ] || OWNER[$p]="$who"
      done
      if [ "${VAL[$i:default_mode]:-}" = enforce ] && [ "${#ITEMS[@]}" -eq 0 ]; then
        fail "Q9 enforce   $who: default_mode is enforce and checker is [] — nothing would check it"
      fi
    else
      fail "Q5 values    $who: checker '${VAL[$i:checker]}' is not an inline [list]"
    fi
  fi
done

# Q3: every id in the closed set has an entry.
if [ "$N" -gt 0 ]; then
  for id in "${QUALITY_IDS[@]}"; do
    [ -n "${ID_AT[$id]+x}" ] || fail "Q3 id        no entry for $id (taxonomy://QUALITY_DIMENSIONS lists it)"
  done
fi

# Q8: one fallback at most.
if [ "${#FALLBACKS[@]}" -gt 1 ]; then
  fail "Q8 fallback  ${#FALLBACKS[@]} entries claim to be the fallback: ${FALLBACKS[*]} — only one may"
fi

# Q10: how old a scheduled reading may be (docs/quality-programme-design.md § Scheduled readings get a home). Its own block, read by the readings library,
# so the profile and this check read it one way.
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"
declare -A STALE_AT=()
while IFS=$'	' read -r kind a b c; do
  case "$kind" in
    NONE) fail "Q10 stale    no 'stale_after:' block — it says how old a nightly, weekly or release reading may be" ;;
    BAD) fail "Q10 stale    line $a: cannot read '$b' (expected '  <cadence>: <n> days' or '  release: <n> releases')" ;;
    S)
      case "$b" in
        nightly|weekly) unit=days ;;
        release) unit=releases ;;
        *) fail "Q10 stale    line $a: '$b' — only nightly, weekly and release readings are kept on a schedule"; continue ;;
      esac
      if [ -n "${STALE_AT[$b]+x}" ]; then fail "Q10 stale    $b appears twice (lines ${STALE_AT[$b]} and $a)"; continue; fi
      STALE_AT[$b]="$a"
      [[ "$c" =~ ^[1-9][0-9]{0,3}\ $unit$ ]] || fail "Q10 stale    $b: '$c' — write it as '<n> $unit', n a whole number from 1" ;;
  esac
done < <(readings_stale_rows "$REGISTRY")
for cad in nightly weekly release; do
  if [ -z "${STALE_AT[$cad]+x}" ] && [ "${#STALE_AT[@]}" -gt 0 ]; then
    fail "Q10 stale    the stale_after block has no $cad row"
  fi
done

# --- report -----------------------------------------------------------------

if [ "${#FAILS[@]}" -eq 0 ]; then
  printf 'ok    %s dimension(s): ids, families, values and checkers all check\n' "$N"
  printf '\nVERDICT: PASS\n'
  exit 0
fi
for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
exit 1
