#!/usr/bin/env bash
# Lists history references and numbered labels in prompt files: "Phase 89", "Wave 3b",
# "ROADMAP.md Phase 18a", "Step 7.4", "§ 46". A prompt is read at run time to be acted on. A
# reference to the project's own past sends an agent to ROADMAP.md or CHANGELOG.md to find out what
# it means, which costs tokens and pulls it off the task, and it explains nothing the sentence next
# to it does not already say. Say what the thing does; the history lives in CHANGELOG.md and docs/.
# A step or section named by a number tells a reader nothing, and nothing checks that it still
# points where it did: name it by its heading ("the standards check", "§ Readings and cadence").
#
# Three rule sets, each read over every line (fenced code blocks and code spans included: a fixed
# example is no reason to number a step or name a roadmap phase).
#
# Roadmap history. A match is a capitalised "Phase" or "Wave" (or "Phases") followed by a
# number, with an optional letter after it ("Phase 18a"). It is a history reference when any of
# these holds:
#   - it is a "Wave": waves are only ever a roadmap's grouping, never a step of a run-time procedure;
#   - its number is 10 or more: a task's own build phases number a handful, the roadmap's number in
#     the hundreds;
#   - the same line, or the line before it, names ROADMAP, CHANGELOG or a design record
#     ("design record", or docs/<name>.md): a phase number beside a pointer to the project's
#     history points at that history, whatever its size.
# Anything else is a task's own build phase and is left alone: "Phase 1: Foundation" in a task
# file, or a build example that reads "Phase 3: guard FAIL". A lowercase "phase 2 of this task" is
# never matched, and neither is "Phase N" with a letter where the number would be.
#
# Numbered phases in c4 and research files. /sparkle:c4 works in levels and the research stage
# in stages, and each has a name (Code, Component, Container, Context; problem framing, fan-out,
# deep probes, synthesis, the adversarial pass, the gate), so in those files any "Phase" plus a
# digit is a label that should be the name, whatever its size. The files are the paths in
# PHASE_NAMED_FILES below: patterns, so a new c4 or research file is covered. This is the
# narrowest rule that holds. A task's own build phases are the user's numbers (they live in
# build, close, reflect, the phase gates and the task template), so the rule is tied to the files
# whose phases got names, not to every "Phase 1" in the plugin; roadmap history anywhere else is
# still caught by the roadmap-history rule.
#
# Step and section numbers, in every file. A capitalised "Step" or "Steps" followed by a digit
# ("Step 7.4", "Step 8a", "Steps 3-5") and a "§" followed by a digit, with or without a space
# ("§ 46", "§8.1"). A lowercase "step 2" and a numbered list are not matched. "Step <digit>" is
# allowed in the files in JOURNEY_FILES below, and only there: a journey's steps are the user's
# own numbers (templates and lenses for writing a project's journey in Step 1, Step 2 order). The
# list names files, not patterns, so a journey step in a new file has to be added on purpose. No
# file is exempt from "§" plus a digit: a citation of an outside document's numbered section
# should name its heading in words.
#
# Only *.md files are read.
#
# Usage:
#   history-ref-guard.sh [--repo <dir>] [<path>...]
#     --repo <dir>   the folder paths are relative to (default: the repo this script is in)
#     <path>         files or folders under it to read. Default: commands agents context templates
#
# Prints one `file:line: Phase 89` (or `Step 7.4`, `§ 46`) per reference (every one on a line),
# then a count. A named path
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

# The numbered-phase rule: the files whose phases have names (c4's levels, research's stages).
PHASE_NAMED_FILES='commands/c4.md|context/c4-*|agents/c4-*|templates/c4-*|context/spec/research.md|context/evidence-brief-contract.md|agents/research-*|templates/deep-research-*|templates/options-analysis-template.md'
# The step-number rule: the files where "Step <digit>" is a journey's own step, not one of Sparkle's.
JOURNEY_FILES='
context/acceptance-criteria-requirements.md
context/spec/design-lenses/uiux.md
context/spec/design-lenses/user-journey.md
templates/e2e-report-template.md
templates/journey-template.md
'

phase_named() {
  local pat pats
  IFS='|' read -ra pats <<< "$PHASE_NAMED_FILES"   # split on |; an array, so nothing globs against the cwd
  for pat in "${pats[@]}"; do
    # shellcheck disable=SC2254
    case "$1" in $pat) return 0 ;; esac
  done
  return 1
}

journey_file() {
  case "$JOURNEY_FILES" in *"
$1
"*) return 0 ;; esac
  return 1
}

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
  strict=0; phase_named "$rel" && strict=1
  stepok=0; journey_file "$rel" && stepok=1
  out=$(awk -v rel="$rel" -v strict="$strict" -v stepok="$stepok" '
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
        else if (strict) printf "%s:%d: %s\n", rel, NR, tok
      }
      rest = line
      while (!stepok && match(rest, /Steps? [0-9]+[a-z]?/)) {
        tok = substr(rest, RSTART, RLENGTH)
        pre = (RSTART > 1) ? substr(rest, RSTART - 1, 1) : " "
        post = substr(rest, RSTART + RLENGTH, 1)
        rest = substr(rest, RSTART + RLENGTH)
        if (post ~ /[[:alnum:]_]/ || pre ~ /[[:alnum:]_]/) continue
        printf "%s:%d: %s\n", rel, NR, tok
      }
      rest = line
      while (match(rest, /§ ?[0-9]+/)) {
        printf "%s:%d: %s\n", rel, NR, substr(rest, RSTART, RLENGTH)
        rest = substr(rest, RSTART + RLENGTH)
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
  printf 'history-ref-guard: %d reference(s): say what the thing does, not which roadmap phase built it, and name a step or section, do not number it\n' "$TOTAL"
  exit 1
fi
printf 'history-ref-guard: 0 reference(s)\n'
exit 0
