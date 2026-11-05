#!/usr/bin/env bash
# Which quality lenses the standards agent reads for this project (ROADMAP.md Phase 87, Wave 2
# item 6; docs/quality-programme-design.md § 16). The stopgap loader, until Phase 56 has the
# build session inject them.
#
# A lens is one dimension's checklist, cut out of agents/build-standards-agent.md into
# context/lenses/<dimension>.md and named as a checker of that dimension in
# context/quality-registry.yaml. This script decides which of them apply, so the agent no
# longer decides what to check: it runs this first, reads exactly the files it lists, and
# copies the list into its report, where a missing lens is visible.
#
# A lens loads when its dimension's effective mode is enforce or advise (the defaults merged
# with the project's .sparkle/quality.md, read through `scripts/quality-topology-check.sh
# --effective`). A lens for an off or n/a dimension is listed as skipped, with the mode.
#
# A dimension that applies only to some surfaces (applies_when other than `always`) loads when
# a fact script says the change has one of them: scripts/api-surface.sh for `api`,
# scripts/llm-surface.sh for `llm` (Wave 2 item 6b), each given the task file and the changed
# files, and its first line is the reason. When every surface's script says no, the lens is
# skipped. A surface with no fact script yet (ui, data-store, ...), or a script that could not
# answer (exit 2), follows Wave 0 § 7: a security dimension (family protects-people-and-data)
# fails closed and loads, every other one fails open and is skipped. Either way the line says so.
#
# Usage:
#   quality-lenses.sh [--quality <quality.md>] [--task <task-file>] [<changed-file>...]
#       --quality is the project's quality.md; left out, the topology check's own default,
#       .sparkle/quality.md in the current directory, or the registry's defaults when there
#       is none. A named file that is missing exits 2. --task and the changed files go to the
#       surface scripts; with neither, no surface can be checked, and § 7 decides.
#
# Output, one line per lens, in registry order, TAB-separated:
#   load <TAB> <lens path> <TAB> <dimension> <TAB> <mode> <TAB> <why>
#   skip <TAB> <lens path> <TAB> <dimension> <TAB> <mode> <TAB> <why>
# An advise lens's findings report and never block (Wave 0 § 5); the agent reads the mode here.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = listed, 1 = the project's quality.md fails its check (nothing listed), 2 = usage/error.

set -uo pipefail

die() { printf 'quality-lenses: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$SCRIPT_DIR/.."
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
REGISTRY="$ROOT/context/quality-registry.yaml"
PARSE_AWK="$SCRIPT_DIR/lib/quality-registry-parse.awk"
LENS_DIR="context/lenses/"

QUALITY=""
TASK=""
FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --quality)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes the path to a quality.md"
      QUALITY="$2"; shift 2 ;;
    --task)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the path to the task file"
      TASK="$2"; shift 2 ;;
    --) shift; FILES+=("$@"); break ;;
    -*) die "unknown argument '$1' — this loader takes --quality <file>, --task <file> and changed files, and has no override flags" ;;
    *) FILES+=("$1"); shift ;;
  esac
done
[ -f "$REGISTRY" ] || die "registry not found: $REGISTRY"

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$eff" >&2
  [ "$rc" -eq 1 ] && { printf 'quality-lenses: FAIL — the project'"'"'s quality.md fails scripts/quality-topology-check.sh; fix it first\n' >&2; exit 1; }
  die "scripts/quality-topology-check.sh could not run (exit $rc)"
fi

# applies_when and family per dimension, straight from the registry (the topology does not
# change either).
declare -A APPLIES FAMILY
while IFS=$'\t' read -r id applies family; do
  APPLIES[$id]="$applies"; FAMILY[$id]="$family"
done < <(awk -f "$PARSE_AWK" "$REGISTRY" | awk -F'\t' '
  $1 == "F" { v[$2, $4] = $5; if ($2 > n) n = $2 }
  END { for (i = 1; i <= n; i++) print v[i, "id"] "\t" v[i, "applies_when"] "\t" v[i, "family"] }')

# surface <name> -- sets SURF_RC (0 yes, 1 no, 2 could not answer, 3 no fact script) and
# SURF_LINE (the script's first line). Each script runs once per loader run.
declare -A SURF_RC_OF SURF_LINE_OF
surface() {
  local s="$1" script out
  case "$s" in
    api) script=api-surface.sh ;;
    llm) script=llm-surface.sh ;;
    *) SURF_RC=3; SURF_LINE=""; return ;;
  esac
  if [ -z "${SURF_RC_OF[$s]+x}" ]; then
    out=$(bash "$SCRIPT_DIR/$script" ${TASK:+--task "$TASK"} "${FILES[@]}" 2>&1 < /dev/null)
    SURF_RC_OF[$s]=$?
    SURF_LINE_OF[$s]=$(printf '%s\n' "$out" | head -n 1 | tr -d '\r')
  fi
  SURF_RC="${SURF_RC_OF[$s]}"; SURF_LINE="${SURF_LINE_OF[$s]}"
  case "$SURF_RC" in 0|1) ;; *) SURF_RC=2 ;; esac
}

while IFS=$'\t' read -r id mode _ _ chk _; do
  [ -n "$id" ] || continue
  for path in ${chk//,/ }; do
    [[ "$path" == "$LENS_DIR"* ]] || continue
    case "$mode" in
      enforce|advise) ;;
      *) printf 'skip\t%s\t%s\t%s\t%s\n' "$path" "$id" "${mode%% *}" "the topology sets it ${mode}"; continue ;;
    esac
    applies="${APPLIES[$id]//[[:space:]\[\]]/}"
    if [ "$applies" = always ]; then
      printf 'load\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "applies always"
      continue
    fi
    yes="" no="" open=""
    for s in ${applies//,/ }; do
      surface "$s"
      case "$SURF_RC" in
        0) yes="$s: $SURF_LINE"; break ;;
        1) no="${no:+$no; }$s: $SURF_LINE" ;;
        2) open="${open:+$open, }$s (its check could not answer: $SURF_LINE)" ;;
        3) open="${open:+$open, }$s (no surface check yet)" ;;
      esac
    done
    if [ -n "$yes" ]; then
      printf 'load\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "$yes"
    elif [ -z "$open" ]; then
      printf 'skip\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "$no"
    elif [ "${FAMILY[$id]}" = protects-people-and-data ]; then
      printf 'load\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "applies to ${applies}; surface uncertain for ${open}, and a security dimension fails closed"
    else
      printf 'skip\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "applies to ${applies}; surface uncertain for ${open}, and a non-security dimension fails open"
    fi
  done
done <<< "$eff"
exit 0
