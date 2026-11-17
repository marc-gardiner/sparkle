#!/usr/bin/env bash
# The check on a project's quality topology, .sparkle/quality.md (ROADMAP.md Phase 87, Wave 2
# item 3; docs/quality-programme-design.md § Where the topology lives).
#
# quality.md says, for each quality dimension the project has a view on, whether it is
# enforced, only reported, off, or does not apply, and may name a standard, a threshold and a
# cadence. A dimension the file does not list keeps the registry's default_mode
# (context/quality-registry.yaml), so a project with no quality.md gets what the build
# already checks (fourteen dimensions enforced, four advised), and nothing else. Later items read the file (the evidence
# lines, the spec writer's criteria, the generated CI), so a typo'd id or a mode with no
# reason would quietly turn into a wrong verdict there. This is what stops that.
#
# The closed sets come from taxonomy://QUALITY_DIMENSIONS (context/canonical-taxonomy.md),
# through scripts/lib/taxonomy-sets.sh; quality.md and the registry are read with the
# registry's own parser, scripts/lib/quality-registry-parse.awk. Nothing is restated here.
#
# Usage:
#   quality-topology-check.sh [quality.md]
#       Check the file (default .sparkle/quality.md, from the current directory). With no
#       argument and no file, the project has no topology of its own: it passes, and the
#       defaults are printed. A file named on the command line must exist.
#   quality-topology-check.sh --propose <surface>[,<surface>...]
#       Sort what ignite can recommend (docs/quality-programme-design.md § Licence compliance, read from the SBOM). Every dimension
#       that is off by default and fits the project goes in one of three buckets. It fits when
#       its applies_when is `always`, or names a surface ignite detected (ui, api, llm,
#       data-store, dependencies); the list may be empty (`--propose ""`), and the `always`
#       dimensions still fit. A dimension on by default (enforce or advise) is never proposed.
#         ready         has a checker and a target, and needs nothing from the project: an entry,
#                       `advise` unless --mode enforce, with its registry standard, under a
#                       comment saying why it fits. The output is ready to paste under
#                       `dimensions:`. It proposes; a human says yes before anything is written.
#                       A proposed standard that is still a blank to fill (licence-compliance's
#                       empty allow-list) fails the `allow-list` check until the human fills it.
#         needs setup   has a checker and a target, but its reading needs something first: a
#                       comment line `<id> — needs <X> first — would catch: <the registry's asks>`.
#                       <X> is an allow-list, a coverage, eval or latency command, a Spectral
#                       ruleset, a /sparkle:verify browser run, or the scheduled CI workflow a
#                       nightly or weekly dimension is read by. --have <id> moves it to ready.
#                       ignite tracks each one it gets no answer for in
#                       .sparkle/roadmap/quality-gaps.md.
#         cannot yet    no checker, or no target to measure against: one comment line, the count.
#   quality-topology-check.sh [--propose <surface>[,...]] --covered <probe-output-file | id=path[,id=path...]>
#       What the project already covers outside Sparkle: templates/sparkle-probe.sh's
#       `covered: <id> <path>` lines, read from a file that may hold the whole probe output, or
#       given as id=path pairs. A config file is not a reading: it adds no entry, changes no mode,
#       and moves no dimension out of its bucket above, where it is shown as a hint beside the
#       dimension. The files are also listed, in registry order, as `covered outside Sparkle by
#       <path>` (docs/quality-programme-design.md § The baseline). With no --propose, only that list is printed.
#   quality-topology-check.sh --effective [quality.md]
#       The same check; on a pass, instead of the summary, one tab-separated row per registry
#       dimension, in registry order: id, effective mode (n/a with its reason), `named` when the
#       file lists it or `default`, the effective threshold (`-` when none), the registry's
#       checker paths, comma-separated (`-` when none), the registry's default_mode, and the
#       effective cadence (the file's, or the registry's). scripts/quality-evidence.sh,
#       scripts/quality-lenses.sh, scripts/taxonomy-lint.sh (its `verification-method` rule) and scripts/quality-ci.sh
#       (the generated CI, Wave 3b) read it, so the
#       defaults and the file's overrides are merged here and nowhere else. A row whose mode is
#       enforce and whose default_mode is not is a dimension the project raised; taxonomy-lint's `verification-method` rule wants a
#       criterion naming it in every spec.
#   quality-topology-check.sh --ci-rows [quality.md]
#       The --effective rows, for scripts/quality-ci.sh alone: every rule but the `scheduled` check applies.
#       The       `scheduled` check asks whether the generated scheduled workflow exists and passes quality-ci.sh
#       --check, and quality-ci.sh is what writes that workflow from these rows, so it cannot
#       wait for the `scheduled` check (it would never write the file the `scheduled` check needs), and its --check cannot run
#       the        `scheduled` check (which runs its --check). Every other reader asks --effective, where the `scheduled` check holds.
#   quality-topology-check.sh --standard <id> [quality.md]
#       The same check; on a pass, one line: <id>'s effective standard, the file's when it
#       names one, else the registry's default_standard. scripts/licence-scan.sh reads
#       licence-compliance's allow-list through it, and scripts/latency-apdex.sh latency's
#       Apdex target T.
#
# ERROR checks on a file (any one fails it; all are reported in one run):
#   shape         the file has a `dimensions:` list (it may be empty), and every line in it is
#                 `  - key: value` or `    key: value`
#   fields        every entry has id and mode, nothing outside TOPOLOGY FIELDS, no field twice
#   id            every id is in the closed set, and appears once
#   mode          the mode is in MODE VALUES; n/a is written `n/a — <reason>`, and no other
#                 mode takes a reason
#   standard      a standard, when given, is not empty, and `none` is written `none — <reason>`
#   threshold     a threshold, when given, is for a dimension the registry gives a unit, and
#                 fits it: a whole number for count and ms, a ratio from 0 to 1, or yes/no
#   cadence       a cadence, when given, is in CADENCE VALUES
#   enforce       an enforced dimension has a checker in the registry
#   allow-list    licence-compliance, when enforce or advise, has an effective standard that
#                 is an allow-list naming at least one SPDX licence id, with well-formed
#                 exceptions (scripts/lib/licence.sh; docs/quality-programme-design.md § Licence compliance, read from the SBOM)
#   apdex-target  latency, when enforce or advise, has an effective standard that names its
#                 Apdex target once, as T=<whole number>ms (scripts/lib/apdex.sh;
#                 docs/quality-programme-design.md § Latency, read from a declared command)
#   scheduled     a dimension the registry runs nightly, weekly or at release is enforced only
#                 when a generated scheduled workflow runs it and records its reading: the file
#                 for its effective cadence, .github/workflows/sparkle-quality-<cadence>.yml under
#                 the current directory, lists it (`#   runs: <id> (`), and
#                 `scripts/quality-ci.sh --check` passes over the folder. Otherwise its readings
#                 would never reach the sparkle-readings branch, scripts/quality-profile.sh would
#                 count it hollow, and --verdict would fail every run. advise is always allowed:
#                 it is reported, never counted. The registry's cadence decides whether the rule
#                 applies, so a per-phase or verify override does not get round it (nothing reads
#                 it there, and no scheduled job is generated for it). A dimension whose registry
#                 cadence is verify is never scheduled: its reading lives in the task file, like a
#                 per-phase one, so the `scheduled` check does not apply to it. Release has no generated job,
#                 so an enforced release dimension is always refused
#                 (docs/quality-programme-design.md § The dependency audit, nightly and § API design conformance). The workflow half is
#                 asked only of the current directory's own .sparkle/quality.md (or a file
#                 with the same text, or any file where there is none): a file from another
#                 commit, such as the metadata branch's copy a reader is handed as --quality,
#                 is not held to this checkout's workflows
#
# On a pass it prints the effective topology: the enforce, advise and n/a dimensions, in
# registry order, after the file's entries are applied to the defaults.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS (or a proposal printed), 1 = FAIL, 2 = usage/error.

