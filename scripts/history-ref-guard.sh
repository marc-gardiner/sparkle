#!/usr/bin/env bash
# Lists history references in prompt files: "Phase 89", "Wave 3b", "ROADMAP.md Phase 18a". A
# prompt is read at run time to be acted on. A reference to the project's own past sends an agent
# to ROADMAP.md or CHANGELOG.md to find out what it means, which costs tokens and pulls it off the
# task, and it explains nothing the sentence next to it does not already say. Say what the thing
# does; the history lives in CHANGELOG.md and docs/.
#
# What counts. A match is a capitalised "Phase" or "Wave" (or "Phases") followed by a number, with
# an optional letter after it ("Phase 18a"). It is a history reference when any of these holds:
#   - it is a "Wave": waves are only ever a roadmap's grouping, never a step of a run-time procedure;
#   - its number is 10 or more: a procedure's own phases (a build's phases, /sparkle:c4's levels,
#     the research stages) number a handful, the roadmap's number in the hundreds;
#   - the same line, or the line before it, names ROADMAP, CHANGELOG or a design record
#     ("design record", or docs/<name>.md): a phase number beside a pointer to the project's
#     history points at that history, whatever its size.
# Anything else is one of the procedure's own phases and is left alone: "Phase 2: Component Level"
# in /sparkle:c4, "Phase 3 adversarial pass" in the research stage, or a build example that reads
# "Phase 3: guard FAIL". A lowercase "phase 2 of this task" is never matched, and neither is
# "Phase N" with a letter where the number would be.
# Fenced code blocks and code spans are read too: a fixed example is no reason to name a roadmap
# phase, and the rule above already lets a procedure's own phase through.
#
# Only *.md files are read.
#
# Usage:
#   history-ref-guard.sh [--repo <dir>] [<path>...]
#     --repo <dir>   the folder paths are relative to (default: the repo this script is in)
#     <path>         files or folders under it to read. Default: commands agents context templates
#
# Prints one `file:line: Phase 89` per reference (every one on a line), then a count. A named path
# that is not there is a typo, not "no findings", and exits 2.
# Exit 0 = no history reference, 1 = found, 2 = usage/error. No override flag.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
die() { printf 'history-ref-guard: %s\n' "$1" >&2; exit 2; }

REPO="$SCRIPT_DIR/.."
PATHS=()
DEFAULT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO="$2"; shift 2 ;;
    --) shift; PATHS+=("$@"); break ;;
    -*) die "unknown flag '$1' -- this check has no override flag" ;;
    *) PATHS+=("$1"); shift ;;
  esac
done

[ -d "$REPO" ] || die "no such directory: $REPO"
ROOT=$(cd "$REPO" && pwd)
[ ${#PATHS[@]} -gt 0 ] || { PATHS=(commands agents context templates); DEFAULT=1; }

FILES=$(mktemp "${TMPDIR:-/tmp}/history-files.XXXXXX") || die "cannot make a scratch file"
trap 'rm -f "$FILES"' EXIT

for p in "${PATHS[@]}"; do
  if [ -d "$ROOT/$p" ]; then
    find "$ROOT/$p" -type f -name '*.md' | sed "s,^$ROOT/,," >> "$FILES"
  elif [ -f "$ROOT/$p" ]; then
    printf '%s\n' "$p" >> "$FILES"
  elif [ "$DEFAULT" = 1 ]; then
    continue   # a default folder this repo does not have is not an error; one the caller named is
  else
    die "no such file or folder: $p"
  fi
done
LC_ALL=C sort -u "$FILES" -o "$FILES"

TOTAL=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  out=$(awk -v rel="$rel" '
    {
      line = $0
      near = line " " prev
      pointer = (near ~ /ROADMAP|CHANGELOG|design record|docs\/[A-Za-z0-9_.-]+\.md/)
      rest = line
      while (match(rest, /(Phases?|Wave) [0-9]+[a-z]?/)) {
        tok = substr(rest, RSTART, RLENGTH)
        pre = (RSTART > 1) ? substr(rest, RSTART - 1, 1) : " "
        post = substr(rest, RSTART + RLENGTH, 1)
        rest = substr(rest, RSTART + RLENGTH)
        if (pre ~ /[A-Za-z0-9_]/ || post ~ /[A-Za-z0-9_]/) continue
        num = tok; sub(/^[A-Za-z]+ /, "", num); sub(/[a-z]$/, "", num)
        if (tok ~ /^Wave/ || num + 0 >= 10 || pointer) printf "%s:%d: %s\n", rel, NR, tok
      }
      prev = line
    }
  ' "$ROOT/$rel")
  if [ -n "$out" ]; then
    printf '%s\n' "$out"
    TOTAL=$((TOTAL + $(printf '%s\n' "$out" | wc -l)))
  fi
done < "$FILES"

if [ "$TOTAL" -gt 0 ]; then
  printf 'history-ref-guard: %d reference(s): say what the thing does, not which roadmap phase built it\n' "$TOTAL"
  exit 1
fi
printf 'history-ref-guard: 0 reference(s)\n'
exit 0
