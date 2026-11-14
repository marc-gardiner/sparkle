# shellcheck shell=bash
# What counts as a source file, and what counts as a test. Sourced, not run.
#
# Both rules are stated here rather than inferred, because a measurement whose
# definition drifts is not comparable across entries. scripts/structure-scan.sh
# (file size and imports) and scripts/testability-scan.sh (a changed source file with no
# test) both read them, so the two readings talk about the same files.
#
# NOTE on test classification: scripts/commit-guard.sh deliberately does NOT classify
# files by type, because that classification was being used as a GATE (the removed C2
# check) and a gate that misfires on a naming convention is worse than no gate. Here
# the same classification is advisory measurement, never a pass/fail, so the trade is
# different: a misclassified file skews a ratio by a little, and blocks nothing.
#
#   is_source <path>   exit 0 when the path has a source extension
#   is_test <path>     exit 0 when the path is a test file: one under a test/, tests/, spec/,
#                      specs/ or __tests__/ folder at any depth, or named test_*, *_test.*,
#                      *_spec.*, *.test.*, *.spec.*, *Test.*, *Tests.* or *Spec.scala
#
# .vue (a single-file component), .mts and .cts (ES-module and CommonJS TypeScript) were missing,
# so a Vue component grown past the line limit was never measured and readability-complexity
# read it as met (bug hunt 2026-11-07, BUG-272). TypeScript and Vue are Sparkle's target stack.
is_source() {
  case "$1" in
    *.vue|*.mts|*.cts) return 0 ;;
    *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.py|*.go|*.rs|*.java|*.kt|*.rb|*.php|*.cs\
    |*.swift|*.scala|*.clj|*.ex|*.exs|*.erl|*.c|*.cc|*.cpp|*.h|*.hpp|*.m|*.sh|*.bash) return 0 ;;
  esac
  return 1
}

# is_test is the one answer to "is this a test" (scripts/lib/stem-match.sh's is_test_path calls
# it). The folder rule matches at any depth, and the name rule runs on the file name alone. It
# used to run on the whole path, so test_*.py matched only at the repository root and a C#
# *Test.cs not at all: a pytest file beside its code was measured as an untested source file, and
# a large one as an over-long source file (bug hunt 2026-11-13, BUG-303 and BUG-304).
is_test() {
  local base="${1##*/}"
  case "/$1" in
    */test/*|*/tests/*|*/spec/*|*/specs/*|*/__tests__/*) return 0 ;;
  esac
  case "$base" in
    test_*|*_test.*|*_spec.*|*.test.*|*.spec.*|*Test.*|*Tests.*|*Spec.scala) return 0 ;;
  esac
  return 1
}