set -uo pipefail

die() { printf 'quality-topology-check: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$SCRIPT_DIR/.."
REGISTRY="$ROOT/context/quality-registry.yaml"
TAXONOMY="$ROOT/context/canonical-taxonomy.md"
PARSE_AWK="$SCRIPT_DIR/lib/quality-registry-parse.awk"

FILE="" NAMED=0 PROPOSE="" PROPOSING=0 PROPOSED=0 EFFECTIVE=0 CIROWS=0 COVERED="" COVERING=0 STD_ID=""
PMODE=advise HAVE="" ALLOW=""
COVERED_USAGE="--covered takes the probe's output file or <id>=<path>[,<id>=<path>...]"
while [ $# -gt 0 ]; do
  case "$1" in
    --effective) EFFECTIVE=1; shift ;;
    --ci-rows) EFFECTIVE=1; CIROWS=1; shift ;;
    --covered)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ "$2" != -* ]] || die "$COVERED_USAGE"
      COVERED="$2"; COVERING=1; PROPOSING=1; shift 2 ;;
    --propose)
      [ $# -ge 2 ] && [[ "$2" != -* ]] \
        || die "--propose takes a comma-separated list of surfaces, e.g. --propose ui,api, or \"\" for none"
      PROPOSE="$2"; PROPOSING=1; PROPOSED=1; shift 2 ;;
    --mode)
      [ $# -ge 2 ] && { [ "$2" = enforce ] || [ "$2" = advise ]; } || die "--mode takes enforce or advise"
      PMODE="$2"; shift 2 ;;
    --have)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ "$2" != -* ]] || die "--have takes a comma-separated list of dimension ids"
      HAVE=",${2// /},"; shift 2 ;;
    --allow-list)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ "$2" != -* ]] || die "--allow-list takes the accepted SPDX licence ids, e.g. \"MIT, Apache-2.0\""
      ALLOW="$2"; shift 2 ;;
    --standard)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ "$2" != -* ]] || die "--standard takes a dimension id"
      STD_ID="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — this check takes a quality.md path, --propose, --covered, --effective, --ci-rows or --standard, and has no override flags" ;;
    *) [ -z "$FILE" ] || die "one file only (got '$FILE' and '$1')"; FILE="$1"; NAMED=1; shift ;;
  esac
