#!/usr/bin/env bash
# testability's reading: which changed source files have no test of their own.
#
# A change is easy to check when each source file it touches has a test that names it. This
# counts the changed source files that have none. It is a name match, the same one
# scripts/scout-measure.sh uses for its `tests` column (scripts/lib/stem-match.sh): a test
# file is one that contains the source file's name stem as a whole word. It does not run any
# test, and it does not say a test is good: test-effectiveness (mutation and edge cases) and
# diff-coverage (changed lines a test ran) answer that. This answers only "is there a test to
# run at all".
#
# Usage:
#   testability-scan.sh <repo> [--] <path>...
#     <repo>    a git worktree
#     <path>    a changed file, relative to <repo>. Only a source file that is not a test and
#               still exists is measured (scripts/lib/source-files.sh, the rule
#               scripts/structure-scan.sh --per-file uses); anything else is left out.
#
# Tracked files and files git does not track yet are both searched: the phase's own new test
# is not committed when this runs.
#
# Output, in this order:
#   FILES_MEASURED=<n>  UNTESTED_FILES=<n>
#   FILE=<enc path> tests:<n>
# one FILE line per measured file, in the order given; the path is percent-encoded the way
# structure-scan.sh writes it (`%`, space, `|`, TAB and newline as %25 %20 %7C %09 %0A).
# Exit 0 = every measured file has a test (or none was measured), 1 = at least one has none (a
# reading, not a gate: the caller checks this against UNTESTED_FILES), 2 = usage/error.

set -o pipefail

die() { printf 'testability-scan: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/source-files.sh
. "$SCRIPT_DIR/lib/source-files.sh"
# shellcheck source=lib/stem-match.sh
. "$SCRIPT_DIR/lib/stem-match.sh"

REPO=""; PATHS=(); ENDOPTS=0
for a in "$@"; do
  if [ "$ENDOPTS" = 0 ]; then
    case "$a" in
      --) ENDOPTS=1; continue ;;
      -*) die "unknown flag '$a' — usage: testability-scan.sh <repo> [--] <path>..." ;;
    esac
  fi
  if [ -z "$REPO" ]; then REPO="$a"; else PATHS+=("$a"); fi
done
[ -n "$REPO" ] || die "usage: testability-scan.sh <repo> [--] <path>..."
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || die "not a git worktree: $REPO"

enc() {
  local s="$1"
  s=${s//\%/%25}; s=${s// /%20}; s=${s//|/%7C}; s=${s//$'\t'/%09}; s=${s//$'\n'/%0A}
  printf '%s' "$s"
}

measured=0; untested=0; file_lines=""
for f in ${PATHS[@]+"${PATHS[@]}"}; do
  f="${f#./}"
  [ -n "$f" ] || continue
  is_source "$f" || continue
  is_test "$f" && continue
  [ -f "$REPO/$f" ] || continue          # deleted: nothing to test
  stem=$(stem_of "$f")
  n=0
  while IFS= read -r -d '' hit; do
    [ "$hit" = "$f" ] && continue
    # A test file by scout-measure's rule, so this and its `tests` column agree.
    if is_test_path "$hit"; then n=$((n + 1)); fi
  done < <(stem_hits "$REPO" "$stem" --untracked)
  measured=$((measured + 1))
  [ "$n" -gt 0 ] || untested=$((untested + 1))
  file_lines="${file_lines}FILE=$(enc "$f") tests:$n"$'\n'
done

echo "FILES_MEASURED=$measured"
echo "UNTESTED_FILES=$untested"
printf '%s' "$file_lines"
[ "$untested" -eq 0 ] || exit 1
exit 0
