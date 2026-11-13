#!/usr/bin/env bash
# Repro cases for scripts/standards-report-check.sh (which heading lines are findings), from wave 3
# of the 2026-11-13 bug hunt. Not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/standards-report
# The fixture helpers are copied from tests/scripts/standards-report-check.test.sh.

. "$(dirname "$0")/gate.sh"

REPO_ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
SRC="$REPO_ROOT/scripts/standards-report-check.sh"
# shellcheck source=../../scripts/lib/lens-block.sh
. "$REPO_ROOT/scripts/lib/lens-block.sh"
LENS12="resource-use fault-tolerance observability operability code-security api-security llm-security readability-complexity structure-drift code-smells naming-glossary process-integrity"
lens_field() {
  local id out=""
  for id in "$@"; do out="${out:+$out,}$id:$(lens_hash_file "$REPO_ROOT/context/lenses/$id.md"):ok"; done
  printf 'lenses=%s' "$out"
}
lens_results() {
  local id k v out=""
  for id in $LENS12; do
    k="${id//-/_}"
    case "$id" in readability-complexity|code-smells|process-integrity|naming-glossary) v=0 ;; *) v=pass ;; esac
    out="${out:+$out, }$k: $v"
  done
  printf -- '- Lens results: {%s}\n' "$out"
}
mk_sr() { R=$(mk_repo); printf 'def greet():\n    return "hi"\n' > "$R/hello.py"; }
put_report() {
  mkdir -p "$1/.git/sparkle-reports/demo"
  cp "$2" "$1/.git/sparkle-reports/demo/agent1.md"
  # shellcheck disable=SC2086  # one lens id per word
  printf '%s\tbuild-standards-agent\tdemo\tsess\t%s\treport=agent1\n' "$(date +%s)" "$(lens_field $LENS12)" \
    >> "$1/.git/sparkle-dispatches.log"
}
report() {
  printf 'STANDARDS CHECK: PASS\n\nSummary:\n- Files Reviewed: 1\n\n%s\n\nSTANDARDS AGENT COMPLETE: PASS\n\nStandards Summary:\n%s\n' "$1" "$2" > "$TEST_TMP/r.md"
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): `### Blocker: …` (no middle dots) is seen as a finding and fails SR3.
# ---------------------------------------------------------------------------------------------
t "control: '### Blocker: eval()…' beside code_security: pass does not pass"
  mk_sr
  report '### Blocker: eval() on request input in hello.py:2' "$(lens_results)"
  put_report "$R" "$TEST_TMP/r.md"
  run_cmd bash "$SRC" "$R" demo
  expect_exit 1

# ---------------------------------------------------------------------------------------------
# BUG-344  scripts/standards-report-check.sh CHECK_AWK, the severity word (about line 205):
#   w = line; sub(/^#+ /, "", w); sub(/^[*_[:space:]]+/, "", w); sub(/[^A-Za-z].*$/, "", w)
#
# The first word is cut at the first byte that is not a letter, after only `*`, `_` and spaces
# are taken off the front. A numbered heading (`### 1. Blocker: …`) or one led by an emoji
# (`### 🔴 Blocker — …`) gives an empty word; with no ` · ` in it the line is skipped as "not a
# finding", so its Blocker is never counted. Beside `code_security: pass`, SR6 sees no Blocker and
# the report agrees with itself: commit-guard C8 passes, and quality-evidence reads code-security
# pass. The same class as BUG-274 (a Blocker filed in another shape, skipped without a word).
# ---------------------------------------------------------------------------------------------
t "BUG-344: '### 1. Blocker: …' beside code_security: pass does not pass"
  if bug_gate "BUG-344"; then
    mk_sr
    report '### 1. Blocker: eval() on request input in hello.py:2' "$(lens_results)"
    put_report "$R" "$TEST_TMP/r.md"
    run_cmd bash "$SRC" "$R" demo
    expect_exit 1
  fi
t "BUG-344: '### 🔴 Blocker — …' beside code_security: pass does not pass"
  if bug_gate "BUG-344"; then
    mk_sr
    report '### 🔴 Blocker — eval() on request input in hello.py:2' "$(lens_results)"
    put_report "$R" "$TEST_TMP/r.md"
    run_cmd bash "$SRC" "$R" demo
    expect_exit 1
  fi
