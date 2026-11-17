#!/usr/bin/env bash
# Deterministic taxonomy lint for a Sparkle task file — its twelve rules,
# previously executed by an agent reading context/taxonomy-linter.md and
# self-reporting what it found.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Same contract
# as scripts/commit-guard.sh, scripts/pr-body-guard.sh and
# scripts/critique-paste-guard.sh.
#
# Usage:
#   taxonomy-lint.sh [--quality <quality.md>] <task-file>
#     <task-file>   .sparkle/tasks/<slug>.md, or any file to check
#     --quality     the project's quality topology, for verification-method's dimension criteria. Left out:
#                   scripts/quality-topology-check.sh's own default, .sparkle/quality.md in the
#                   current directory, or the registry's defaults when there is none. A path
#                   to read, not a way to skip anything: a named file that is missing exits 2.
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

QUALITY=""
if [ "${1:-}" = --quality ]; then
  [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes the path to a quality.md"
  QUALITY="$2"; shift 2
fi
FILE="${1:-}"
case "$FILE" in
  -*) die "unknown flag '$FILE' — this gate takes --quality <file> and has no override flags" ;;
  "") die "usage: taxonomy-lint.sh [--quality <quality.md>] <task-file>" ;;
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

# vb_is_placeholder <Verified by value> — 0 when it names no checker and gives no reason: a bare
# n/a in any case, or a placeholder (TBD, TODO, TBA, unknown, none, -, ?, ...), once surrounding
# bold, backticks, quotes and a trailing full stop are taken off. `n/a — <reason>` is not one,
# in any case (BUG-155).
VB_PLACEHOLDER_RE='^(n/a[[:space:]]*(—|-|:)?[[:space:]]*|tbd|todo|tba|unknown|none|-+|\?+)$'
vb_is_placeholder() {
  local v
  v=$(printf '%s\n' "${1,,}" | sed -E 's/^[*`"'\''[:space:]]+//; s/[*`"'\''[:space:].]+$//')
  [ -z "$v" ] || [[ "$v" =~ $VB_PLACEHOLDER_RE ]]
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

# rule_order <rule> -- the rule's place in the report: violations on one line print in this
# order, as they did when the rules were numbered, not in the alphabetical order of their names.
rule_order() {
  case "$1" in
    ac-prefix) RULE_ORDER=01 ;;
    work-item-type) RULE_ORDER=02 ;;
    ac-priority) RULE_ORDER=03 ;;
    given-when-then) RULE_ORDER=04 ;;
    verification-method) RULE_ORDER=05 ;;
    spec-headers) RULE_ORDER=06 ;;
    test-strategy-headers) RULE_ORDER=07 ;;
    prefix-for-type) RULE_ORDER=08 ;;
    task-sections) RULE_ORDER=09 ;;
    header-for-type) RULE_ORDER=10 ;;
    task-covers) RULE_ORDER=11 ;;
    ac-covers) RULE_ORDER=12 ;;
    *) RULE_ORDER=99 ;;
  esac
}
add() {  # add <line> <severity> <rule> <found> <expected> <hint>
  rule_order "$3"
  violations+=("$1"$'\t'"$2"$'\t'"$3"$'\t'"$4"$'\t'"$5"$'\t'"$6"$'\t'"$RULE_ORDER")
  case "$2" in
    ERROR)   errors=$((errors + 1)) ;;
    WARNING) warnings=$((warnings + 1)) ;;
  esac
}

mapfile -t LINES < "$FILE"

# --- pass 1: file-level facts -------------------------------------------------
#
# Work Item Type decides whether verification-method and prefix-for-type apply at all, and the current
# "## " section decides whether a "### " heading is judged by spec-headers or test-strategy-headers.
# Both are needed before any rule can fire, so they are gathered first.

IS_NFR=0
SPEC_LINE=0   # line of "## Specification"; 0 when the file has none (a task that drops spec)
FT_LINE=0
FT_CANON=""   # "" when the file declares no recognisable Work Item Type
COVERS_LINE=0 # line of the task's `**Covers**:` in ## Task Description; 0 when it has none
COVERS_VAL=""
HAS_FEATURE=0 # 1 when the frontmatter names a feature (the task came from a Scout graph)
declare -a SECTION_OF
section=""

