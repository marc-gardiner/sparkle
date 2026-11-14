#!/usr/bin/env bash
# Tests for scripts/spec-gate.sh (ROADMAP.md Phase 18a — the nsm-validate gate).
#
# `nsm-validate` is stubbed on PATH, so CI needs no Story Complete install. The
# stub logs its arguments, prints what it is told to, and exits with the code it
# is told to — which is all the gate reads. The universe it validates is a real
# one, copied from Story Complete (tests/fixtures/story-complete/README.md), so
# the node count runs against a real directory layout.
#
# PATH is pinned to "<stub dir>:/usr/bin:/bin" so a real nsm-validate installed
# elsewhere can never answer in place of the stub (tests/README.md § Platforms).
# Every tool the gate itself uses (grep, sed, find, tr, head) lives in /usr/bin on
# both the Linux runner and Git Bash.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

FIXTURE="$(cd "$(dirname "$ASSERT")/../fixtures/story-complete/plausible" && pwd)"

# mk_project [config line] — a project root whose sparkle-config.md carries the
# given line under a Story Complete heading. No argument: no key at all.
mk_project() {
  local d
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mkdir -p "$d/.sparkle"
  printf '%s\n' "# Project Configuration" "" "## Scout" "" \
    "- **context_budget_sonnet**: 400000" "" "## Story Complete" "" "${1:-}" \
    > "$d/.sparkle/sparkle-config.md"
  printf '%s' "$d"
}

# add_universe <project> <rel-path> — the real fixture universe at <rel-path>.
add_universe() {
  mkdir -p "$1/$(dirname "$2")"
  cp -r "$FIXTURE" "$1/$2"
}

# mk_stub <exit code> <output> — a directory holding an nsm-validate stub. Every
# call appends its arguments to <dir>/calls, so a case can prove the gate did, or
# did not, run the validator.
mk_stub() {
  local d
  d=$(mktemp -d "$TEST_TMP/bin.XXXXXX")
  cat > "$d/nsm-validate" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$d/calls"
printf '%s\n' "$2"
exit $1
EOF
  chmod +x "$d/nsm-validate"
  printf '%s' "$d"
}

# run_gate <stub dir> <args>... — sets STATUS and OUTPUT.
run_gate() {
  local bin="$1"; shift
  OUTPUT=$(PATH="$bin:/usr/bin:/bin" "$BASH" "$SPEC_GATE" "$@" 2>&1); STATUS=$?
}

expect_not_called() {
  if [ -e "$1/calls" ]; then
    _no "expected nsm-validate NOT to run, but it was called with: $(cat "$1/calls")"
  else
    _ok
  fi
}

expect_called_with() {
  if [ -e "$1/calls" ] && grep -qF -- "$2" "$1/calls"; then
    _ok
  else
    _no "expected nsm-validate to be called with: $2 (calls: $(cat "$1/calls" 2>/dev/null || echo none))"
  fi
}

PASS_OUT="Pass 1: PASS
Overall: PASS"

# --- opt-in: a project with no universe key behaves exactly as before ---------

t "no universe_path key: spec n/a, exit 0, validator never runs"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: n/a"
  expect_not_called "$S"

t "empty universe_path (the template default): spec n/a, exit 0"
  P=$(mk_project "- **universe_path**:            # off when empty")
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: n/a"
  expect_not_called "$S"

t "the shipped sparkle-config template, as /sparkle:ignite copies it: spec n/a, exit 0"
  # A project that runs ignite and never touches the key must stay opted out.
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --config "$(dirname "$ASSERT")/../../templates/sparkle-config-template.md" "$P"
  expect_exit 0
  expect_out "spec: n/a"
  expect_not_called "$S"

t "no sparkle-config.md at all: spec n/a, exit 0"
  P=$(mktemp -d "$TEST_TMP/bare.XXXXXX")
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: n/a"
  expect_not_called "$S"

t "no universe key and nsm-validate not installed: still n/a, exit 0"
  P=$(mk_project)
  E=$(mktemp -d "$TEST_TMP/nobin.XXXXXX")
  run_gate "$E" "$P"
  expect_exit 0
  expect_out "spec: n/a"

# --- the real fixture universe -------------------------------------------------

t "real fixture universe, validator exit 0: spec PASS, exit 0"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: PASS"
  expect_out "12 node files"   # Story Complete's own load_nodes() counts 12 here
  expect_called_with "$S" "--path $P/universe/plausible"

