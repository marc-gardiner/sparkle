#!/usr/bin/env bash
# Smoke tests for tools/context-status-line/install.sh (ROADMAP.md Phase 13).
#
# Installs/uninstalls into $HOME/.claude, so every case runs against a
# scratch $HOME rather than the real one. PATH is pinned to a stub `claude`
# (install.sh only checks `command -v claude`, never runs it) plus the real
# `jq` and coreutils, so these never touch a live Claude Code install.
#
# "the real jq" is resolved, not assumed to be in /usr/bin: on a Git Bash
# layout it is not, and the installer's own preflight then refuses with
# "✗ jq is required" before doing anything. See bin_dir_of() in
# tests/lib/assert.sh.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

JQ_DIR=$(bin_dir_of jq)

mk_claude_dir_stub() {
  local bin
  bin=$(mktemp -d "$TEST_TMP/bin.XXXXXX")
  printf '#!/usr/bin/env bash\nexit 0\n' > "$bin/claude"
  chmod +x "$bin/claude"
  printf '%s' "$bin"
}

# A scratch $HOME with .claude/ already present (install.sh requires this —
# it never creates the directory itself). Printed alone.
mk_home_with_claude_dir() {
  local h
  h=$(mktemp -d "$TEST_TMP/home.XXXXXX")
  mkdir -p "$h/.claude"
  printf '%s' "$h"
}

run_install() {
  local home="$1" bin="$2"; shift 2
  local out
  out=$(mktemp "$TEST_TMP/out.XXXXXX")
  HOME="$home" PATH="$bin:/usr/bin:/bin${JQ_DIR:+:$JQ_DIR}" bash "$CSL_INSTALL" "$@" > "$out" 2>&1
  STATUS=$?
  OUTPUT=$(cat "$out")
  rm -f "$out"
}

t "--help exits 0 and prints something"
  home=$(mk_home_with_claude_dir); bin=$(mk_claude_dir_stub)
  run_install "$home" "$bin" --help
  expect_exit 0
  [ -n "$OUTPUT" ] && _ok || _no "expected non-empty --help output"

t "--uninstall with nothing installed is a no-op that exits 0"
  home=$(mk_home_with_claude_dir); bin=$(mk_claude_dir_stub)
  run_install "$home" "$bin" --uninstall
  expect_exit 0

t "missing .claude directory dies with a clear message (exit 1)"
  home=$(mktemp -d "$TEST_TMP/home.XXXXXX"); bin=$(mk_claude_dir_stub)
  run_install "$home" "$bin"
  expect_exit 1
  expect_out ".claude not found"

t "fresh install: places both scripts, merges statusLine, creates settings.json"
  home=$(mk_home_with_claude_dir); bin=$(mk_claude_dir_stub)
  run_install "$home" "$bin"
  expect_exit 0
  [ -x "$home/.claude/status-helper.sh" ]  && _ok || _no "status-helper.sh missing or not executable"
  [ -x "$home/.claude/context-poller.sh" ] && _ok || _no "context-poller.sh missing or not executable"
  # shellcheck disable=SC2088  # install.sh writes a literal ~ into settings.json
  [ "$(jq -r '.statusLine.command' "$home/.claude/settings.json" 2>/dev/null)" = "~/.claude/status-helper.sh" ] \
    && _ok || _no "statusLine.command not merged into settings.json"

t "existing settings.json is backed up and its other keys survive the merge"
  home=$(mk_home_with_claude_dir); bin=$(mk_claude_dir_stub)
  printf '{"otherSetting":"keep-me"}' > "$home/.claude/settings.json"
  run_install "$home" "$bin"
  expect_exit 0
  [ -f "$home/.claude/settings.json.bak" ] && _ok || _no "expected settings.json.bak backup"
  [ "$(jq -r '.otherSetting' "$home/.claude/settings.json.bak" 2>/dev/null)" = "keep-me" ] \
    && _ok || _no "backup lost the pre-existing setting"
  [ "$(jq -r '.otherSetting' "$home/.claude/settings.json" 2>/dev/null)" = "keep-me" ] \
    && _ok || _no "merge dropped a pre-existing setting it didn't own"
  # shellcheck disable=SC2088  # install.sh writes a literal ~ into settings.json
  [ "$(jq -r '.statusLine.command' "$home/.claude/settings.json" 2>/dev/null)" = "~/.claude/status-helper.sh" ] \
    && _ok || _no "statusLine.command not merged alongside the pre-existing setting"