for ((i = 0; i < ${#LINES[@]}; i++)); do
  line="${LINES[i]}"
  if [[ "$line" == '## '* ]]; then
    section="$(trim_ws "${line#\#\# }")"
    [ "$section" = Specification ] && [ "$SPEC_LINE" -eq 0 ] && SPEC_LINE=$((i + 1))
  fi
  SECTION_OF[i]="$section"

  if [ -z "$section" ] && [[ "$line" =~ ^feature:[[:space:]]*[^[:space:]] ]]; then HAS_FEATURE=1; fi
  if [ "$COVERS_LINE" -eq 0 ] && [ "$section" = "Task Description" ] \
     && [[ "$line" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Covers\*\*:(.*)$ ]]; then
    COVERS_LINE=$((i + 1)); COVERS_VAL="$(trim_ws "${BASH_REMATCH[1]}")"
  fi

  if [[ "$line" =~ ^(\*\*Work[[:space:]]Item[[:space:]]Type\*\*|Work[[:space:]]Item[[:space:]]Type):(.*)$ ]]; then
    ft_val="$(trim_ws "${BASH_REMATCH[2]}")"
    [ "$FT_LINE" -eq 0 ] && FT_LINE=$((i + 1))

    # Prefix match, not equality: "NFR Infrastructure (analytical deliverable)"
    # is a work-item-type violation, but it is still an NFR task, and the author should
    # see verification-method and prefix-for-type in the SAME run rather than discovering them one
    # rerun later after fixing the parenthetical.
    [[ "$ft_val" == "NFR Infrastructure"* ]] && { IS_NFR=1; FT_CANON="NFR Infrastructure"; }
    [[ "$ft_val" == "End-User Feature"* ]] && FT_CANON="End-User Feature"

    # --- work-item-type: Work Item Type must be a canonical value (ERROR) ---------------
    if ! taxonomy_in_list "$ft_val" WORK_ITEM_TYPES; then
      add "$((i + 1))" ERROR work-item-type "$ft_val" \
        "$(taxonomy_join_or WORK_ITEM_TYPES)" \
        "Move any sub-classification to a *Note:* line below the field."
    fi
  fi
done

# --- pass 2: line rules -------------------------------------------------------

declare -a AC_BLOCK_START   # line indices of "#### AC-*" headings, for ac-priority/given-when-then
# A dimension criterion (verification-method): an AC block carrying **Dimension**: <id>. One entry per such
# block, filled in pass 3: the dimension and its line, the block's heading line, and the
# **Verified by** value and its line (0 when the block has none).
CRIT_DIM=() CRIT_LINE=() CRIT_AC_LINE=() CRIT_VB=() CRIT_VB_LINE=()
# Every #### AC block, for task-covers and ac-covers: its token, its heading line, whether it is a
# dimension criterion, and its **Covers** value and line (0 when it has none).
BLK_TOKEN=() BLK_LINE=() BLK_DIM=() BLK_COV=() BLK_COV_LINE=()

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

    # --- ac-prefix: AC prefix must be in the canonical allow-list (ERROR) --------
    if ! taxonomy_in_list "$prefix" AC_PREFIXES; then
      hint="${AC_HINTS[$prefix]:-}"
      if [ -n "$hint" ]; then
        hint="Use ${hint}"
      else
        hint="No mapping is recorded for ${prefix}; pick the closest canonical prefix."
      fi
      add "$lineno" ERROR ac-prefix "$token" \
        "One of: $(taxonomy_join AC_PREFIXES)" "$hint"
    fi

    # --- prefix-for-type: an AC prefix must be legal in this Work Item Type (ERROR) ------
    #
    # Read from taxonomy://APPLICABILITY rather than hardcoding AC-ENTRY/AC-HAPPY,
    # which is what this rule did until the applicability data existed. Two
    # consequences: a new End-User-only prefix is covered without touching this
    # script, and the reverse direction — AC-VERIFY in an End-User feature — is
    # caught, which the hardcoded pair never looked for.
    legal_in="${APPLICABILITY[$prefix]:-}"
    if [ -n "$FT_CANON" ] && [ -n "$legal_in" ] && [[ "$legal_in" != *"$FT_CANON"* ]]; then
      add "$lineno" ERROR prefix-for-type "$token ($FT_CANON task)" \
        "$prefix is legal only in: $legal_in" \
        "$(applicability_hint "$prefix" "$FT_CANON" "$acnum")"
    fi
  fi

  # --- task-sections: canonical top-level sections (WARNING) -------------------------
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
        hint="No longer used — a task file records no position; git does (scripts/scout-ready.sh). Guard & Recovery Log is the part of it that was not position."
      elif [ "$section_name" = "Workflow Provenance" ] || [ "$section_name" = "Research State" ]; then
        hint="No longer used; safe to delete."
      else
        hint="Use an existing section, or add the new one to taxonomy://TASK_SECTIONS first."
      fi
      add "$lineno" WARNING task-sections "## $section_name" \
        "One of: $(taxonomy_join TASK_SECTIONS)" "$hint"
    fi
  fi

  # --- spec-headers / test-strategy-headers: canonical sub-headers (WARNING) ------------------------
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
          add "$lineno" WARNING spec-headers "### $heading" \
            "One of: $(taxonomy_join SPEC_HEADERS)" "$hint"
        else
          # --- header-for-type: a canonical sub-header in the wrong Work Item Type -------
          #
          # prefix-for-type's logic for headings. An NFR task has a Verification Method
          # where an End-User feature has an Invocation Method; carrying the
          # other one means the spec describes something the task does not have.
          # WARNING, not ERROR, because headings are soft throughout the linter
          # — a misplaced heading misleads a reader, it does not misdirect a test.
          legal_in="${APPLICABILITY[$heading]:-}"
          if [ -n "$FT_CANON" ] && [ -n "$legal_in" ] && [[ "$legal_in" != *"$FT_CANON"* ]]; then
            add "$lineno" WARNING header-for-type "### $heading ($FT_CANON task)" \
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
          add "$lineno" WARNING test-strategy-headers "### $heading" \
            "One of: $(taxonomy_join TEST_HEADERS)" "$hint"
        fi
        ;;
    esac
  fi
done

# --- pass 3: AC block rules (ac-priority, given-when-then) ------------------------------------
#
# A block runs from its "#### AC-*" heading to the next heading at "####" or
# shallower, or end of file. Only the heading form delimits a block; a
# "- AC-X-1:" list item has no body to check, so ac-priority/given-when-then cannot apply to it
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
  dim_line=0
  dim_val=""
  vb_line=0
  vb_val=""
  cov_line=0
  cov_val=""
  has_given=0
  has_when=0
  has_then=0

  for ((j = start + 1; j < end; j++)); do
    body="${LINES[j]}"
    if [ "$cov_line" -eq 0 ] && [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Covers\*\*:(.*)$ ]]; then
      cov_line=$((j + 1))
      cov_val="$(trim_ws "${BASH_REMATCH[1]}")"
    fi
    if [ "$prio_line" -eq 0 ] && [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Priority\*\*:(.*)$ ]]; then
      prio_line=$((j + 1))
      prio_val="$(trim_ws "${BASH_REMATCH[1]}")"
    fi
    if [ "$dim_line" -eq 0 ] && [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Dimension\*\*:(.*)$ ]]; then
      dim_line=$((j + 1))
      dim_val="$(trim_ws "${BASH_REMATCH[1]}")"
    fi
    if [ "$vb_line" -eq 0 ] && [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*\*\*Verified[[:space:]]by\*\*:(.*)$ ]]; then
      vb_line=$((j + 1))
      vb_val="$(trim_ws "${BASH_REMATCH[1]}")"
    fi
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*Given\*\*|Given)([[:space:]]|$) ]] && has_given=1
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*When\*\*|When)([[:space:]]|$) ]]   && has_when=1
    [[ "$body" =~ ^[[:space:]]*[-*]?[[:space:]]*(\*\*Then\*\*|Then)([[:space:]]|$) ]]   && has_then=1
  done

  # --- ac-priority: every AC block must contain a valid Priority (ERROR) -----------
  if [ "$prio_line" -eq 0 ]; then
    add "$ac_line" ERROR ac-priority "(no **Priority** field)" \
      "**Priority**: $(taxonomy_join AC_PRIORITIES | sed 's/, / | /g')" \
      "Add **Priority**: MUST immediately after the AC header."
  elif ! taxonomy_in_list "$prio_val" AC_PRIORITIES; then
    add "$prio_line" ERROR ac-priority "**Priority**: $prio_val" \
      "$(taxonomy_join AC_PRIORITIES | sed 's/, / | /g')" \
      "Correct the priority value."
  fi

  blk_token="${LINES[start]#\#\#\#\# }"; blk_token="${blk_token%%:*}"
  BLK_TOKEN+=("$blk_token"); BLK_LINE+=("$ac_line"); BLK_COV+=("$cov_val"); BLK_COV_LINE+=("$cov_line")
  if [ "$dim_line" -gt 0 ]; then BLK_DIM+=(1); else BLK_DIM+=(0); fi

  if [ "$dim_line" -gt 0 ]; then
    CRIT_DIM+=("$dim_val"); CRIT_LINE+=("$dim_line"); CRIT_AC_LINE+=("$ac_line")
    CRIT_VB+=("$vb_val"); CRIT_VB_LINE+=("$vb_line")
  fi

  # --- given-when-then: every AC block must contain Given / When / Then (WARNING) ------
  missing=""
  [ "$has_given" -eq 0 ] && missing="${missing:+$missing | }Given"
  [ "$has_when"  -eq 0 ] && missing="${missing:+$missing | }When"
  [ "$has_then"  -eq 0 ] && missing="${missing:+$missing | }Then"
  if [ -n "$missing" ]; then
    add "$ac_line" WARNING given-when-then "(missing: $missing)" \
      "All three: Given / When / Then" \
      "Expand the AC body with concrete Given/When/Then clauses."
  fi
