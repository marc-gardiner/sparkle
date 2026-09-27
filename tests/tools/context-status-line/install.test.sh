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
