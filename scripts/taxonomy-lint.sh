#!/usr/bin/env bash
# Deterministic taxonomy lint for a Sparkle task file — rules T-001..T-008,
# previously executed by an agent reading context/taxonomy-linter.md and
# self-reporting what it found.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Same contract
# as scripts/commit-guard.sh, scripts/pr-body-guard.sh and
# scripts/critique-paste-guard.sh.
#
# Usage:
#   taxonomy-lint.sh <task-file>
#     <task-file>   .sparkle/tasks/<slug>.md, or any file to check
#
# There is deliberately NO override/skip flag: a gate the caller can
# self-waive is not a gate.
#
# Exit 0 = PASS or PASS WITH WARNINGS (warnings never block — see the severity
#          table in context/taxonomy-linter.md)
#      1 = FAIL, one or more ERROR-severity violations
#      2 = usage/error
#
# Allow-lists come from context/canonical-taxonomy.md at run time via
# lib/taxonomy-sets.sh, shared with critique-paste-guard.sh — so the gate and
# the paste scan cannot disagree about what "canonical" means.
#
# WHAT STAYS WITH THE MODEL, on purpose: nothing in the pass/fail decision. The
# `Hint:` field is a lookup from the taxonomy's own forbidden-pattern tables
# where one exists; where none does, it names the allow-list and a model may
# phrase a better suggestion on top. That is the "model proposes, script
# verifies" tier (context/model-selection-strategy.md), and it is advisory text
# hanging off a verdict this script has already reached.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
TAXONOMY="${TAXONOMY:-$SCRIPT_DIR/../context/canonical-taxonomy.md}"

die() { printf 'taxonomy-lint: %s\n' "$1" >&2; exit 2; }

FILE="${1:-}"
case "$FILE" in
  -*) die "unknown flag '$FILE' — this gate has no override flags" ;;
  "") die "usage: taxonomy-lint.sh <task-file>" ;;
esac
[ $# -le 1 ] || die "too many arguments (got $#, expected 1)"
[ -f "$FILE" ] || die "file not found: $FILE"

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load "$TAXONOMY" "taxonomy-lint" || exit 2

# --- helpers -----------------------------------------------------------------

trim_ws() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# applicability_hint <token> <feature-type> <n> — names the AC prefixes actually
# legal in this Work Item Type, derived from the allow-list and the applicability
# map rather than a fixed suggestion. A prefix added to the taxonomy shows up in
# the hint on the next run with nothing to edit here.
applicability_hint() {
  local tok="$1" ft="$2" n="$3" p legal out=""
  for p in "${AC_PREFIXES[@]}"; do
    legal="${APPLICABILITY[$p]:-}"
    if [ -z "$legal" ] || [[ "$legal" == *"$ft"* ]]; then
      out="${out:+$out, }$p"
    fi
  done
  printf 'Replace %s with one legal in a %s task (numbered -%s): %s' "$tok" "$ft" "$n" "$out"
}

# Violations are collected as TAB-separated records and sorted by line at the
# end, so the report reads top-to-bottom down the file rather than in rule
# order — a human fixing them works down the file once.
violations=()
errors=0
warnings=0

add() {  # add <line> <severity> <rule> <found> <expected> <hint>
  violations+=("$1"$'\t'"$2"$'\t'"$3"$'\t'"$4"$'\t'"$5"$'\t'"$6")
  case "$2" in
    ERROR)   errors=$((errors + 1)) ;;
    WARNING) warnings=$((warnings + 1)) ;;
  esac
}

mapfile -t LINES < "$FILE"

# --- pass 1: file-level facts -------------------------------------------------
#
# Work Item Type decides whether T-005 and T-008 apply at all, and the current
# "## " section decides whether a "### " heading is judged by T-006 or T-007.
# Both are needed before any rule can fire, so they are gathered first.

IS_NFR=0
FT_LINE=0
FT_CANON=""   # "" when the file declares no recognisable Work Item Type
declare -a SECTION_OF
section=""