done
[ "$PROPOSING" = 0 ] || [ -z "$FILE" ] || die "--propose and --covered read no quality.md (got '$FILE')"
[ "$PROPOSED" = 1 ] || { [ "$PMODE" = advise ] && [ -z "$HAVE" ] && [ -z "$ALLOW" ]; } \
  || die "--mode, --have and --allow-list belong to --propose"
[ "$PROPOSING" = 0 ] || [ "$EFFECTIVE" = 0 ] || die "--propose (or --covered) and --effective (or --ci-rows) are two different questions; ask one"
[ -z "$STD_ID" ] || { [ "$PROPOSING" = 0 ] && [ "$EFFECTIVE" = 0 ]; } \
  || die "--standard is a question of its own; ask it without --propose, --covered or --effective"
[ -f "$REGISTRY" ] || die "registry not found: $REGISTRY"

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load_quality "$TAXONOMY" "quality-topology-check" || exit 2
# shellcheck source=lib/licence.sh
. "$SCRIPT_DIR/lib/licence.sh"
# shellcheck source=lib/apdex.sh
. "$SCRIPT_DIR/lib/apdex.sh"
[ -z "$STD_ID" ] || taxonomy_in_list "$STD_ID" QUALITY_IDS \
  || die "--standard: unknown dimension '$STD_ID' — the ids are taxonomy://QUALITY_DIMENSIONS"

# --- the registry: each id's defaults, in file order ---------------------------

declare -A RV REG_MODE REG_CHECKER REG_UNIT REG_STANDARD REG_APPLIES REG_THR REG_CAD REG_ASKS
REG_ORDER=()
rn=0
while IFS=$'\t' read -r kind a _ c d; do
  [ "$kind" = F ] || continue
  RV[$a:$c]="$d"
  [ "$a" -gt "$rn" ] && rn="$a"
done < <(awk -f "$PARSE_AWK" "$REGISTRY")
for ((i = 1; i <= rn; i++)); do
  id="${RV[$i:id]:-}"
  [ -n "$id" ] || continue
  REG_ORDER+=("$id")
  REG_MODE[$id]="${RV[$i:default_mode]:-}"
  REG_CHECKER[$id]="${RV[$i:checker]:-[]}"
  REG_UNIT[$id]="${RV[$i:unit]:-}"
  REG_STANDARD[$id]="${RV[$i:default_standard]:-}"
  REG_APPLIES[$id]="${RV[$i:applies_when]:-}"
  REG_THR[$id]="${RV[$i:threshold]:-}"
  REG_CAD[$id]="${RV[$i:cadence]:-}"
  REG_ASKS[$id]="${RV[$i:asks]:-}"
