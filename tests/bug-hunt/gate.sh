# shellcheck shell=bash
# Shared prologue for the 2026-11-13 bug-hunt repro cases (tests/bug-hunt/*.test.sh).
#
# Each gated case asserts the CORRECT behaviour, so it is red until its bug is fixed. They are
# skipped in the ordinary run so `bash tests/run.sh` stays green:
#
#   bash tests/run.sh bug-hunt                    # skips the gated cases (green)
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt  # runs them (red until fixed)
#
# The remediation document is .untracked/bug-hunt-2026-11-13.md. When a bug is fixed, drop its
# `bug_gate` wrapper and move the case beside its siblings in tests/hooks/ or tests/scripts/.
# Delete this folder when the last case has moved.
#
# Every file here keeps at least one case that runs unconditionally (a control asserting the
# neighbouring correct behaviour), or tests/run.sh fails it with "file ran no assertions at all".

# shellcheck source=../lib/assert.sh
. "$ASSERT"

# bug_gate <BUG-id> -- 0 (run the case) when SPARKLE_BUGHUNT=1, else 1 (skip it, saying why).
bug_gate() {
  if [ "${SPARKLE_BUGHUNT:-0}" = "1" ]; then
    return 0
  fi
  printf '  SKIP  %s (unfixed defect, .untracked/bug-hunt-2026-11-13.md -- set SPARKLE_BUGHUNT=1 to run)\n' "$1"
  return 1
}
