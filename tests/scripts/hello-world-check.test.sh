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

# --- the fixture's approved graph -----------------------------------------------------------
# The run starts at `/sparkle:spec hello-world-greeting-arg`, which resolves its slug from the
# graph the fixture ships (commands/spec.md § Route by what was asked), so that graph must be one Scout's gate
# accepts, and its task must keep `spec`. The gate re-measures the task's files (the `measured` check), so an edit
# to hello.py, test_hello.py or a file that names them moves the numbers and fails here.
FIXTURE="$(cd "$(dirname "$ASSERT")/../.." && pwd)/benchmark/fixtures/hello-world"
GRAPH_CHECK="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/scout-graph-check.sh"
GRAPH=".sparkle/roadmap/hello-world-greeting.md"

# stage_fixture <name> -- the fixture copied into a committed repository, the way
# benchmark/harness.py stages it. Sets SUT.
stage_fixture() {
  SUT="$TEST_TMP/$1"
  mkdir -p "$SUT"
  cp -R "$FIXTURE/." "$SUT/"
  git -C "$SUT" init -q
  git -C "$SUT" config user.email "test@example.invalid"
  git -C "$SUT" config user.name "Sparkle Test"
  git -C "$SUT" config commit.gpgsign false
  git -C "$SUT" config core.autocrlf false
  git -C "$SUT" add -A
  git -C "$SUT" commit -qm "pinned hello-world baseline"
}

t "the fixture's graph passes Scout's gate as shipped"
  stage_fixture hw-graph
  OUTPUT=$(bash "$GRAPH_CHECK" --root "$SUT" "$SUT/$GRAPH" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "VERDICT: PASS"

t "the fixture's one task keeps spec, so /sparkle:spec has a task to specify"
  OUTPUT=$(awk '/^    steps:/ || /^    dropped:/' "$FIXTURE/$GRAPH")
  expect_out "steps: [spec, build"
  expect_out "dropped: []"

# The two places the default run is answered (benchmark/harness.py's `resolutions`): a headless
# `spec` and a headless `build` each end with a DECISION_NEEDED line the harness recognises.
COMMANDS_DIR="$(cd "$(dirname "$ASSERT")/../.." && pwd)/commands"

t "spec ends a headless run with DECISION_NEEDED so the harness can approve the specification"
  OUTPUT=$(tr -d '\r' < "$COMMANDS_DIR/spec.md")
  expect_out "DECISION_NEEDED: approve specification"

t "build ends a headless run at its phase gate with DECISION_NEEDED so the harness can approve the phase"
  OUTPUT=$(tr -d '\r' < "$COMMANDS_DIR/build.md")
  expect_out "DECISION_NEEDED: approve phase <N>"

t "the fixture's graph names the task the harness drives by default"
  OUTPUT=$(grep -c '^  - slug: hello-world-greeting-arg$' "$FIXTURE/$GRAPH")
  expect_out "1"

t "control: a change to hello.py moves the measurement and the gate says so (the `measured` check)"
  stage_fixture hw-drift
  printf '\n# a comment that changes the size\n' >> "$SUT/hello.py"
  git -C "$SUT" commit -qam "drift"
  OUTPUT=$(bash "$GRAPH_CHECK" --root "$SUT" "$SUT/$GRAPH" 2>&1); STATUS=$?
  expect_exit 1
  expect_out "FAIL  measured "
