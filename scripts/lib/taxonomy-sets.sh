# shellcheck shell=bash
# Shared reader for the closed sets in context/canonical-taxonomy.md.
#
# Both scripts/taxonomy-lint.sh (the lint gate) and
# scripts/critique-paste-guard.sh (the paste scan) read their allow-lists
# through this file. Duplicating the parser is exactly how the two would drift:
# a prefix could be canonical to the gate and non-canonical to the paste scan,
# and the task file would pass one and fail the other with no way to tell which
# was right.
#
# Sets are PARSED, never restated here — canonical-taxonomy.md stays the single
# source of truth, editable per project, which is the whole reason the closed
# sets live in a document rather than in code.
#
# Usage:
#   . "$SCRIPT_DIR/lib/taxonomy-sets.sh"
#   taxonomy_load "$TAXONOMY" "my-prog" || exit 2
#
# Populates these arrays:
#   AC_PREFIXES          AC-ENTRY, AC-HAPPY, ... plus any project extensions
#   AC_PRIORITIES        MUST, SHOULD, COULD
#   WORK_ITEM_TYPES      End-User Feature, NFR Infrastructure
#   TASK_SECTIONS        ## sections a task file may carry
#   SPEC_HEADERS         ### sub-headers legal under ## Specification
#   TEST_HEADERS         ### sub-headers legal under ## Test Strategy
#   VERIFICATION_FIELDS  the required Verification Method field names (five)
#   SCOUT_FIELDS         the fields every task in Scout's graph carries
#   SCOUT_OPTIONAL_FIELDS  the fields a task in Scout's graph may carry (repro)
#   SCOUT_STEPS          spec, design, build, verify, close
#   SCOUT_QUALITY_STEPS  tests-first, verifier, standards, adversarial (build's parts)
#   SCOUT_MODELS         sonnet, opus
#   SCOUT_EFFORTS        low, medium, high, xhigh
#   QUALITY_FAMILIES     the nine quality families (taxonomy://QUALITY_DIMENSIONS)
#   QUALITY_IDS          the 53 dimension ids
#   QUALITY_FIELDS       the fields every quality-registry entry carries
#   QUALITY_OPTIONAL_FIELDS  fields an entry may carry (fallback)
#   QUALITY_SURFACES     ui, api, llm, data-store, dependencies, always
#   QUALITY_EVIDENCE     tier0, agent-lens, human-attested
#   QUALITY_MODES        enforce, advise, off, n/a
#   QUALITY_CADENCES     per-phase, verify, per-push, per-pr, nightly, weekly, release
#   QUALITY_UNITS        ms, count, ratio, yes/no
#   QUALITY_DIRECTIONS   higher, lower
#   QUALITY_TOPOLOGY_FIELDS    the fields a .sparkle/quality.md entry may carry
#   QUALITY_TOPOLOGY_REQUIRED  the ones it must carry (id, mode)
#
# and QUALITY_FAMILY_OF[<id>]=<family>, from the same block. The QUALITY_* sets are filled by
# taxonomy_load_quality, not taxonomy_load, so the existing callers pay nothing for them.
#
# and these maps, from the taxonomy's own forbidden-pattern tables, so a hint
# is a lookup rather than a model's guess:
#   AC_HINTS[AC-DATA]="AC-VERIFY-N: [what data must be present]"
#   HEADER_HINTS[Deliverable Definition]="Verification Method"

declare -A AC_HINTS
declare -A HEADER_HINTS
declare -A APPLICABILITY
declare -A QUALITY_FAMILY_OF

