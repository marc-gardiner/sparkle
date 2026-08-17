#!/usr/bin/env bash
# Smoke tests for hooks/auto-approve-plugin-reads.sh (ROADMAP.md Phase 13).
#
# PermissionRequest hook for Read: allows a read whose requested path falls
# under CLAUDE_PLUGIN_ROOT, and otherwise gets out of the way (exit 1, no
# output) so the normal permission flow decides.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

t "path inside plugin root is auto-allowed"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root/context/discovery.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"decision":"allow"'

t "path outside plugin root is not decided here (exit 1, no output)"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"path":"/etc/passwd"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 1
  expect_no_out "decision"

t "requestedPath field is also honored"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"requestedPath":"/plugin/root/agents/build-tdd-agent.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"decision":"allow"'

t "file field is also honored"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"file":"/plugin/root/README.md"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"decision":"allow"'

t "no CLAUDE_PLUGIN_ROOT set falls through (exit 1)"
  unset CLAUDE_PLUGIN_ROOT
  OUTPUT=$(printf '%s' '{"path":"/anything"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 1

t "malformed JSON input does not crash the hook"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' 'not json at all' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 1

t "a sibling path that merely shares the plugin root as a string prefix is NOT allowed"
  # Regression case: the original comparison ("$PATH" == "$ROOT"*) had no
  # path-separator boundary, so /plugin/root-evil/secret string-prefix-matched
  # /plugin/root and was auto-approved. Fixed to require a "/" boundary.
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root-evil/secret"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 1
  expect_no_out "decision"

t "the plugin root path itself (no trailing content) is allowed"
  export CLAUDE_PLUGIN_ROOT="/plugin/root"
  OUTPUT=$(printf '%s' '{"path":"/plugin/root"}' | bash "$AUTO_APPROVE_HOOK" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out '"decision":"allow"'
