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