# _tx_extract <section-anchor> <block-marker> — the lines inside the fenced
# block that follows <block-marker>, itself inside the "## ..." section named
# by <section-anchor>. The anchor match is restricted to lines starting with
# "## " so canonical-taxonomy.md's own frontmatter comment — which lists every
# taxonomy:// anchor as a plain "# " line, ahead of the real sections — can
# never be mistaken for the section heading.
#
# Extraction STOPS at the next "## " heading. Without that stop, a section
# carrying no block of its own walked on and returned the next matching block
# in the file — and because taxonomy_load's guard only fires on an EMPTY set,
# never a wrong one, the load still succeeded and every caller then enforced
# another section's allow-list. Confining extraction to its own section turns
# an absent block into an empty set, which is what the guard is there to catch.
_tx_extract() {
  local anchor="$1" marker="$2"
  awk -v a="$anchor" -v m="$marker" '
    !seen_anchor && $0 ~ /^## / && index($0, a) { seen_anchor=1; next }
    !seen_anchor { next }
    found && /^```/ { exit }
    found { print; next }
    /^## / { exit }
    seen_anchor && index($0, m) { found=1; next }
  ' "$_TX_FILE"
}

# _tx_trim — leading whitespace, a trailing " (...)" annotation, and trailing
# whitespace. Turns "  Invocation Method            (End-User features only)"
# into "Invocation Method". Applied to the TAXONOMY side only: the allow-list
# entries carry explanatory annotations, the documents under test do not get
# the same latitude (taxonomy://SPEC_SECTION_HEADERS says "exact strings").
_tx_trim() {
  sed -E 's/^[[:space:]]+//; s/[[:space:]]*\([^)]*\)[[:space:]]*$//; s/[[:space:]]+$//'
}

# _tx_hints — the forbidden -> canonical maps, read out of the markdown tables.
# Section-scoped so a two-column header table cannot be read as a three-column
# prefix table. Emits "AC<TAB>key<TAB>value" / "H<TAB>key<TAB>value".
_tx_hints() {
  awk '
    /^## / {
      sec = index($0, "taxonomy://AC_PREFIX") ? "AC" \
          : (index($0, "taxonomy://SPEC_SECTION_HEADERS") \
             || index($0, "taxonomy://TEST_STRATEGY_HEADERS")) ? "H" : ""
      next
    }
    sec == "" || $0 !~ /^\|/ { next }
    {
      n = split($0, c, "|")
      # c[1] is the empty string before the leading pipe.
      key = c[2]
      val = (sec == "AC") ? c[4] : c[3]
      if (n < 3 || val == "") next
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
      gsub(/`/, "", key); gsub(/`/, "", val)
      if (key ~ /^-+$/ || key == "" || val ~ /^-+$/) next        # separator row
      if (key ~ /^Forbidden/ || key ~ /^Non-canonical/) next     # header row
      if (sec == "AC") {
        if (key !~ /^AC-[A-Z0-9]+-N$/) next
        sub(/-N$/, "", key)
      }
      print sec "\t" key "\t" val
    }
  ' "$_TX_FILE"
}

# _tx_quality — the QUALITY_* sets, from taxonomy://QUALITY_DIMENSIONS, in ONE awk pass over
# the section (a block per set, named by its first line). One pass rather than one extract per
# block: under Git Bash on Windows each subprocess costs a noticeable fraction of a second.
# shellcheck disable=SC2034  # every set this function fills is read by the scripts that source it
_tx_quality() {
  QUALITY_FAMILIES=(); QUALITY_IDS=(); QUALITY_FIELDS=(); QUALITY_OPTIONAL_FIELDS=()
  QUALITY_SURFACES=(); QUALITY_EVIDENCE=(); QUALITY_MODES=(); QUALITY_CADENCES=()
  QUALITY_UNITS=(); QUALITY_DIRECTIONS=(); QUALITY_FAMILY_OF=()
  QUALITY_TOPOLOGY_FIELDS=(); QUALITY_TOPOLOGY_REQUIRED=()
  local tag first rest id
  while IFS=$'\t' read -r tag first rest; do
    case "$tag" in
      FAM)
        QUALITY_FAMILIES+=("$first")
        for id in $rest; do QUALITY_IDS+=("$id"); QUALITY_FAMILY_OF["$id"]="$first"; done ;;
      FIELDS)    QUALITY_FIELDS+=("$first") ;;
      OPTIONAL)  QUALITY_OPTIONAL_FIELDS+=("$first") ;;
      SURFACE)   QUALITY_SURFACES+=("$first") ;;
      EVIDENCE)  QUALITY_EVIDENCE+=("$first") ;;
      MODE)      QUALITY_MODES+=("$first") ;;
      CADENCE)   QUALITY_CADENCES+=("$first") ;;
      UNIT)      QUALITY_UNITS+=("$first") ;;
      DIRECTION) QUALITY_DIRECTIONS+=("$first") ;;
      TOPO)
        QUALITY_TOPOLOGY_FIELDS+=("$first")
        [ "$rest" = required ] && QUALITY_TOPOLOGY_REQUIRED+=("$first") ;;
    esac
  done < <(awk '
    { sub(/\r$/, "") }
    /^## / { in_sec = index($0, "taxonomy://QUALITY_DIMENSIONS") > 0; next }
    !in_sec { next }
    /^```/ { in_block = !in_block; tag = ""; head = 1; next }
    !in_block { next }
    head {
      head = 0
      if (index($0, "FAMILIES AND THEIR IDS (the family first, then its ids; exact strings):")) tag = "FAM"
      else if (index($0, "REGISTRY FIELDS:")) tag = "FIELDS"
      else if (index($0, "OPTIONAL FIELDS:")) tag = "OPTIONAL"
      else if (index($0, "TOPOLOGY FIELDS")) tag = "TOPO"
      else if (index($0, "VALUES (exact strings, case-sensitive):")) { tag = $1 }
      next
    }
    tag != "" && NF {
      rest = ""
      if (tag == "FAM") for (i = 2; i <= NF; i++) rest = rest (i > 2 ? " " : "") $i
      if (tag == "TOPO") rest = $2
      print tag "\t" $1 "\t" rest
    }
  ' "$_TX_FILE")
}

