#!/usr/bin/env bash
# Repro tests for the authorization/backstop hooks.
# See .untracked/bug-hunt-2026-08-28.md.
#
# Every bug in this file — BUG-21 and BUG-22 — is fixed, so every case here runs
# unconditionally as a regression test. BUG-23's cases left with
# hooks/workflow-transition-guard.sh (ROADMAP.md Phase 97). tests/bug-hunt/gate.sh is
# still sourced because the sibling files' PR3-PR5 cases need it.

. "$(dirname "$0")/gate.sh"

# ---------------------------------------------------------------------------
# BUG-21  hooks/auto-approve-plugin-reads.sh — FIXED, kept as a regression test
#
# The hook read the requested path from top-level `.path` / `.requestedPath` /
# `.file`. Claude Code nests tool arguments under `tool_input` — its
# PermissionRequest input schema (https://code.claude.com/docs/en/hooks) puts
# them there, and every OTHER hook in hooks/hooks.json already reads
# `.tool_input.command`. So this hook saw an empty path on every real
# PermissionRequest, fell through to exit 1, and never approved anything. The
# feature was inert: the permission prompts it exists to suppress all still
# fired.
#
# tests/hooks/auto-approve-plugin-reads.test.sh pinned the top-level shape in
# every case, which is why nothing caught it; those fixtures are the real shape
# now. The hook reads `.tool_input.file_path` first and keeps the three
# top-level keys as fallbacks.
# ---------------------------------------------------------------------------

t "BUG-21: a Read of a plugin file is auto-approved from the real payload shape"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/root/context/discovery.md"},"cwd":"/somewhere"}' \
    | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'

t "BUG-21 control: a Read OUTSIDE the plugin root is still not decided here"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/etc/passwd"},"cwd":"/somewhere"}' \
    | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

# ---------------------------------------------------------------------------
# BUG-22  hooks/auto-approve-plugin-reads.sh — FIXED, kept as a regression test
#
# Both paths were normalized with `realpath -m ... || echo "<raw>"`. When
# realpath is missing or fails — macOS ships no GNU realpath by default — the
# fallback was the RAW path, and `..` segments were never collapsed. The prefix
# test then approved anything that merely started with the root string, so
# `/plugin/root/../../etc/passwd` was auto-approved.
#
# The boundary check was hardened once against a sibling-directory prefix
# match; traversal THROUGH the root was not considered. Latent only because
# BUG-21 stopped the hook firing at all, which is why both are fixed together.
# The raw-path fallback is gone: realpath where it works, a pure-bash lexical
# collapse of "."/".." where it does not, and no decision (exit 0, no output)
# if neither can establish the path.
# ---------------------------------------------------------------------------

t "BUG-22: a '..' path escaping the plugin root is refused even without realpath"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  stub=$(mktemp -d "$TEST_TMP/stub.XXXXXX")
  printf '#!/bin/sh\nexit 1\n' > "$stub/realpath"
  chmod +x "$stub/realpath"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root/../../etc/passwd"}' \
    | PATH="$stub:$PATH" bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "allow"

t "BUG-22 control: with realpath working, the same traversal is refused"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root/../../etc/passwd"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "allow"

t "BUG-22 control: without realpath, a genuine plugin path is still approved"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  stub=$(mktemp -d "$TEST_TMP/stub2.XXXXXX")
  printf '#!/bin/sh\nexit 1\n' > "$stub/realpath"
  chmod +x "$stub/realpath"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root/context/discovery.md"}' \
    | PATH="$stub:$PATH" bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