t "validator exit 0 with Overall: WARN: still PASS (binary), but says so"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 0 "Overall: WARN")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: PASS"
  expect_out "with warnings"

t "key in plain YAML form, with a trailing comment: read the same way"
  P=$(mk_project "universe_path: universe/plausible   # the spec")
  add_universe "$P" universe/plausible
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: PASS"
  expect_called_with "$S" "--path $P/universe/plausible"

t "a universe path with a space in it"
  P=$(mk_project "- **universe_path**: \"spec dir/plausible\"")
  add_universe "$P" "spec dir/plausible"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 0
  expect_out "spec: PASS"
  expect_called_with "$S" "--path $P/spec dir/plausible"

t "--config reads the key from a materialized file, not the checkout's copy"
  P=$(mk_project)
  add_universe "$P" universe/plausible
  C="$TEST_TMP/cfg.$RANDOM.md"
  printf '%s\n' "- **universe_path**: universe/plausible" > "$C"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --config "$C" "$P"
  expect_exit 0
  expect_out "spec: PASS"

# --- exit codes: a spec problem and a run-wrong problem are different results --

t "validator exit 1 (the spec has a problem): spec FAIL, exit 1"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 1 "Overall: FAIL")
  run_gate "$S" "$P"
  expect_exit 1
  expect_out "spec: FAIL"
  expect_no_out "spec: ERROR"

t "validator exit 2 (run wrong / nothing to validate): spec ERROR, exit 2 — not FAIL"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 2 "Error: path holds no node files.")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_no_out "spec: FAIL"

t "validator crashes with a Python traceback: ERROR, exit 2 — a crash exits 1 but is not a verdict"
  # Found by hand 2026-09-27: a node whose "id" is a number crashes Story Complete's
  # Pass 1 (nsm/_pass1.py _p1_check_id_prefix, AttributeError). An uncaught Python
  # exception exits 1 — the same code as "the spec has a problem".
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 1 "Traceback (most recent call last):
AttributeError: 'int' object has no attribute 'startswith'")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_out "crashed"
  expect_no_out "spec: FAIL"

t "validator crashes with an unexpected code: ERROR, never PASS or FAIL"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 3 "Traceback (most recent call last):")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "spec: ERROR"

# --- nothing to validate: refused before the validator can call it a pass ------

t "empty universe directory: ERROR, exit 2, even though the validator would say PASS"
  # The v0.2.0 release (and any build before Story Complete's BUG-A03 fix) reports
  # Overall: PASS, exit 0, over an empty directory. The stub plays that build.
  P=$(mk_project "- **universe_path**: universe/empty")
  mkdir -p "$P/universe/empty"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_out "no node files"
  expect_not_called "$S"

t "universe holding only non-node markdown (a README): ERROR, exit 2"
  P=$(mk_project "- **universe_path**: universe/readme-only")
  mkdir -p "$P/universe/readme-only"
  cp "$FIXTURE/README.md" "$P/universe/readme-only/README.md"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "no node files"
  expect_not_called "$S"

t "universe directory missing: ERROR, exit 2"
  P=$(mk_project "- **universe_path**: universe/nowhere")
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_out "does not exist"
  expect_not_called "$S"

# --- not installed -------------------------------------------------------------

if PATH="/usr/bin:/bin" command -v nsm-validate >/dev/null 2>&1; then
  echo "  skip  not-installed cases: a real nsm-validate sits in /usr/bin or /bin"
else
t "nsm-validate not installed: ERROR, exit 2, and says what to install"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  E=$(mktemp -d "$TEST_TMP/nobin.XXXXXX")
  run_gate "$E" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_out "nsm-validate is not installed"
  expect_out "pipx install"
  expect_out "story-complete"
fi

# --- a universe must live inside the project -----------------------------------

t "absolute universe_path: ERROR, exit 2"
  P=$(mk_project "- **universe_path**: $FIXTURE")
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "repo-relative"
  expect_not_called "$S"

t "universe_path climbing out with ..: ERROR, exit 2"
  P=$(mk_project "- **universe_path**: ../elsewhere")
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$P"
  expect_exit 2
  expect_out "repo-relative"
  expect_not_called "$S"

# --- --presence: the build-entry check (a universe must exist before building) --

