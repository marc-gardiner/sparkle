#!/usr/bin/env bash
# Mutation check for the 2026-09-27 bug hunt (ROADMAP.md Phase 86).
#
# A regression test is only evidence if it goes red when the fix is taken away.
# For every fix this hunt shipped, this script builds a throwaway copy of the
# tree at HEAD, applies one MUTANT, runs the tests that are supposed to guard
# it, and requires them to FAIL:
#
#   revert   the fixed file(s) restored to the pre-fix base — the bug itself.
#   mutant   a one-line change to the fix — the test must pin the fix's
#            behaviour, not merely the absence of the old code.
#
# Mutants live in phase86-mutants.tsv beside this file, one edit per row:
#
#   <id> TAB <file> TAB <old text> TAB <new text> TAB <filter>
#
# Rows sharing an id are applied together. <new> of `<REVERT>` restores <file>
# from the base ref; `<EMPTY>` deletes <old> (a TAB is IFS whitespace, so an
# empty field cannot be written as nothing between two TABs). <old> must occur in the file (the first occurrence is
# replaced) or the mutant is reported INVALID rather than silently "killed".
# <filter> is a tests/run.sh path filter, or `py:<pytest -k expression>` for
# tests/python/test_bughunt_phase86.py.
#
# Not a *.test.sh on purpose: it copies the tree once per mutant and takes a few
# minutes, so it is run by hand when a fix or its test changes, not on every run.
#
#   bash tests/bug-hunt/phase86-mutants.sh [base-ref] [id-filter]
#
# Exit 0 when every mutant is killed and the unmutated copy passes every filter.

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SPEC="$ROOT/tests/bug-hunt/phase86-mutants.tsv"
BASE="${1:-$(git -C "$ROOT" merge-base HEAD origin/main 2>/dev/null)}"
ONLY="${2:-}"
PY="${PYTHON:-python3}"
PYTEST="${PYTEST:-pytest}"
[ -n "$BASE" ] || { echo "phase86-mutants: pass a base ref (the commit before the fixes)" >&2; exit 2; }

WORK=$(mktemp -d "${TMPDIR:-/tmp}/phase86-mutants.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

fresh_copy() {  # fresh_copy <dir>
  rm -rf "$1"; mkdir -p "$1"
  git -C "$ROOT" archive HEAD | tar -x -C "$1"
}

run_filter() {  # run_filter <tree> <filter>
  local tree="$1" filter="$2"
  case "$filter" in
    py:*) (cd "$tree" && "$PYTEST" -q tests/python/test_bughunt_phase86.py -k "${filter#py:}" >/dev/null 2>&1) ;;
    *)    (cd "$tree" && bash tests/run.sh "$filter" >/dev/null 2>&1) ;;
  esac
}

apply_edit() {  # apply_edit <tree> <file> <old> <new>
  local tree="$1" file="$2" old="$3" new="$4"
  if [ "$new" = "<REVERT>" ]; then
    git -C "$ROOT" show "$BASE:$file" > "$tree/$file" 2>/dev/null
    return
  fi
  [ "$new" = "<EMPTY>" ] && new=""
  "$PY" - "$tree/$file" "$old" "$new" <<'PYEOF'
import sys
path, old, new = sys.argv[1:4]
with open(path, encoding="utf-8", newline="") as f:
    s = f.read()
if old not in s:
    sys.exit(3)
with open(path, "w", encoding="utf-8", newline="") as f:
    f.write(s.replace(old, new, 1))
PYEOF
}

ids=$(grep -v '^#' "$SPEC" | grep -v '^[[:space:]]*$' | cut -f1 | awk '!seen[$0]++')
[ -n "$ONLY" ] && ids=$(printf '%s\n' "$ids" | grep -- "$ONLY")

# The unmutated tree must pass every filter first, or a "kill" proves nothing.
echo "baseline: every filter green on an unmutated copy of HEAD"
fresh_copy "$WORK/base"
bad=0
while IFS= read -r filter; do
  if run_filter "$WORK/base" "$filter"; then printf '  ok     %s\n' "$filter"
  else printf '  RED    %s  (baseline is not green)\n' "$filter"; bad=1; fi
done < <(grep -v '^#' "$SPEC" | grep -v '^[[:space:]]*$' | cut -f5 | sort -u)
[ "$bad" -eq 0 ] || { echo "phase86-mutants: baseline is red — fix that first"; exit 1; }

killed=0; survived=0; invalid=0
echo
echo "mutants"
for id in $ids; do
  tree="$WORK/m"
  fresh_copy "$tree"
  filter=""; ok=1
  while IFS=$'\t' read -r rid file old new rfilter; do
    [ "$rid" = "$id" ] || continue
    filter="$rfilter"
    apply_edit "$tree" "$file" "$old" "$new" || ok=0
  done < <(grep -v '^#' "$SPEC")
  if [ "$ok" -eq 0 ]; then
    printf '  INVALID   %s (an <old> text was not found)\n' "$id"; invalid=$((invalid + 1)); continue
  fi
  if run_filter "$tree" "$filter"; then
    printf '  SURVIVED  %s  [%s]\n' "$id" "$filter"; survived=$((survived + 1))
  else
    printf '  killed    %s  [%s]\n' "$id" "$filter"; killed=$((killed + 1))
  fi
done

echo
echo "phase86-mutants: $killed killed, $survived survived, $invalid invalid"
[ "$survived" -eq 0 ] && [ "$invalid" -eq 0 ]
