# shellcheck shell=bash
# The name-stem match: which tracked files refer to a file by name, and which of those are tests.
# Sourced, not run. scripts/scout-measure.sh counts a task's dependents and tests with it, and
# scripts/testability-scan.sh asks it whether a changed source file has a test of its own, so the
# two agree on what "has a test" means. One rule for every language, on purpose: a per-language
# parser in bash would be a third copy of logic that already drifts.
#
#   is_test_path <path>        exit 0 when the path is a test file: one under a test/, tests/,
#                              spec/ or __tests__/ directory, or named test_*, *_test.*, *.test.*,
#                              *.spec.*, *Test.* or *Tests.*
#   stem_of <path>             the name a dependent would use to refer to the file: the basename
#                              without its last extension; a generic stem (index, main, mod,
#                              __init__, init) is replaced by its directory's name
#   stem_hits <root> <stem> [--untracked]
#                              the files under <root> that contain <stem> as a whole word, NUL
#                              separated (a path with spaces or newlines stays one record). This
#                              is a name match, not a parse: it over-counts a common name and
#                              misses a dynamic import. Tracked files only, unless --untracked,
#                              which adds files git does not track yet (a test the phase just
#                              wrote). Nothing found is no output and exit 0, not an error.

is_test_path() {
  local p="$1" base="${1##*/}"
  case "/$p" in
    */test/*|*/tests/*|*/spec/*|*/__tests__/*) return 0 ;;
  esac
  case "$base" in
    test_*|*_test.*|*.test.*|*.spec.*|*Test.*|*Tests.*) return 0 ;;
  esac
  return 1
}

stem_of() {
  local p="$1" base stem dir
  base="${p##*/}"
  stem="${base%.*}"
  [ -n "$stem" ] || stem="$base"     # a dotfile such as .env
  case "$stem" in
    index|main|mod|__init__|init)
      dir="${p%/*}"
      if [ "$dir" != "$p" ] && [ -n "$dir" ]; then
        stem="${dir##*/}"
      fi ;;
  esac
  printf '%s' "$stem"
}

stem_hits() {
  local root="$1" stem="$2" extra=()
  [ "${3:-}" != --untracked ] || extra=(--untracked)
  # -z keeps a path with spaces or newlines as one record. git grep exits 1 when nothing matches.
  git -C "$root" grep -z -l -w -F -I "${extra[@]+"${extra[@]}"}" -e "$stem" -- . 2>/dev/null || true
}