done

# --- pass 4: verification-method, NFR tasks need a complete Verification Method (ERROR) -----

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
    add "${FT_LINE:-1}" ERROR verification-method "(no ### Verification Method section)" \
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
      [ "$found" -eq 0 ] && add "$vm_line" ERROR verification-method "(missing field: $field)" \
        "All ${#VERIFICATION_FIELDS[@]}: $(taxonomy_join VERIFICATION_FIELDS)" \
        "Add the missing field to ### Verification Method."
    done
  fi
fi

# --- pass 5: verification-method, every raised dimension has a criterion saying what checks it (ERROR) --
#
# ROADMAP.md Phase 87, Wave 2 item 5; docs/quality-programme-design.md § Where acceptance criteria live and § A declaration that bites. A
# project's .sparkle/quality.md may raise a dimension to `enforce` above its registry default
# (accessibility, say). That declaration bites here: the spec must carry, for each raised
# dimension, an AC block naming it (`**Dimension**: <id>`) and what checks it
# (`**Verified by**: <checker or command>`, or `n/a — <reason>` when the task does not touch
# it). The fourteen dimensions enforced by default need none: the build checks them every phase
# and records an evidence line for each. A criterion never restates its threshold (docs/quality-programme-design.md § Where acceptance criteria live); the
# checker reads it from the topology.
#
# Every dimension's mode, and which ones are raised, come from
# `scripts/quality-topology-check.sh --effective`, so the defaults and the project's overrides
# are merged in that one script. A file with no ## Specification (a task that drops spec) and no
# dimension criterion is not judged, and the topology is not read.

