#!/usr/bin/env bash
# Repro tests for tools/context-status-line/install.sh.
# Found by the 2026-09-26 hunt, round 2 (ROADMAP.md Phase 85). Not fixed yet.
#
# Gated behind bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

# mk_csl_env — a fake $HOME with .claude/ already initialized, and a stub
# `claude` binary on PATH so install.sh's check_deps() passes without a real
# Claude Code install. Prints "<home> <stub-bin-dir>".
mk_csl_env() {
  local home stub
  home=$(mktemp -d "$TEST_TMP/cslhome.XXXXXX")
  stub=$(mktemp -d "$TEST_TMP/cslstub.XXXXXX")
  mkdir -p "$home/.claude"
  printf '#!/bin/sh\nexit 0\n' > "$stub/claude"
  chmod +x "$stub/claude"
  printf '%s %s' "$home" "$stub"
}

run_install() { # run_install <home> <stub-bin-dir> <args...> — sets STATUS/OUTPUT
  local home="$1" stub="$2"; shift 2
  OUTPUT=$(HOME="$home" PATH="$stub:$(dirname "$JQ_BIN"):$PATH" \
    bash "$CSL_INSTALL" "$@" </dev/null 2>&1)
  STATUS=$?
}
JQ_BIN=$(command -v jq 2>/dev/null || echo /usr/bin/jq)

# ---------------------------------------------------------------------------
# BUG-51  tools/context-status-line/install.sh:74-78
#
# `--uninstall` and `--help` are the only recognized flags; anything else
# falls into `if [ -n "${1:-}" ]; then echo "... (expected --install,
# --uninstall or --help)"; exit 2; fi`. There is no branch anywhere matching
# `--install` — the exact usage the script's own error text names as valid.
# `bash install.sh --install` is rejected with its own advertised flag.
# ---------------------------------------------------------------------------

t "BUG-51: '--install' (the flag the script's own error message advertises) is accepted"
  if bug_gate "BUG-51"; then
    read -r home stub < <(mk_csl_env)
    run_install "$home" "$stub" --install
    expect_exit 0
  fi

t "BUG-51 control: running with no arguments at all still installs"
  read -r home stub < <(mk_csl_env)
  run_install "$home" "$stub"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-52  tools/context-status-line/install.sh:90-91
#
#   if [ -f "$SETTINGS" ]; then
#       cp "$SETTINGS" "${SETTINGS}.bak"
#
# The backup is unconditionally overwritten with whatever settings.json
# CURRENTLY contains. After a first successful install, settings.json
# already carries the Sparkle-injected `.statusLine`. Running the installer
# a second time (a legitimate re-install) overwrites `.bak` with that
# ALREADY-MODIFIED state, not the user's true pre-install original — which
# becomes permanently unrecoverable the moment a second run happens.
# ---------------------------------------------------------------------------

t "BUG-52: settings.json.bak after a second install still holds the TRUE original, not the Sparkle-modified one"
  if bug_gate "BUG-52"; then
    read -r home stub < <(mk_csl_env)
    printf '{"custom_original_setting":"user-had-this-before-ever-installing"}\n' > "$home/.claude/settings.json"
    run_install "$home" "$stub"                    # first install
    run_install "$home" "$stub"                    # second, legitimate re-install
    OUTPUT=$(cat "$home/.claude/settings.json.bak")
    STATUS=0
    expect_out "user-had-this-before-ever-installing"
    expect_no_out "statusLine"
  fi

t "BUG-52 control: settings.json.bak after ONE install holds the true original"
  read -r home stub < <(mk_csl_env)
  printf '{"custom_original_setting":"user-had-this-before-ever-installing"}\n' > "$home/.claude/settings.json"
  run_install "$home" "$stub"
  OUTPUT=$(cat "$home/.claude/settings.json.bak")
  STATUS=0
  expect_out "user-had-this-before-ever-installing"
  expect_no_out "statusLine"