# taxonomy_load_quality <canonical-taxonomy.md> <prog-name> — the QUALITY_* sets only, for a
# caller that reads nothing else (scripts/quality-registry-check.sh). Same guard as
# taxonomy_load: a missing file, or any set that parses empty, returns 1.
taxonomy_load_quality() {
  _TX_FILE="$1"
  local prog="${2:-taxonomy-sets}" set_name count
  if [ ! -f "$_TX_FILE" ]; then
    printf '%s: canonical-taxonomy.md not found: %s\n' "$prog" "$_TX_FILE" >&2
    return 1
  fi
  _tx_quality
  for set_name in QUALITY_FAMILIES QUALITY_IDS QUALITY_FIELDS QUALITY_OPTIONAL_FIELDS \
    QUALITY_SURFACES QUALITY_EVIDENCE QUALITY_MODES QUALITY_CADENCES QUALITY_UNITS QUALITY_DIRECTIONS \
    QUALITY_TOPOLOGY_FIELDS QUALITY_TOPOLOGY_REQUIRED; do
    # shellcheck disable=SC1087  # the escaped \${ is eval's array expansion, not a typo
    eval "count=\${#$set_name[@]}"
    if [ "$count" -eq 0 ]; then
      printf '%s: parsed zero entries for %s from %s — taxonomy file format may have changed\n' \
        "$prog" "$set_name" "$_TX_FILE" >&2
      return 1
    fi
  done
  return 0
}

