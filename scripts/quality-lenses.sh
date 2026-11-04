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
# A dimension that applies only to some surfaces (applies_when other than `always`) follows
# Wave 0 § 7 until the surface facts are wired in (Wave 2 item 6b): a security dimension
# (family protects-people-and-data) fails closed and loads, every other one fails open and is
# skipped. Either way the line says so.
#
# Usage:
#   quality-lenses.sh [--quality <quality.md>]
#       --quality is the project's quality.md; left out, the topology check's own default,
#       .sparkle/quality.md in the current directory, or the registry's defaults when there
#       is none. A named file that is missing exits 2.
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
while [ $# -gt 0 ]; do
  case "$1" in
    --quality)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes the path to a quality.md"
      QUALITY="$2"; shift 2 ;;
    *) die "unknown argument '$1' — this loader takes --quality <file> and has no override flags" ;;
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
    elif [ "${FAMILY[$id]}" = protects-people-and-data ]; then
      printf 'load\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "applies to ${applies}; surface not checked yet, and a security dimension fails closed"
    else
      printf 'skip\t%s\t%s\t%s\t%s\n' "$path" "$id" "$mode" "applies to ${applies}; surface not checked yet, and a non-security dimension fails open"
    fi
  done
done <<< "$eff"
exit 0
