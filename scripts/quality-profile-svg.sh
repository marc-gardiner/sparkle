#!/usr/bin/env bash
# The sparkle profile's pictures (ROADMAP.md Phase 87, Wave 3c item 1b;
# docs/quality-programme-design.md § 22 and § 24).
#
# Draws a radar SVG (nine spokes, one per family, a ring for the targets, the project's shape
# over it) and one drill-down SVG per family, from scripts/quality-profile.sh's --rows output
# and nothing else. It never recomputes a distance or a state: the rows are the contract
# (§ 22), and this draws what they say. scripts/lib/profile-svg.awk holds the drawing.
#
# Usage (from the project root):
#   quality-profile.sh --ref <metadata_branch> --rows | quality-profile-svg.sh - [--out <dir>]
#   quality-profile-svg.sh <rows-file> [--out <dir>]
#     --out   the folder to write into; by default .sparkle/.local/profile/ (gitignored, § 22 D8)
# It writes <dir>/radar.svg and <dir>/family-<family>.svg for each family, and prints each
# path. The same rows give byte-identical files: fixed number formats, no dates, LC_ALL=C.
#
# The rows are checked before anything is written: the field count per row kind, the states,
# modes and distances the row format allows, each dimension and n/a row under its own family's
# row, family names that are slugs (each names a file), and exactly nine families (§ 22 D5).
# Gap rows (the gaps, cheapest to close first; § 63) are checked the same way and drawn
# nowhere: the pictures keep registry order.
# No picture counts, ranks or averages anything: there is no composite score.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = written, 1 = FAIL (the rows break the row format; nothing is written),
# 2 = usage/error (a missing rows file, a folder that cannot be written).

set -uo pipefail
export LC_ALL=C

die() { printf 'quality-profile-svg: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SVG_AWK="$SCRIPT_DIR/lib/profile-svg.awk"

USAGE="usage: quality-profile-svg.sh <rows-file|-> [--out <dir>]"
ROWSF="" OUT=".sparkle/.local/profile"
while [ $# -gt 0 ]; do
  case "$1" in
    --out) [ $# -ge 2 ] || die "--out takes a folder"; OUT="$2"; shift 2 ;;
    -) [ -z "$ROWSF" ] || die "one rows file only. $USAGE"; ROWSF="-"; shift ;;
    -*) die "unknown argument '$1' — the only flag is --out; there is no override. $USAGE" ;;
    *) [ -z "$ROWSF" ] || die "one rows file only. $USAGE"; ROWSF="$1"; shift ;;
  esac
done
[ -n "$ROWSF" ] || die "$USAGE"
[ "$ROWSF" = - ] || [ -f "$ROWSF" ] || die "rows file not found: $ROWSF"
[ -n "$OUT" ] || die "--out takes a folder"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/quality-profile-svg.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -rf "$TMP"' EXIT
if [ "$ROWSF" = - ]; then cat > "$TMP/rows"; else cat -- "$ROWSF" > "$TMP/rows"; fi

# Check first, write after: rows that break the format leave the folder untouched.
awk -v MODE=check -f "$SVG_AWK" "$TMP/rows"; rc=$?
[ "$rc" -eq 0 ] || exit "$rc"
mkdir -p -- "$OUT" 2>/dev/null || die "cannot make the folder: $OUT"
awk -v MODE=draw -v OUT="${OUT%/}" -f "$SVG_AWK" "$TMP/rows" || die "could not write the pictures into $OUT"
exit 0