t "--presence with the fixture universe: ready, exit 0, validator not run"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  S=$(mk_stub 1 "Overall: FAIL")
  run_gate "$S" --presence "$P"
  expect_exit 0
  expect_out "spec: ready"
  expect_not_called "$S"

t "--presence with no key: n/a, exit 0"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --presence "$P"
  expect_exit 0
  expect_out "spec: n/a"

t "--presence with an empty universe: ERROR, exit 2"
  P=$(mk_project "- **universe_path**: universe/empty")
  mkdir -p "$P/universe/empty"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --presence "$P"
  expect_exit 2
  expect_out "no node files"

if ! PATH="/usr/bin:/bin" command -v nsm-validate >/dev/null 2>&1; then
t "--presence with nsm-validate not installed: ERROR, exit 2"
  P=$(mk_project "- **universe_path**: universe/plausible")
  add_universe "$P" universe/plausible
  E=$(mktemp -d "$TEST_TMP/nobin.XXXXXX")
  run_gate "$E" --presence "$P"
  expect_exit 2
  expect_out "nsm-validate is not installed"
fi

# --- usage: every unusable argument is rejected, never absorbed ----------------

t "no arguments: usage error, exit 2"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S"
  expect_exit 2
  expect_out "usage"

t "unknown flag: exit 2"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --skip "$P"
  expect_exit 2

t "--config with a flag in its value position: exit 2"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --config --presence "$P"
  expect_exit 2

t "--config naming a file that does not exist: exit 2, not n/a"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --config "$TEST_TMP/no-such-config.md" "$P"
  expect_exit 2

t "--config naming an empty file: ERROR, exit 2, never n/a (a failed read must not turn the gate off)"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  : > "$TEST_TMP/empty-config.md"
  run_gate "$S" --config "$TEST_TMP/empty-config.md" "$P"
  expect_exit 2
  expect_out "spec: ERROR"
  expect_no_out "spec: n/a"

t "--config naming a file of only blank lines: ERROR, exit 2"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  printf '\n  \n\n' > "$TEST_TMP/blank-config.md"
  run_gate "$S" --config "$TEST_TMP/blank-config.md" "$P" --presence
  expect_exit 2
  expect_out "spec: ERROR"

t "--presence with an empty --config: ERROR, exit 2"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" --presence --config "$TEST_TMP/empty-config.md" "$P"
  expect_exit 2
  expect_out "spec: ERROR"

t "--config with content but no universe_path key: still n/a, exit 0 (the empty-file refusal is not a new opt-in rule)"
  P=$(mk_project)
  S=$(mk_stub 0 "$PASS_OUT")
  printf '# Project Configuration\n\n- **context_budget_sonnet**: 400000\n' > "$TEST_TMP/nokey-config.md"
  run_gate "$S" --config "$TEST_TMP/nokey-config.md" "$P"
  expect_exit 0
  expect_out "spec: n/a"

t "project root that is not a directory: exit 2"
  S=$(mk_stub 0 "$PASS_OUT")
  run_gate "$S" "$TEST_TMP/no-such-project"
  expect_exit 2

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-157 ---------------------------------------------------------------------------
# The universe_path line is matched with the bold optional on each side of the key, so
# `- **universe_path:** universe/main` (the colon inside the bold) opts in. The value was then
# everything after the first colon, `** universe/main`, and the gate refused the build with
# "universe '** universe/main' does not exist". Whether nsm-validate is installed does not
# matter: the cases only assert the closing `**` is not read as part of the path.

t "BUG-157: '**universe_path:** <path>' is read as <path>"
  d=$(mktemp -d "$TEST_TMP/sg157.XXXXXX")
  mkdir -p "$d/.sparkle" "$d/universe/main"
  printf -- '- **universe_path:** universe/main\n' > "$d/.sparkle/sparkle-config.md"
  : > "$d/universe/main/rule.r1.md"
  run_cmd bash "$SPEC_GATE" --presence "$d"
  expect_no_out "** universe/main"
  expect_no_out "does not exist"

t "BUG-157 control: '**universe_path**: <path>' is read as <path>"
  d=$(mktemp -d "$TEST_TMP/sg157.XXXXXX")
  mkdir -p "$d/.sparkle" "$d/universe/main"
  printf -- '- **universe_path**: universe/main\n' > "$d/.sparkle/sparkle-config.md"
  : > "$d/universe/main/rule.r1.md"
  run_cmd bash "$SPEC_GATE" --presence "$d"
  expect_no_out "does not exist"