for ((i = 0; i < ${#LINES[@]}; i++)); do
  line="${LINES[i]}"
  if [[ "$line" == '## '* ]]; then
    section="$(trim_ws "${line#\#\# }")"
  fi
  SECTION_OF[i]="$section"

  if [[ "$line" =~ ^(\*\*Work[[:space:]]Item[[:space:]]Type\*\*|Work[[:space:]]Item[[:space:]]Type):(.*)$ ]]; then
    ft_val="$(trim_ws "${BASH_REMATCH[2]}")"
    [ "$FT_LINE" -eq 0 ] && FT_LINE=$((i + 1))

    # Prefix match, not equality: "NFR Infrastructure (analytical deliverable)"
    # is a T-002 violation, but it is still an NFR task, and the author should
    # see T-005 and T-008 in the SAME run rather than discovering them one
    # rerun later after fixing the parenthetical.
    [[ "$ft_val" == "NFR Infrastructure"* ]] && { IS_NFR=1; FT_CANON="NFR Infrastructure"; }
    [[ "$ft_val" == "End-User Feature"* ]] && FT_CANON="End-User Feature"

    # --- T-002: Work Item Type must be a canonical value (ERROR) ---------------
    if ! taxonomy_in_list "$ft_val" WORK_ITEM_TYPES; then
      add "$((i + 1))" ERROR T-002 "$ft_val" \
        "$(taxonomy_join_or WORK_ITEM_TYPES)" \
        "Move any sub-classification to a *Note:* line below the field."
    fi
  fi
done

# --- pass 2: line rules -------------------------------------------------------

declare -a AC_BLOCK_START   # line indices of "#### AC-*" headings, for T-003/T-004

for ((i = 0; i < ${#LINES[@]}; i++)); do
  line="${LINES[i]}"
  lineno=$((i + 1))

  # An AC declaration is a "#### AC-X-1:" heading (what agents/spec-writer-agent.md
  # emits) or a "- AC-X-1:" list item (the hand-written shorthand). Both are
  # anchored at line start so a prose reference to AC-VERIFY-3 mid-sentence is
  # not mistaken for a declaration — flagging explanatory prose is how a gate
  # earns a reputation for false positives and gets routed around.
  if [[ "$line" =~ ^(####[[:space:]]+|[-*][[:space:]]+)?AC-([A-Z0-9]+)-([0-9]+): ]]; then
    prefix="AC-${BASH_REMATCH[2]}"
    acnum="${BASH_REMATCH[3]}"
    token="${prefix}-${acnum}"

    [[ "$line" == '#### AC-'* ]] && AC_BLOCK_START+=("$i")

    # --- T-001: AC prefix must be in the canonical allow-list (ERROR) --------
    if ! taxonomy_in_list "$prefix" AC_PREFIXES; then
      hint="${AC_HINTS[$prefix]:-}"
      if [ -n "$hint" ]; then
        hint="Use ${hint}"
      else
        hint="No mapping is recorded for ${prefix}; pick the closest canonical prefix."
      fi
      add "$lineno" ERROR T-001 "$token" \
        "One of: $(taxonomy_join AC_PREFIXES)" "$hint"
    fi

    # --- T-008: an AC prefix must be legal in this Work Item Type (ERROR) ------
    #
    # Read from taxonomy://APPLICABILITY rather than hardcoding AC-ENTRY/AC-HAPPY,
    # which is what this rule did until the applicability data existed. Two
    # consequences: a new End-User-only prefix is covered without touching this
    # script, and the reverse direction — AC-VERIFY in an End-User feature — is
    # caught, which the hardcoded pair never looked for.
    legal_in="${APPLICABILITY[$prefix]:-}"
    if [ -n "$FT_CANON" ] && [ -n "$legal_in" ] && [[ "$legal_in" != *"$FT_CANON"* ]]; then
      add "$lineno" ERROR T-008 "$token ($FT_CANON task)" \
        "$prefix is legal only in: $legal_in" \
        "$(applicability_hint "$prefix" "$FT_CANON" "$acnum")"
    fi
  fi

  # --- T-009: canonical top-level sections (WARNING) -------------------------
  #
  # The "## " level went unchecked until TASK_SECTIONS was declared, because the
  # sections a task file legitimately carries — Task Description, Implementation
  # Roadmap, Trust Ledger — were in no allow-list, and a rule with no set
  # to check against fires on every file ever written. Declaring the set is what
  # made the rule possible; it is not a rule that was overlooked.
  if [[ "$line" == '## '* ]]; then
    section_name="$(trim_ws "${line#\#\# }")"
    if ! taxonomy_in_list "$section_name" TASK_SECTIONS; then
      if [ "$section_name" = "Execution State" ]; then
        hint="Deleted by ROADMAP.md Phase 7 — a task file records no position; git does (scripts/scout-ready.sh). Guard & Recovery Log is the part of it that was not position."
      elif [ "$section_name" = "Workflow Provenance" ] || [ "$section_name" = "Research State" ]; then
        hint="Removed by ROADMAP.md Phase 97; safe to delete."
      else
        hint="Use an existing section, or add the new one to taxonomy://TASK_SECTIONS first."
      fi
      add "$lineno" WARNING T-009 "## $section_name" \
        "One of: $(taxonomy_join TASK_SECTIONS)" "$hint"
    fi
  fi

  # --- T-006 / T-007: canonical sub-headers (WARNING) ------------------------
  #
  # Scoped to "### " inside "## Specification" / "## Test Strategy".
  if [[ "$line" == '### '* ]]; then
    heading="$(trim_ws "${line#\#\#\# }")"
    case "${SECTION_OF[i]}" in
      Specification)
        if ! taxonomy_in_list "$heading" SPEC_HEADERS; then
          hint="${HEADER_HINTS[$heading]:-}"
          [ -n "$hint" ] && hint="Rename to '${hint}'." \
                         || hint="Use the closest canonical sub-header, or move the content into one."
          add "$lineno" WARNING T-006 "### $heading" \
            "One of: $(taxonomy_join SPEC_HEADERS)" "$hint"
        else
          # --- T-010: a canonical sub-header in the wrong Work Item Type -------
          #
          # T-008's logic for headings. An NFR task has a Verification Method
          # where an End-User feature has an Invocation Method; carrying the
          # other one means the spec describes something the task does not have.
          # WARNING, not ERROR, because headings are soft throughout the linter
          # — a misplaced heading misleads a reader, it does not misdirect a test.
          legal_in="${APPLICABILITY[$heading]:-}"
          if [ -n "$FT_CANON" ] && [ -n "$legal_in" ] && [[ "$legal_in" != *"$FT_CANON"* ]]; then
            add "$lineno" WARNING T-010 "### $heading ($FT_CANON task)" \
              "$heading is legal only in: $legal_in" \
              "Delete this block — it belongs to the other Work Item Type."
          fi
        fi
        ;;
      "Test Strategy")
        if ! taxonomy_in_list "$heading" TEST_HEADERS; then
          hint="${HEADER_HINTS[$heading]:-}"
          [ -n "$hint" ] && hint="Rename to '${hint}'." \
                         || hint="Use the closest canonical sub-header, or move the content into one."
          add "$lineno" WARNING T-007 "### $heading" \
            "One of: $(taxonomy_join TEST_HEADERS)" "$hint"
        fi
        ;;
    esac
  fi
done

# --- pass 3: AC block rules (T-003, T-004) ------------------------------------
#
# A block runs from its "#### AC-*" heading to the next heading at "####" or
# shallower, or end of file. Only the heading form delimits a block; a
# "- AC-X-1:" list item has no body to check, so T-003/T-004 cannot apply to it
# and do not pretend to.

for start in ${AC_BLOCK_START[@]+"${AC_BLOCK_START[@]}"}; do
  ac_line=$((start + 1))
  end=${#LINES[@]}
  for ((j = start + 1; j < ${#LINES[@]}; j++)); do
    if [[ "${LINES[j]}" == '#### '* || "${LINES[j]}" == '### '* || "${LINES[j]}" == '## '* ]]; then
      end=$j
      break
    fi
  done

  prio_line=0
  prio_val=""
  has_given=0
  has_when=0
  has_then=0

  for ((j = start + 1; j < end; j++)); do
    body="${LINES[j]}"
    if [ "$prio_line" -eq 0 ] && [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Priority\*\*:(.*)$ ]]; then
      prio_line=$((j + 1))
      prio_val="$(trim_ws "${BASH_REMATCH[1]}")"
    fi
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*Given\*\*|Given)([[:space:]]|$) ]] && has_given=1
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*When\*\*|When)([[:space:]]|$) ]]   && has_when=1
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*Then\*\*|Then)([[:space:]]|$) ]]   && has_then=1
  done

  # --- T-003: every AC block must contain a valid Priority (ERROR) -----------
  if [ "$prio_line" -eq 0 ]; then
    add "$ac_line" ERROR T-003 "(no **Priority** field)" \
      "**Priority**: $(taxonomy_join AC_PRIORITIES | sed 's/, / | /g')" \
      "Add **Priority**: MUST immediately after the AC header."
  elif ! taxonomy_in_list "$prio_val" AC_PRIORITIES; then
    add "$prio_line" ERROR T-003 "**Priority**: $prio_val" \
      "$(taxonomy_join AC_PRIORITIES | sed 's/, / | /g')" \
      "Correct the priority value."
  fi

  # --- T-004: every AC block must contain Given / When / Then (WARNING) ------
  missing=""
  [ "$has_given" -eq 0 ] && missing="${missing:+$missing | }Given"
  [ "$has_when"  -eq 0 ] && missing="${missing:+$missing | }When"
  [ "$has_then"  -eq 0 ] && missing="${missing:+$missing | }Then"
  if [ -n "$missing" ]; then
    add "$ac_line" WARNING T-004 "(missing: $missing)" \
      "All three: Given / When / Then" \
      "Expand the AC body with concrete Given/When/Then clauses."
  fi
done

# --- pass 4: T-005, NFR tasks need a complete Verification Method (ERROR) -----

if [ "$IS_NFR" -eq 1 ]; then
  vm_line=0
  for ((i = 0; i < ${#LINES[@]}; i++)); do
    if [[ "${LINES[i]}" == '### '* ]] && [ "$(trim_ws "${LINES[i]#\#\#\# }")" = "Verification Method" ]; then
      vm_line=$((i + 1))
      vm_start=$i
      break
    fi
  done

  if [ "$vm_line" -eq 0 ]; then
    add "${FT_LINE:-1}" ERROR T-005 "(no ### Verification Method section)" \
      "### Verification Method with all ${#VERIFICATION_FIELDS[@]} fields" \
      "Add ### Verification Method after ## Specification."
  else
    vm_end=${#LINES[@]}
    for ((j = vm_start + 1; j < ${#LINES[@]}; j++)); do
      if [[ "${LINES[j]}" == '### '* || "${LINES[j]}" == '## '* ]]; then
        vm_end=$j
        break
      fi
    done
    for field in "${VERIFICATION_FIELDS[@]}"; do
      found=0
      for ((j = vm_start + 1; j < vm_end; j++)); do
        if [[ "${LINES[j]}" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*"$field"\*\*: ]]; then
          found=1
          break
        fi
      done
      [ "$found" -eq 0 ] && add "$vm_line" ERROR T-005 "(missing field: $field)" \
        "All ${#VERIFICATION_FIELDS[@]}: $(taxonomy_join VERIFICATION_FIELDS)" \
        "Add the missing field to ### Verification Method."
    done
  fi
fi

# --- report -------------------------------------------------------------------

slug=$(sed -nE 's/\r$//; s/^slug:[[:space:]]*(.+)$/\1/p' "$FILE" | head -1)
[ -z "$slug" ] && { slug=$(basename "$FILE"); slug="${slug%.md}"; }

total=$((errors + warnings))
if [ "$total" -eq 0 ]; then
  echo "TAXONOMY LINT CLEAN"
else
  echo "TAXONOMY LINT VIOLATIONS FOUND: $total"
fi
echo "Task: $slug"
echo "File: $FILE"

if [ "$total" -gt 0 ]; then
  echo
  echo "Violations:"
  n=0
  while IFS=$'\t' read -r vline vsev vrule vfound vexpected vhint; do
    [ -z "$vline" ] && continue
    n=$((n + 1))
    printf '  %d. Line %s | %s | %s\n' "$n" "$vline" "$vsev" "$vrule"
    printf '     Found:    %s\n' "$vfound"
    printf '     Expected: %s\n' "$vexpected"
    printf '     Hint:     %s\n' "$vhint"
    echo
  done < <(printf '%s\n' "${violations[@]}" | sort -t$'\t' -k1,1n -k3,3)
fi

echo "Summary:"
printf '  Errors (hard):   %d\n' "$errors"
printf '  Warnings (soft): %d\n' "$warnings"
echo

if [ "$errors" -gt 0 ]; then
  echo "RESULT: FAIL — task file has taxonomy errors that must be fixed before proceeding."
  echo "        Fix all ERRORs and re-run the linter."
  exit 1
fi
if [ "$warnings" -gt 0 ]; then
  echo "RESULT: PASS WITH WARNINGS — no hard errors; review warnings before /sparkle:build."
  exit 0
fi
echo "RESULT: PASS — task file is taxonomy-clean."
exit 0