t "--uninstall after install removes both scripts and the statusLine key, keeps other settings"
  home=$(mk_home_with_claude_dir); bin=$(mk_claude_dir_stub)
  printf '{"otherSetting":"keep-me"}' > "$home/.claude/settings.json"
  run_install "$home" "$bin"
  run_install "$home" "$bin" --uninstall
  expect_exit 0
  [ -f "$home/.claude/status-helper.sh" ]  && _no "status-helper.sh still present after uninstall" || _ok
  [ -f "$home/.claude/context-poller.sh" ] && _no "context-poller.sh still present after uninstall" || _ok
  [ "$(jq -r 'has("statusLine")' "$home/.claude/settings.json" 2>/dev/null)" = "false" ] \
    && _ok || _no "statusLine key survived uninstall"
  [ "$(jq -r '.otherSetting' "$home/.claude/settings.json" 2>/dev/null)" = "keep-me" ] \
    && _ok || _no "uninstall dropped a setting it didn't own"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-83: --uninstall leaves a statusLine it did not write"
  H83=$(mk_home_with_claude_dir); B83=$(mk_claude_dir_stub)
  printf '{"statusLine":{"type":"command","command":"~/bin/my-own-line.sh"},"theme":"dark"}\n' > "$H83/.claude/settings.json"
  run_install "$H83" "$B83" --uninstall
  expect_exit 0
  expect_out "did not write"
  OUTPUT=$(cat "$H83/.claude/settings.json")
  expect_out "my-own-line.sh"

t "BUG-83 control: --uninstall removes the statusLine install.sh wrote"
  H83b=$(mk_home_with_claude_dir); B83b=$(mk_claude_dir_stub)
  printf '{"theme":"dark"}\n' > "$H83b/.claude/settings.json"
  run_install "$H83b" "$B83b"
  expect_exit 0
  run_install "$H83b" "$B83b" --uninstall
  expect_exit 0
  OUTPUT=$(cat "$H83b/.claude/settings.json")
  expect_no_out "statusLine"
  expect_out "dark"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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

run_install_csl() { # run_install_csl <home> <stub-bin-dir> <args...> — sets STATUS/OUTPUT
  local home="$1" stub="$2"; shift 2
  # TMPDIR too: --uninstall deletes claude-ctx-* cache files from $TMPDIR.
  OUTPUT=$(HOME="$home" TMPDIR="$home" PATH="$stub:$(dirname "$JQ_BIN"):$PATH" \
    bash "$CSL_INSTALL" "$@" </dev/null 2>&1)
  STATUS=$?
}
JQ_BIN=$(command -v jq 2>/dev/null || echo /usr/bin/jq)

# ---------------------------------------------------------------------------
# BUG-16  install.sh:66
#
# --help prints the header block with
#   sed -n '2,/^# ===========$/p' "$0"
# but the file's separator is `# ` followed by SIXTY '=' characters, not
# eleven. The range terminator therefore never matches, sed runs to EOF, and
# `--help` dumps the entire installer -- ANSI colour definitions, jq
# invocations and all -- instead of the usage block.
# ---------------------------------------------------------------------------

t "BUG-16: --help prints the usage block, not the whole script"
  script_lines=$(wc -l < "$CSL_INSTALL")
  run_cmd bash "$CSL_INSTALL" --help
  help_lines=$(printf '%s\n' "$OUTPUT" | wc -l)
  # The header block is ~25 lines; the file is >100. Half the file is a
  # generous ceiling that still separates "the usage block" from "everything".
  if [ "$help_lines" -lt $((script_lines / 2)) ]; then STATUS=0; else STATUS=1; fi
  OUTPUT="help printed $help_lines of the script's $script_lines lines"
  expect_exit 0

t "BUG-16: --help does not leak the script's implementation"
  run_cmd bash "$CSL_INSTALL" --help
  expect_no_out "jq '.statusLine"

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
  read -r home stub < <(mk_csl_env)
  run_install_csl "$home" "$stub" --install
  expect_exit 0
  expect_out "Installation complete"

t "BUG-51 control: running with no arguments at all still installs"
  read -r home stub < <(mk_csl_env)
  run_install_csl "$home" "$stub"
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
  read -r home stub < <(mk_csl_env)
  printf '{"custom_original_setting":"user-had-this-before-ever-installing"}\n' > "$home/.claude/settings.json"
  run_install_csl "$home" "$stub"                    # first install
  run_install_csl "$home" "$stub"                    # second, legitimate re-install
  OUTPUT=$(cat "$home/.claude/settings.json.bak")
  STATUS=0
  expect_out "user-had-this-before-ever-installing"
  expect_no_out "statusLine"

t "BUG-52 control: settings.json.bak after ONE install holds the true original"
  read -r home stub < <(mk_csl_env)
  printf '{"custom_original_setting":"user-had-this-before-ever-installing"}\n' > "$home/.claude/settings.json"
  run_install_csl "$home" "$stub"
  OUTPUT=$(cat "$home/.claude/settings.json.bak")
  STATUS=0
  expect_out "user-had-this-before-ever-installing"
  expect_no_out "statusLine"

# The fix keeps an existing .bak only on a re-install. A fix that never
# replaced an existing .bak would pass BUG-52 above, but after an uninstall it
# would keep a stale backup instead of the user's current settings.
t "BUG-52 control: after an uninstall, a new install backs up the CURRENT settings, not the old .bak"
  read -r home stub < <(mk_csl_env)
  printf '{"first":"original"}\n' > "$home/.claude/settings.json"
  run_install_csl "$home" "$stub"
  run_install_csl "$home" "$stub" --uninstall
  printf '{"second":"changed-after-uninstall"}\n' > "$home/.claude/settings.json"
  run_install_csl "$home" "$stub"
  OUTPUT=$(cat "$home/.claude/settings.json.bak")
  STATUS=0
  expect_out "changed-after-uninstall"
