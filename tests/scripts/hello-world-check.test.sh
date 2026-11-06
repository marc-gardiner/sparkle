#!/usr/bin/env bash
# Tests for scripts/hello-world-check.sh's own preamble: the tool lookups it does before it
# hands over to benchmark/smoke.py. The smoke run itself needs a logged-in `claude` and is run
# by hand (benchmark/README.md); every case here stubs it out.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/hello-world-check.sh"

# stub_bin <dir> <name> <body> -- an executable shell script <dir>/<name>.
stub_bin() {
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

STORE_ALIAS='echo "Python was not found; run without arguments to install from the Microsoft Store" >&2; exit 9009'
# A `python` that runs as Python 3 for the lookup's check, and otherwise says what it was asked
# to run instead of running the smoke harness.
FAKE_PY='case "$1" in -c) exit 0 ;; esac; echo "PY-RAN $*"'

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-212: the script ran `python3` with no check. On Windows that is often the Store alias,
# which prints "Python was not found" while a working `python` is installed. It now uses the
# first interpreter that runs as Python 3, as scripts/closeout-usage.sh does (BUG-204).

t "BUG-212: a python3 that is the Store alias falls through to a working python"
  sb="$TEST_TMP/hw-store"
  stub_bin "$sb" claude 'exit 0'
  stub_bin "$sb" python3 "$STORE_ALIAS"
  stub_bin "$sb" python "$FAKE_PY"
  OUTPUT=$(PATH="$sb:$PATH" bash "$GUARD" 2>&1); STATUS=$?
  expect_exit 0
  expect_no_out "Python was not found"
  expect_out "PY-RAN"
  expect_out "benchmark/smoke.py"

t "BUG-212: with no interpreter that runs, it stops with a usage error that says so"
  sb="$TEST_TMP/hw-none"
  stub_bin "$sb" claude 'exit 0'
  stub_bin "$sb" python3 "$STORE_ALIAS"
  stub_bin "$sb" python "$STORE_ALIAS"
  OUTPUT=$(PATH="$sb:$PATH" bash "$GUARD" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "Python 3 not found"

t "BUG-212 control: with no claude CLI it stops before any Python runs"
  sb="$TEST_TMP/hw-noclaude"
  stub_bin "$sb" claude 'exit 0'
  rm "$sb/claude"
  stub_bin "$sb" python3 "$FAKE_PY"
  # PATH without the real claude: the stub dir, then git's and bash's own directories.
  OUTPUT=$(PATH="$sb:$(bin_dir_of git):$(bin_dir_of bash):/usr/bin:/bin" bash "$GUARD" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "'claude' CLI not found"
  expect_no_out "PY-RAN"
