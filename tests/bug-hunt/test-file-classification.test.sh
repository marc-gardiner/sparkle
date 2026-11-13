#!/usr/bin/env bash
# Repro cases for the "is this a test file" rule that testability (scripts/testability-scan.sh)
# and readability-complexity (scripts/structure-scan.sh --per-file) both read through
# scripts/lib/source-files.sh's is_test. Found by the 2026-11-13 bug hunt; not fixed yet.
# Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TSCAN="$ROOT/scripts/testability-scan.sh"
SSCAN="$ROOT/scripts/structure-scan.sh"

# ---------------------------------------------------------------------------------------------
# Control (runs always): a test under tests/ is not measured by either scan.
# ---------------------------------------------------------------------------------------------
t "control: tests/test_cart.py is not measured by testability-scan"
  RC=$(mk_repo)
  mkdir -p "$RC/tests"; printf 'def test_total():\n    assert 1\n' > "$RC/tests/test_cart.py"
  OUTPUT=$(bash "$TSCAN" "$RC" -- tests/test_cart.py 2>&1); STATUS=$?
  expect_exit 0
  expect_out "FILES_MEASURED=0"

# ---------------------------------------------------------------------------------------------
# BUG-303  scripts/lib/source-files.sh is_test (line ~33) vs scripts/lib/stem-match.sh
#          is_test_path (line ~22), as scripts/testability-scan.sh uses them (lines ~67-75)
#
# testability-scan skips a changed file with is_test, then counts a file's tests with
# is_test_path: two different answers to "is this a test". is_test matches `test_*.py` only at
# the repository root (the pattern is on the whole path) and `*Test.java`/`*Tests.cs` but not
# a C# `*Test.cs`, so a pytest file beside its code (app/test_cart.py) and an xUnit
# CartServiceTest.cs in a Cart.Tests project are measured as SOURCE files. Nothing else names
# them, so each reads as "a changed source file with no test": UNTESTED_FILES rises by one per
# new test, and an enforced testability (threshold 0) fails the phase for adding tests.
# ---------------------------------------------------------------------------------------------
t "BUG-303: testability-scan does not measure a pytest file beside its code, or a C# *Test.cs"
  if bug_gate "BUG-303"; then
    R1=$(mk_repo)
    mkdir -p "$R1/app" "$R1/src/Cart.Tests"
    printf 'def test_total():\n    assert 1\n' > "$R1/app/test_cart.py"
    printf 'public class CartServiceTest {}\n' > "$R1/src/Cart.Tests/CartServiceTest.cs"
    git -C "$R1" add -A
    OUTPUT=$(bash "$TSCAN" "$R1" -- app/test_cart.py src/Cart.Tests/CartServiceTest.cs 2>&1); STATUS=$?
    expect_exit 0
    expect_out "UNTESTED_FILES=0"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-304  scripts/structure-scan.sh --per-file, the same is_test (scripts/lib/source-files.sh)
#
# structure-scan's header says a test file is not measured. A 1,200-line pytest file under
# tests/ is not; the same file beside its code (app/test_cart.py) is measured as a source file
# over the 500-line limit, and readability-complexity counts it (COUNTED_FILES=1, exit 1).
# ---------------------------------------------------------------------------------------------
t "BUG-304: structure-scan --per-file does not measure a large pytest file beside its code"
  if bug_gate "BUG-304"; then
    R2=$(mk_repo)
    mkdir -p "$R2/app"
    awk 'BEGIN { for (i = 1; i <= 1200; i++) printf "def test_%d():\n", i }' > "$R2/app/test_cart.py"
    git -C "$R2" add -A; git -C "$R2" commit -qm "a big colocated test"
    OUTPUT=$(bash "$SSCAN" "$R2" --per-file HEAD~1 -- app/test_cart.py 2>&1); STATUS=$?
    expect_exit 0
    expect_out "COUNTED_FILES=0"
  fi