done
[ "${#REG_ORDER[@]}" -gt 0 ] || die "no entries read from $REGISTRY — run scripts/quality-registry-check.sh"

# has_checker <id> -- the registry lists at least one checker path for it.
has_checker() { local c="${REG_CHECKER[$1]:-[]}"; c="${c//[[:space:]]/}"; [ "$c" != "[]" ] && [ -n "$c" ]; }

# --- --propose: entries for the detected surfaces ------------------------------

if [ "$PROPOSING" = 1 ]; then
  SURF=()
  [ -z "$PROPOSE" ] || IFS=',' read -ra SURF <<< "$PROPOSE"
  for s in ${SURF[@]+"${SURF[@]}"}; do
    if [ "$s" = always ] || ! taxonomy_in_list "$s" QUALITY_SURFACES; then
      die "unknown surface '$s' — expected one or more of: $(printf '%s\n' "${QUALITY_SURFACES[@]}" | grep -vx always | paste -sd, - | sed 's/,/, /g')"
    fi
  done
  # What the probe found the project already covers: id -> its paths, comma-separated (docs/quality-programme-design.md § The baseline).
  declare -A COV_BY=()   # assigned, so ${#COV_BY[@]} is 0 under set -u, not unbound (BUG-160)
  add_covered() {
    taxonomy_in_list "$1" QUALITY_IDS \
      || die "--covered: unknown dimension '$1' — the ids are taxonomy://QUALITY_DIMENSIONS"
    [ -n "$2" ] || die "--covered: $1 names no path"
    COV_BY[$1]="${COV_BY[$1]:+${COV_BY[$1]}, }$2"
  }
  if [ "$COVERING" = 1 ]; then
    if [ -f "$COVERED" ]; then
      while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        [[ "$line" == "covered: "* ]] || continue
        line="${line#covered: }"
        [ "$line" = "(none)" ] && continue
        path=""; [[ "$line" == *" "* ]] && path="${line#* }"
        add_covered "${line%% *}" "$path"
      done < "$COVERED"
    elif [[ "$COVERED" == *=* ]]; then
      IFS=',' read -ra PAIRS <<< "$COVERED"
      for pr in "${PAIRS[@]}"; do
        [[ "$pr" == *=* ]] || die "$COVERED_USAGE (got '$pr')"
        add_covered "${pr%%=*}" "${pr#*=}"
      done
    else
      die "$COVERED_USAGE — '$COVERED' is neither"
    fi
  fi
  [ "${#SURF[@]}" -eq 0 ] || printf '  # Proposed for the detected surfaces: %s\n' "${SURF[*]}"
  NEEDS=()
  # licence-compliance's allow-list is a fact the human gives: a good one counts as having it.
  if [ -n "$ALLOW" ]; then
    licence_allow_parse "allow-list: $ALLOW" || die "--allow-list: ${LA_ERRS[0]}"
    HAVE="${HAVE:-,}licence-compliance,"
  fi
  # Three buckets for what fits this project and is off by default (a dimension on by default,
  # enforce or advise, is never proposed: every project already gets it). With no --propose
  # (--covered alone) nothing is sorted, only the covered list below is printed.
  #   ready        a checker, a target (a unit), and nothing the project must supply: an entry
  #   needs setup  a checker and a target, but the reading needs something first (a command, an
  #                allow-list, a ruleset, a browser run, a scheduled workflow): listed with the
  #                one thing it needs, and what it would catch. ignite keeps each one it cannot
  #                get an answer for in .sparkle/roadmap/quality-gaps.md
  #   cannot yet   no checker, or no target to measure against: counted, not listed. That list is
  #                Sparkle's backlog, not something the project can act on.
  # A config file the probe found (--covered) never moves a dimension out of its bucket: it is
  # not a reading, so it is shown beside the dimension as a hint.
  CANNOT=0
  for id in "${REG_ORDER[@]}"; do
    [ "$PROPOSED" = 1 ] || break
    [ "${REG_MODE[$id]}" = off ] || continue
    fits="" applies="${REG_APPLIES[$id]}"
    applies="${applies//[[:space:]]/}"; applies="${applies#[}"; applies="${applies%]}"
    if [ "$applies" = always ]; then fits="it applies to every project"
    else
      for s in ${SURF[@]+"${SURF[@]}"}; do
        [[ ",$applies," == *",$s,"* ]] && { fits="the $s surface was detected"; break; }
      done
    fi
    [ -n "$fits" ] || continue
    hint="" cad="${REG_CAD[$id]}"
    [ -z "${COV_BY[$id]+x}" ] || hint=" (found outside Sparkle: ${COV_BY[$id]}; a config file is not a reading)"
    # Checkable means a checker and a target to meet (a unit). technique-breadth has a checker but
    # no unit, so nothing can say it is met.
    if has_checker "$id" && [ -n "${REG_UNIT[$id]}" ]; then
      # What the reading needs the project to have first. A dimension whose reading needs something
      # the project must supply (a command, an allow-list, a ruleset) is proposed only once it has
      # it (--have, or --allow-list). Without it, an entry would read `not covered` every phase.
      # latency reads both of its surfaces at /sparkle:verify: an API's Apdex and a UI's Core Web
      # Vitals from the browser run, so it is proposed for either, like the rest.
      need=""
      case "$id" in
        licence-compliance) need="an allow-list of the licences the project accepts" ;;
        diff-coverage) need="a coverage command and its Report: path in profile.md § Commands § Coverage" ;;
        output-accuracy-evals|grounding) need="the eval command in profile.md § Commands § Evals (a run calls the project's model)" ;;
        interoperability) need="a Spectral ruleset (.spectral.yaml)" ;;
        accessibility) need="a /sparkle:verify browser run (set up on its first run; its report lists the findings, but no per-phase line reads them yet)" ;;
        latency)
          if [[ " ${SURF[*]} " == *" api "* ]]; then need="the latency command in profile.md § Commands § Latency"
          else need="a /sparkle:verify browser run (set up on its first run)"; fi ;;
      esac
      # A scheduled dimension is read by the generated CI workflow that runs its checker on a
      # schedule and records the reading, which ignite offers at its CI step.
      if [ -z "$need" ]; then
        case "$cad" in
          per-phase|verify) ;;
          nightly|weekly) need="the $cad CI workflow that runs it and records its reading (generated at ignite's CI step)" ;;
          *) CANNOT=$((CANNOT + 1)); continue ;;   # a cadence nothing here records a reading for
        esac
      fi
      if [ -n "$need" ] && [[ "$HAVE" != *",$id,"* ]]; then NEEDS+=("$id|$need|${REG_ASKS[$id]}$hint"); continue; fi
      std="${REG_STANDARD[$id]}"
      [ "$id" != licence-compliance ] || [ -z "$ALLOW" ] || std="allow-list: $ALLOW"
      # A scheduled dimension is advise whatever --mode says: the `scheduled` check refuses enforce for it until its
      # workflow exists and has recorded a reading, and the workflow is written after this proposal.
      emode="$PMODE"
      case "$cad" in nightly|weekly) emode=advise ;; esac
      printf '  # %s: recommended, because %s%s\n' "$id" "$fits" "$hint"
      printf '  - id: %s\n    mode: %s\n    standard: "%s"\n' "$id" "$emode" "$std"
    else
      CANNOT=$((CANNOT + 1))
    fi
  done
  if [ "${#NEEDS[@]}" -gt 0 ]; then
    printf '  # Needs setup first: these fit this project and Sparkle can check each, but not until the project has what is named, so they are not proposed. Each is tracked in .sparkle/roadmap/quality-gaps.md until it has it:\n'
    for n in "${NEEDS[@]}"; do
      id="${n%%|*}"; rest="${n#*|}"; need="${rest%%|*}"; rest="${rest#*|}"
      printf '  #   %s — needs %s first — would catch: %s\n' "$id" "$need" "$rest"
    done
  fi
  if [ "$CANNOT" -gt 0 ]; then
    printf '  # Sparkle cannot check %s more that fit this project yet; they stay off.\n' "$CANNOT"
  fi
  if [ "${#COV_BY[@]}" -gt 0 ]; then
    printf '  # Config files found outside Sparkle. A config file is not a reading: it meets no target and changes no mode, and nothing above was left out because of one:\n'
    for id in "${REG_ORDER[@]}"; do
      [ -n "${COV_BY[$id]+x}" ] && printf '  #   %s — covered outside Sparkle by %s\n' "$id" "${COV_BY[$id]}"
    done
  fi
  exit 0