# taxonomy_load <canonical-taxonomy.md> <prog-name> [required-set ...]
#
# Returns 1 (with the reason on stderr) if the file is missing or any REQUIRED
# closed set parses empty — a silently empty allow-list would turn every check
# that reads it into a check that passes everything.
#
# Callers name only the sets they actually consult, so a caller is not held
# hostage to a set it never reads: critique-paste-guard.sh has no use for
# AC_PRIORITIES or VERIFICATION_FIELDS and must not fail when they are absent.
# Every set is still parsed; the list governs which ones must be non-empty.
# shellcheck disable=SC2034  # every set this function fills is read by the scripts that source it
taxonomy_load() {
  _TX_FILE="$1"
  local prog="${2:-taxonomy-sets}"

  # Guarded rather than `shift 2 || true`: a 1-argument call leaves $@ holding
  # the FILE PATH, which would then be read as a set name and reported as an
  # empty allow-list — a confusing failure standing in for a plain usage error.
  local required=()
  if [ "$#" -gt 2 ]; then
    shift 2
    required=("$@")
  fi
  [ "${#required[@]}" -eq 0 ] && required=(AC_PREFIXES WORK_ITEM_TYPES AC_PRIORITIES \
    TASK_SECTIONS SPEC_HEADERS TEST_HEADERS VERIFICATION_FIELDS)

  if [ ! -f "$_TX_FILE" ]; then
    printf '%s: canonical-taxonomy.md not found: %s\n' "$prog" "$_TX_FILE" >&2
    return 1
  fi

  mapfile -t AC_PREFIXES < <(_tx_extract "taxonomy://AC_PREFIX" "ALLOWED PREFIXES:" \
    | grep -oE '^  AC-[A-Z0-9]+' | sed 's/^  //')
  mapfile -t WORK_ITEM_TYPES < <(_tx_extract "taxonomy://WORK_ITEM_TYPE" "ALLOWED VALUES (exact strings, case-sensitive):" \
    | grep -v '^[[:space:]]*$' | _tx_trim)
  mapfile -t AC_PRIORITIES < <(_tx_extract "taxonomy://AC_PRIORITY" "ALLOWED VALUES (exact strings, case-sensitive):" \
    | awk 'NF { print $1 }')
  mapfile -t TASK_SECTIONS < <(_tx_extract "taxonomy://TASK_SECTIONS" "ALLOWED SECTIONS (exact strings):" \
    | grep -v '^[[:space:]]*$' | sed -E 's/^[[:space:]]+//; s/[[:space:]]{2,}.*$//; s/[[:space:]]+$//')
  mapfile -t SPEC_HEADERS < <(_tx_extract "taxonomy://SPEC_SECTION_HEADERS" "ALLOWED SUB-HEADERS (exact strings):" \
    | grep -v '^[[:space:]]*$' | _tx_trim)
  mapfile -t TEST_HEADERS < <(_tx_extract "taxonomy://TEST_STRATEGY_HEADERS" "ALLOWED SUB-HEADERS (exact strings):" \
    | grep -v '^[[:space:]]*$' | _tx_trim)
  mapfile -t VERIFICATION_FIELDS < <(_tx_extract "taxonomy://VERIFICATION_METHOD_FIELDS" "REQUIRED FIELDS (exact bold-key strings):" \
    | sed -nE 's/^[[:space:]]*-[[:space:]]*\*\*([^*]+)\*\*:.*$/\1/p')
  mapfile -t SCOUT_FIELDS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "REQUIRED FIELDS:" \
    | awk 'NF { print $1 }')
  mapfile -t SCOUT_OPTIONAL_FIELDS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "OPTIONAL FIELDS:" \
    | awk 'NF { print $1 }')
  mapfile -t SCOUT_STEPS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "STEP VALUES (exact strings, case-sensitive):" \
    | awk 'NF { print $1 }')
  mapfile -t SCOUT_QUALITY_STEPS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "QUALITY STEP VALUES (exact strings, case-sensitive):" \
    | awk 'NF { print $1 }')
  mapfile -t SCOUT_MODELS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "MODEL VALUES (exact strings, case-sensitive):" \
    | awk 'NF { print $1 }')
  mapfile -t SCOUT_EFFORTS < <(_tx_extract "taxonomy://SCOUT_TASK_FIELDS" "EFFORT VALUES (exact strings, case-sensitive):" \
    | awk 'NF { print $1 }')

  # Project-local extensions join the base prefix set. "(none)" is the shipped
  # placeholder and is not a prefix.
  local _tx_ext=()
  mapfile -t _tx_ext < <(_tx_extract "Project Extension Block" "PROJECT EXTENSIONS (add per-project entries here):" \
    | awk 'NF && $1 != "(none)" { print $1 }')
  [ "${#_tx_ext[@]}" -gt 0 ] && AC_PREFIXES+=("${_tx_ext[@]}")

  # Counted through eval rather than a nameref: `local -n` needs bash 4.3, and
  # nothing else in this repo reaches past the 4.0 features (mapfile, declare -A)
  # it already depends on. set_name is a literal from the loop below, never input.
  local set_name count
  for set_name in "${required[@]}"; do
    # shellcheck disable=SC1087  # the escaped \${ is eval's array expansion, not a typo
    eval "count=\${#$set_name[@]}"
    if [ "$count" -eq 0 ]; then
      printf '%s: parsed zero entries for %s from %s — taxonomy file format may have changed\n' \
        "$prog" "$set_name" "$_TX_FILE" >&2
      return 1
    fi
  done

  # APPLICABILITY is a map, not a set, and a token absent from it is unconstrained —
  # so an empty parse is legal here and is NOT a load failure. Constraints are
  # opt-in by design (see the block's own note).
  local ap_key ap_val ap_line
  while IFS= read -r ap_line; do
    [ -z "$ap_line" ] && continue
    ap_key="${ap_line%%  *}"                       # up to the first 2-space run
    ap_val="${ap_line#"$ap_key"}"
    ap_key="$(printf '%s' "$ap_key" | taxonomy_trim_ws)"
    ap_val="$(printf '%s' "$ap_val" | taxonomy_trim_ws)"
    [ -n "$ap_key" ] && [ -n "$ap_val" ] && APPLICABILITY["$ap_key"]="$ap_val"
  done < <(_tx_extract "taxonomy://APPLICABILITY" "APPLICABILITY (token → the Work Item Types it is legal in):" \
    | sed -E 's/^[[:space:]]+//' | grep -v '^[[:space:]]*$')

  local kind key val
  while IFS=$'\t' read -r kind key val; do
    [ -z "$kind" ] && continue
    case "$kind" in
      AC) AC_HINTS["$key"]="$val" ;;
      H)  HEADER_HINTS["$key"]="$val" ;;
    esac
  done < <(_tx_hints)

  return 0
}

