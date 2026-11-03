#!/usr/bin/env bash
# Smoke tests for hooks/auto-approve-plugin-reads.sh (ROADMAP.md Phase 13).
#
# PermissionRequest hook for Read: allows a read whose requested path falls
# under CLAUDE_PLUGIN_ROOT, and otherwise gets out of the way (exit 0, no
# output) so the normal permission flow decides. Exit 0, not 1: the hooks docs
# treat exit 1 as a non-blocking error and show a "hook error" notice for it.
#
# The payloads below are the shape Claude Code actually sends. Its
# PermissionRequest input schema (https://code.claude.com/docs/en/hooks) puts
# the tool's own arguments in a `tool_input` object beside `tool_name`, so a
# Read's path is `.tool_input.file_path`. Every case in this file used to pin a
# top-level `.path`/`.requestedPath`/`.file` instead — a shape no real payload
# carries — which is why the suite never noticed that the hook approved nothing
# in production. Two cases at the bottom still exercise the top-level keys,
# because the hook keeps them as fallbacks; they are labelled as fallbacks so
# nothing reads them as the contract.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

t "path inside plugin root is auto-allowed"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"hook_event_name":"PermissionRequest","tool_name":"Read","tool_input":{"file_path":"/plugin/root/context/discovery.md"}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'

t "path outside plugin root is not decided here (exit 0, no output)"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"hook_event_name":"PermissionRequest","tool_name":"Read","tool_input":{"file_path":"/etc/passwd"}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "no CLAUDE_PLUGIN_ROOT set falls through (exit 0, no output)"
  unset CLAUDE_PLUGIN_ROOT
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/anything"}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "malformed JSON input does not crash the hook"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' 'not json at all' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "a payload carrying no path at all falls through (exit 0, no output)"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "a sibling path that merely shares the plugin root as a string prefix is NOT allowed"
  # Regression case: the original comparison ("$PATH" == "$ROOT"*) had no
  # path-separator boundary, so /plugin/root-evil/secret string-prefix-matched
  # /plugin/root and was auto-approved. Fixed to require a "/" boundary.
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/root-evil/secret"}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "the plugin root path itself (no trailing content) is allowed"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/root"}}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'

t "tool_input.file_path wins over a top-level key carrying a different path"
  # Order matters: the real key is read first, so a stray top-level field can
  # never decide a request the tool arguments already answered.
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/etc/passwd"},"path":"/plugin/root/README.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "decision"

t "fallback: a top-level requestedPath is still honored"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"requestedPath":"/plugin/root/agents/build-tdd-agent.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'

t "fallback: a top-level file is still honored"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"file":"/plugin/root/README.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-63: an approval uses the documented PermissionRequest shape (hookSpecificOutput.decision.behavior)"
  # printf, not `jq -n --arg p /plugin/...`: under Git Bash a /-leading argument
  # to a native jq.exe is rewritten to C:/Program Files/Git/..., which falls
  # outside the plugin root, so this case failed on Windows only.
  OUT63=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/root/context/x.md"}}' \
    | CLAUDE_PLUGIN_ROOT=/plugin/root bash "$AUTO_APPROVE_HOOK" 2>/dev/null)
  OUTPUT=$(printf '%s' "$OUT63" | jq -r '.hookSpecificOutput.hookEventName + " " + .hookSpecificOutput.decision.behavior' 2>&1)
  STATUS=0
  expect_out "PermissionRequest allow"

t "BUG-63: no top-level 'decision' key — the event does not read one"
  OUTPUT=$(printf '%s' "$OUT63" | jq -r 'has("decision")')
  expect_out "false"

t "BUG-63 control: a path outside the plugin still produces no decision at all"
  OUTPUT=$(jq -n '{tool_name:"Read",tool_input:{file_path:"/etc/passwd"}}' \
    | CLAUDE_PLUGIN_ROOT=/plugin/root bash "$AUTO_APPROVE_HOOK" 2>&1)
  expect_no_out "behavior"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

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

# ---------------------------------------------------------------------------
# BUG-42  hooks/auto-approve-plugin-reads.sh — NOT a bug, pinned so it stays so
#
# Reported 2026-09-26 at lower confidence and never reproduced: a glob
# character (`?`, `*`) in CLAUDE_PLUGIN_ROOT might act as a wildcard in the
# `[[ == ]]` boundary check, so the hook would approve paths outside the root.
# It does not: both comparisons quote "$NORMALIZED_ROOT", and inside [[ ]] a
# quoted operand is matched literally whatever characters it holds. These cases
# prove it, and tests/mutants/auto-approve-plugin-reads.tsv removes each quote
# to show they go red when it is gone.
# ---------------------------------------------------------------------------

t "BUG-42: a '?' in the plugin root does not stand for another character below the root"
  export CLAUDE_PLUGIN_ROOT="/plugin/r?ot"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/rxot/secret"}}' \
    | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "allow"

t "BUG-42: a '?' in the plugin root does not stand for another character in the root itself"
  export CLAUDE_PLUGIN_ROOT="/plugin/r?ot"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/rxot"}}' \
    | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_no_out "allow"

t "BUG-42 control: a path under a root holding a literal '?' is still approved"
  # Without this, the two cases above would also pass if a '?' simply broke
  # path normalization and the hook stopped approving anything.
  export CLAUDE_PLUGIN_ROOT="/plugin/r?ot"
  OUTPUT=$(printf '%s' '{"tool_name":"Read","tool_input":{"file_path":"/plugin/r?ot/context/x.md"}}' \
    | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"behavior":"allow"'