fi

# --- the project's file --------------------------------------------------------

declare -A MODE_OF THR_OF CAD_OF STD_OF NAMED_ID
N=0
SCHED_ENF=()
FAILS=()
fail() { FAILS+=("$1"); }

if [ -z "$FILE" ]; then
  FILE=".sparkle/quality.md"
fi
if [ ! -f "$FILE" ]; then
  [ "$NAMED" = 1 ] && die "not found: $FILE"
  [ "$EFFECTIVE" = 1 ] || [ -n "$STD_ID" ] || printf 'ok    no .sparkle/quality.md — every dimension keeps its registry default\n'
else
  declare -A VAL LINE_OF KEYS ID_AT
  NOLIST=0
  while IFS=$'\t' read -r kind a b c d; do
    case "$kind" in
      NOLIST) NOLIST=1 ;;
      BAD)
        case "$b" in
          # BUG-340: valid YAML, but one shape only; refused rather than silently read as no list.
          -\ *) fail "shape     line $a: '$b' is a list item in column 0 — write list items indented two spaces ('  - key: value', its other fields '    key: value')" ;;
          *) fail "shape     line $a: cannot read '$b' (expected '  - key: value' or '    key: value')" ;;
        esac ;;
      F)
        [ "$a" -gt "$N" ] && N="$a"
        if [ -n "${LINE_OF[$a:$c]+x}" ]; then
          fail "fields    entry $a: '$c' appears twice (lines ${LINE_OF[$a:$c]} and $b)"
        else
          VAL[$a:$c]="$d"; LINE_OF[$a:$c]="$b"; KEYS[$a]="${KEYS[$a]:-} $c"
        fi ;;
    esac
  done < <(awk -f "$PARSE_AWK" "$FILE")
  [ "$NOLIST" = 1 ] && fail "shape     no 'dimensions:' list in $FILE — the template's ## Topology block has one"

  for ((i = 1; i <= N; i++)); do
    id="${VAL[$i:id]:-}"
    who="${id:-entry $i}"
    known=0

    # fields
    for f in "${QUALITY_TOPOLOGY_REQUIRED[@]}"; do
      [ -n "${LINE_OF[$i:$f]+x}" ] || fail "fields    $who: no $f"
    done
    for f in ${KEYS[$i]:-}; do
      taxonomy_in_list "$f" QUALITY_TOPOLOGY_FIELDS \
        || fail "fields    $who: unknown field '$f' (line ${LINE_OF[$i:$f]}) — expected one of: $(taxonomy_join QUALITY_TOPOLOGY_FIELDS)"
    done

    # id
    if [ -n "$id" ]; then
      if ! taxonomy_in_list "$id" QUALITY_IDS; then
        fail "id        unknown id '$id' (line ${LINE_OF[$i:id]}) — the ids are taxonomy://QUALITY_DIMENSIONS"
      elif [ -n "${ID_AT[$id]+x}" ]; then
        fail "id        $id appears twice (lines ${ID_AT[$id]} and ${LINE_OF[$i:id]})"
      else
        known=1
        NAMED_ID[$id]=1
      fi
      [ -n "${ID_AT[$id]+x}" ] || ID_AT[$id]="${LINE_OF[$i:id]}"
    fi

    # mode
    base=""
    if [ -n "${LINE_OF[$i:mode]+x}" ]; then
      mode="${VAL[$i:mode]}"
      if [[ "$mode" == n/a* ]]; then
        base="n/a"
        [[ "$mode" =~ ^n/a\ —\ .*[^[:space:]] ]] \
          || fail "mode      $who: mode '$mode' — write it as 'n/a — <reason>'; the reason is required"
      elif [[ "$mode" == *" — "* ]]; then
        fail "mode      $who: mode '$mode' — only n/a takes a reason"
      elif taxonomy_in_list "$mode" QUALITY_MODES; then
        base="$mode"
      else
        fail "mode      $who: unknown mode '$mode' — expected one of: $(taxonomy_join QUALITY_MODES)"
      fi
      [ "$known" = 1 ] && [ -n "$base" ] && MODE_OF[$id]="$mode"
    fi

    # standard
    if [ -n "${LINE_OF[$i:standard]+x}" ]; then
      std="${VAL[$i:standard]}"
      if [ -z "$std" ]; then
        fail "standard  $who: standard is empty — name a pinned standard, write 'none — <reason>', or leave the field out to keep the registry's"
      elif [[ "$std" == none* ]] && ! [[ "$std" =~ ^none\ —\ .*[^[:space:]] ]]; then
        fail "standard  $who: standard '$std' — write it as 'none — <reason>'"
      fi
      [ "$known" = 1 ] && STD_OF[$id]="$std"
    fi

    # threshold
    if [ -n "${LINE_OF[$i:threshold]+x}" ] && [ "$known" = 1 ]; then
      thr="${VAL[$i:threshold]}" unit="${REG_UNIT[$id]}"
      case "$unit" in
        "") fail "threshold $who: threshold '$thr' — the registry gives $id no unit, so there is nothing to measure it in" ;;
        count|ms) [[ "$thr" =~ ^[0-9]+$ ]] || fail "threshold $who: '$thr' is not a $unit (a whole number)" ;;
        ratio) [[ "$thr" =~ ^(0(\.[0-9]+)?|\.[0-9]+|1(\.0+)?)$ ]] || fail "threshold $who: '$thr' is not a ratio (a number from 0 to 1; write 99.9% as 0.999)" ;;
        yes/no) [[ "$thr" == yes || "$thr" == no ]] || fail "threshold $who: '$thr' is not yes or no" ;;
      esac
      THR_OF[$id]="$thr"
    fi

    # cadence
    if [ -n "${LINE_OF[$i:cadence]+x}" ]; then
      taxonomy_in_list "${VAL[$i:cadence]}" QUALITY_CADENCES \
        || fail "cadence   $who: unknown cadence '${VAL[$i:cadence]}' — expected one of: $(taxonomy_join QUALITY_CADENCES)"
      [ "$known" = 1 ] && CAD_OF[$id]="${VAL[$i:cadence]}"
    fi

    # enforce needs a checker
    if [ "$known" = 1 ] && [ "$base" = enforce ] && ! has_checker "$id"; then
      fail "enforce   $id: mode is enforce, and nothing checks it yet (the registry lists no checker) — set it to advise or off until one lands"
    # scheduled: an enforced scheduled dimension needs a generated job that records its reading
    # (docs/quality-programme-design.md § Scheduled readings get a home). The registry's cadence decides whether it applies; the check itself runs once,
    # after the loop, when the file's cadences are all read.
    elif [ "$known" = 1 ] && [ "$base" = enforce ]; then
      case "${REG_CAD[$id]}" in
        nightly|weekly|release) SCHED_ENF+=("$id") ;;
      esac
    fi

    # allow-list: licence-compliance's allow-list, the file's standard or the registry's (docs/quality-programme-design.md § Licence compliance, read from the SBOM)
    if [ "$known" = 1 ] && [ "$id" = licence-compliance ] && { [ "$base" = enforce ] || [ "$base" = advise ]; } \
       && ! licence_allow_parse "${STD_OF[$id]:-${REG_STANDARD[$id]}}"; then
      for e in "${LA_ERRS[@]}"; do fail "allow-list $id: $e"; done
    fi
    # apdex-target: latency's Apdex target, from the file's standard or the registry's (docs/quality-programme-design.md § Latency, read from a declared command)
    if [ "$known" = 1 ] && [ "$id" = latency ] && { [ "$base" = enforce ] || [ "$base" = advise ]; } \
       && ! apdex_t "${STD_OF[$id]:-${REG_STANDARD[$id]}}" > /dev/null; then
      fail "apdex-target  $id: $APDEX_T_ERR"
    fi
  done