# taxonomy_trim_ws — leading and trailing whitespace ONLY.
#
# The document-side trim, and deliberately not _tx_trim: the allow-list entries
# in canonical-taxonomy.md carry explanatory "(...)" annotations that must be
# stripped before comparison, but a value under test gets no such latitude.
# Stripping it on both sides is how "NFR Infrastructure (analytical deliverable)"
# — the exact string taxonomy://WORK_ITEM_TYPE names as forbidden — used to pass
# the paste scan while failing the lint gate's `work-item-type` rule.
taxonomy_trim_ws() {
  sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//'
}

# taxonomy_in_list <needle> <array-name>
taxonomy_in_list() {
  local needle="$1" name="$2[@]" item
  for item in "${!name}"; do
    [ "$item" = "$needle" ] && return 0
  done
  return 1
}

# taxonomy_join <array-name> — ", "-joined, for building an Expected: line out
# of the live allow-list rather than a second hand-maintained copy of it.
taxonomy_join() {
  local name="$1[@]" out="" item
  for item in "${!name}"; do
    out="${out:+$out, }$item"
  done
  printf '%s' "$out"
}

# taxonomy_join_or <array-name> — '"a" or "b"', the shape the violation schema
# uses for a two-value set.
#
# Exists so no caller reaches for ${SET[0]} / ${SET[1]} to build that string.
# A project whose canonical-taxonomy.md declares a single Work Item Type is legal,
# and indexing [1] there dies on `set -u` INSIDE a $(...) — which does not abort
# the caller, it substitutes empty and silently shifts every argument after it,
# so the report prints the hint under "Expected:" and an empty "Hint:". A gate
# that fails must look like it failed.
taxonomy_join_or() {
  local name="$1[@]" out="" item
  for item in "${!name}"; do
    out="${out:+$out or }\"$item\""
  done
  printf '%s' "$out"
}