if [ "$SPEC_LINE" -gt 0 ] || [ "${#CRIT_DIM[@]}" -gt 0 ]; then
  eff=$(bash "$SCRIPT_DIR/quality-topology-check.sh" --effective ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
  if [ "$rc" -eq 2 ]; then
    printf '%s\n' "$eff" >&2
    die "scripts/quality-topology-check.sh could not run (exit 2)"
  fi
  if [ "$rc" -ne 0 ]; then
    first_line="$SPEC_LINE"; [ "$first_line" -gt 0 ] || first_line="${CRIT_LINE[0]}"
    add "$first_line" ERROR verification-method "(the project's quality.md fails scripts/quality-topology-check.sh)" \
      "a quality.md that passes its check" \
      "Run scripts/quality-topology-check.sh and fix what it reports; no dimension criterion can be judged until then."
  else
    declare -A EFF_MODE NAMED_DIM
    RAISED=()
    while IFS=$'\t' read -r q_id q_mode _ _ _ q_default _; do
      [ -n "$q_id" ] || continue
      EFF_MODE[$q_id]="$q_mode"
      [ "$q_mode" = enforce ] && [ "$q_default" != enforce ] && RAISED+=("$q_id")
    done <<< "$eff"

    for ((c = 0; c < ${#CRIT_DIM[@]}; c++)); do
      d="${CRIT_DIM[c]}" dl="${CRIT_LINE[c]}" vb="${CRIT_VB[c]}" vbl="${CRIT_VB_LINE[c]}"
      if [ -z "$d" ]; then
        add "$dl" ERROR verification-method "**Dimension**: (empty)" \
          "a dimension id from taxonomy://QUALITY_DIMENSIONS" \
          "Name the dimension this criterion checks, or delete the **Dimension** line."
        continue
      fi
      NAMED_DIM[$d]=1
      mode="${EFF_MODE[$d]:-}"
      if [ -z "$mode" ]; then
        add "$dl" ERROR verification-method "**Dimension**: $d (not a dimension id)" \
          "an id in taxonomy://QUALITY_DIMENSIONS" \
          "Use the id as context/quality-registry.yaml spells it."
      elif [ "$mode" = off ] || [[ "$mode" == n/a* ]]; then
        add "$dl" ERROR verification-method "**Dimension**: $d (it is $mode in the topology)" \
          "a dimension the topology sets to enforce or advise" \
          "Set $d to enforce or advise in .sparkle/quality.md, or delete this criterion: nothing checks an off or n/a dimension."
      fi
      if [ "$vbl" -eq 0 ] || [ -z "$vb" ]; then
        add "${CRIT_AC_LINE[c]}" ERROR verification-method "(no **Verified by** for $d)" \
          "**Verified by**: <the checker or command> | n/a — <reason>" \
          "Name what checks $d (its checkers are in context/quality-registry.yaml), or say why it does not apply to this task."
      elif vb_is_placeholder "$vb"; then
        add "$vbl" ERROR verification-method "**Verified by**: $vb" \
          "n/a — <reason>" \
          "Say why $d does not apply to this task; a bare n/a hides the reason a reviewer needs, and so does a placeholder such as TBD."
      fi
    done

    if [ "$SPEC_LINE" -gt 0 ]; then
      for d in ${RAISED[@]+"${RAISED[@]}"}; do
        [ -n "${NAMED_DIM[$d]+x}" ] && continue
        add "$SPEC_LINE" ERROR verification-method "(no criterion for $d, which quality.md raises to enforce)" \
          "a #### AC block with **Dimension**: $d and **Verified by**: <checker | n/a — reason>" \
          "Add it under ### Acceptance Criteria: AC-PERF for a performs-and-scales dimension, otherwise AC-VERIFY. Name the dimension, never its threshold."
      done
    fi
  fi
fi

# --- pass 6: task-covers and ac-covers, the task's success criteria and its acceptance criteria agree ----
#
# The feature spec numbers the success criteria (SC-1, SC-2, ...) and Scout's graph hands each task
# the ones it covers. The task file repeats that list on a `**Covers**:` line in
# ## Task Description, and each #### AC block names the ids it delivers on its own `**Covers**:`
# line. Nothing else ties the two together, so the same capability is stated twice with no check
# that the statements agree. task-covers: an id on the task's list that no block names. ac-covers: a block
# that names no id, or one the task does not cover. A block with a **Dimension** line checks a
# quality dimension, not a success criterion, and is left out of ac-covers.
#
# Judged only in a file with a ## Specification and a **Covers** line: a task that drops spec has
# no criteria to carry one (scope decision 6), and an older task file with no line is not judged
# beyond the warning below, so nothing written before this rule starts failing. A project with no
# Story Complete universe is judged the same way: the lists come from the feature file, not from a
# universe.

sc_ids_of() { printf '%s\n' "$1" | grep -oE 'SC-[0-9]+' | sort -u || true; }

JUDGE_COVERS=0; [ "$SPEC_LINE" -gt 0 ] && JUDGE_COVERS=1
if [ "$JUDGE_COVERS" -eq 1 ]; then
  if [ "$COVERS_LINE" -eq 0 ]; then
    if [ "$HAS_FEATURE" -eq 1 ] && [ "${#BLK_LINE[@]}" -gt 0 ]; then
      add "$SPEC_LINE" WARNING task-covers "(no **Covers** line in ## Task Description)" \
        "**Covers**: SC-<n>[, SC-<m>] | none" \
        "Copy the graph entry's covers into ## Task Description, and name the ids in each AC block; until then nothing checks that the criteria agree."
    fi
  else
    mapfile -t TASK_SC < <(sc_ids_of "$COVERS_VAL")
    declare -A TASK_HAS NAMED_BY
    for sc in ${TASK_SC[@]+"${TASK_SC[@]}"}; do TASK_HAS[$sc]=1; done
    covers_lc="${COVERS_VAL,,}"
    if [ "${#TASK_SC[@]}" -eq 0 ] && [[ "$covers_lc" != none* ]]; then
      if [[ "$COVERS_VAL" == \[* ]]; then
        add "$COVERS_LINE" WARNING task-covers "**Covers**: $COVERS_VAL" \
          "**Covers**: SC-<n>[, SC-<m>] | none" \
          "Fill in the task's covers from its graph entry."
      else
        add "$COVERS_LINE" ERROR task-covers "**Covers**: $COVERS_VAL" \
          "**Covers**: SC-<n>[, SC-<m>] | none" \
          "List the success criteria as SC-<n> ids, or write none when the graph entry's covers is []."
      fi
    else
      for ((b = 0; b < ${#BLK_LINE[@]}; b++)); do
        mapfile -t blk_sc < <(sc_ids_of "${BLK_COV[b]}")
        for sc in ${blk_sc[@]+"${blk_sc[@]}"}; do NAMED_BY[$sc]=1; done
        [ "${BLK_DIM[b]}" -eq 1 ] && continue
        if [ "${#blk_sc[@]}" -eq 0 ]; then
          [ "${#TASK_SC[@]}" -eq 0 ] && continue   # the task covers none, so a block names none
          found="(no **Covers** naming a success criterion)"
          [ "${BLK_COV_LINE[b]}" -gt 0 ] && found="**Covers**: ${BLK_COV[b]}"
          add "${BLK_LINE[b]}" ERROR ac-covers "${BLK_TOKEN[b]}: $found" \
            "**Covers**: an id from the task's list (line $COVERS_LINE): ${TASK_SC[*]:-none}" \
            "Add **Covers**: <an SC id from the task's list> after **Priority**; a criterion that delivers none of them has no reason to be in this task."
          continue
        fi
        for sc in "${blk_sc[@]}"; do
          [ -n "${TASK_HAS[$sc]+x}" ] && continue
          add "${BLK_COV_LINE[b]}" ERROR ac-covers "${BLK_TOKEN[b]}: **Covers**: $sc" \
            "an id from the task's **Covers** (line $COVERS_LINE): ${TASK_SC[*]:-none}" \
            "Name a success criterion this task covers, or fix the task's **Covers** line to match its graph entry."
        done
      done
      for sc in ${TASK_SC[@]+"${TASK_SC[@]}"}; do
        [ -n "${NAMED_BY[$sc]+x}" ] && continue
        add "$COVERS_LINE" ERROR task-covers "(no acceptance criterion covers $sc)" \
          "an #### AC block with **Covers**: $sc" \
          "Add an acceptance criterion for $sc, or name it on one that already delivers it."
      done
    fi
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
  while IFS=$'\t' read -r vline vsev vrule vfound vexpected vhint _vorder; do
    [ -z "$vline" ] && continue
    n=$((n + 1))
    printf '  %d. Line %s | %s | %s\n' "$n" "$vline" "$vsev" "$vrule"
    printf '     Found:    %s\n' "$vfound"
    printf '     Expected: %s\n' "$vexpected"
    printf '     Hint:     %s\n' "$vhint"
    echo
  done < <(printf '%s\n' "${violations[@]}" | sort -t$'\t' -k1,1n -k7,7)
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