fi

# --- scheduled: the scheduled workflow that records an enforced scheduled dimension (docs/quality-programme-design.md § Scheduled readings get a home) -------
# Not under --ci-rows: quality-ci.sh writes and checks that workflow from those rows.
# The workflow half (is the file there, does it run the dimension, does --check pass) asks about
# THIS checkout's .github/workflows, which were generated from this checkout's own
# .sparkle/quality.md. A named file whose text differs from that one is another commit's rules
# (the metadata branch's, handed in as --quality by the CI verdict, commit-guard's `lenses-delivered` check and build's
# Sparkle-files update), and holding this checkout's workflows to it failed every change to the topology:
# the change regenerates its workflows, as the `stale` check asks, and their hash is no longer the other
# file's (bug hunt 2026-11-13, BUG-460). That half is skipped there. A missing or stale workflow
# still shows: no fresh reading reaches the profile, which counts the dimension hollow. The
# cadence half reads the file alone, and always runs.
QT11_HERE=1
if [ "$NAMED" = 1 ] && [ -f .sparkle/quality.md ] \
   && [ "$(tr -d '\r' < "$FILE")" != "$(tr -d '\r' < .sparkle/quality.md)" ]; then
  QT11_HERE=0
fi
if [ "${#SCHED_ENF[@]}" -gt 0 ] && [ "$CIROWS" = 0 ]; then
  QT11_ADV="set it to advise (reported, never blocks) or off"
  ci_rc=0 ci_first=""
  if [ "$QT11_HERE" = 1 ]; then
    ci_out=$(bash "$SCRIPT_DIR/quality-ci.sh" --check ${FILE:+--quality "$FILE"} 2>&1 < /dev/null); ci_rc=$?
    ci_first=$(printf '%s\n' "$ci_out" | tr -d '\r' | grep -m 1 -E '^FAIL|^quality-ci:' | sed 's/^FAIL  //')
  fi
  for id in "${SCHED_ENF[@]}"; do
    cad=${CAD_OF[$id]:-${REG_CAD[$id]}}
    wf=".github/workflows/sparkle-quality-$cad.yml"
    case "$cad" in
      nightly|weekly) ;;
      *) fail "scheduled $id: mode is enforce, the registry runs it ${REG_CAD[$id]}, and its cadence here is $cad: Sparkle generates a job that records a reading only at nightly and weekly, so no reading would ever reach the sparkle-readings branch and --verdict would fail every run — $QT11_ADV"
         continue ;;
    esac
    if [ "$QT11_HERE" = 0 ]; then
      :
    elif [ ! -f "$wf" ]; then
      fail "scheduled $id: mode is enforce at $cad, and there is no $wf to run it and record its reading — run scripts/quality-ci.sh to generate it, or $QT11_ADV"
    elif ! tr -d '\r' < "$wf" | grep -qF "#   runs: $id ("; then
      fail "scheduled $id: mode is enforce at $cad, and $wf does not run it: Sparkle has no script that reads $id on a schedule yet, so no reading would be recorded — $QT11_ADV"
    elif [ "$ci_rc" != 0 ]; then
      fail "scheduled $id: mode is enforce at $cad, and scripts/quality-ci.sh --check does not pass, so the workflow that records it is not the one this topology asks for (${ci_first:-exit $ci_rc}) — run scripts/quality-ci.sh again, or $QT11_ADV"
    fi
  done
fi

# --- report --------------------------------------------------------------------

if [ "${#FAILS[@]}" -gt 0 ]; then
  for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
  printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
  exit 1
fi

if [ -n "$STD_ID" ]; then
  printf '%s\n' "${STD_OF[$STD_ID]:-${REG_STANDARD[$STD_ID]:-}}"
  exit 0
fi

if [ "$EFFECTIVE" = 1 ]; then
  for id in "${REG_ORDER[@]}"; do
    src=default; [ -n "${NAMED_ID[$id]+x}" ] && src=named
    thr="${THR_OF[$id]:-${REG_THR[$id]}}"
    chk="${REG_CHECKER[$id]//[[:space:]]/}"; chk="${chk#[}"; chk="${chk%]}"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "${MODE_OF[$id]:-${REG_MODE[$id]}}" "$src" "${thr:--}" "${chk:--}" "${REG_MODE[$id]}" "${CAD_OF[$id]:-${REG_CAD[$id]}}"
  done
  exit 0
fi

if [ -f "$FILE" ]; then
  if [ "$N" -eq 1 ]; then noun=entry; else noun=entries; fi
  printf 'ok    %s %s in %s: ids, modes, standards and overrides all check\n' "$N" "$noun" "$FILE"
fi
ENF=() ADV=() NA=()
for id in "${REG_ORDER[@]}"; do
  m="${MODE_OF[$id]:-${REG_MODE[$id]}}"
  case "$m" in
    enforce) ENF+=("$id") ;;
    advise) ADV+=("$id") ;;
    n/a*) NA+=("$id ${m#n/a }") ;;
  esac
done
printf 'enforce  %s\n' "${ENF[*]:-(none)}"
[ "${#ADV[@]}" -gt 0 ] && printf 'advise   %s\n' "${ADV[*]}"
for x in ${NA[@]+"${NA[@]}"}; do printf 'n/a      %s\n' "$x"; done
printf '\nVERDICT: PASS\n'
exit 0
