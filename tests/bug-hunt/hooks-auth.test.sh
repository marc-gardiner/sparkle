#!/usr/bin/env bash
# Repro tests for the authorization/backstop hooks.
# See .untracked/bug-hunt-2026-08-28.md.
#
# Every bug in this file — BUG-21, BUG-22 and BUG-23 — is fixed, so every case
# here runs unconditionally as a regression test. tests/bug-hunt/gate.sh is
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

# ---------------------------------------------------------------------------
# BUG-23  hooks/workflow-transition-guard.sh — FIXED, kept as a regression test
#
# The guard used to resolve the repo and branch by running `git rev-parse` /
# `git branch --show-current` in the HOOK's OWN cwd. It never read the `-C
# <dir>` argument out of the command, and never fell back to the payload's
# `.cwd` — both of which its two sibling hooks in the same directory do.
#
# Sparkle commits from a worktree with `git -C "$WT" commit`
# (build-orchestrator-agent Step 11) while the session's cwd is the main repo,
# which is typically on a protected branch. `case "$BRANCH" in feature/*|task/*`
# then failed and the hook exited 0 — so the backstop was off for exactly the
# commits it was built to watch. It now resolves `-C`, then `.cwd`, then here.
# ---------------------------------------------------------------------------

mk_worktree_fixture() { # prints "<main-repo> <worktree>"
  local main wt
  main=$(mktemp -d "$TEST_TMP/main.XXXXXX")
  {
    git -C "$main" init -q -b main
    git -C "$main" config user.email "test@example.invalid"
    git -C "$main" config user.name "Sparkle Test"
    git -C "$main" config commit.gpgsign false
    mkdir -p "$main/.sparkle/tasks"
    # A ledger that does NOT validate: the node is not on the graph.
    cat > "$main/.sparkle/tasks/add-auth.md" <<'TASKEOF'
# add-auth

## Workflow Provenance

```yaml
provenance:
  - node: totally.bogus-node
    entered: 2026-01-01T00:00:00Z
```
TASKEOF
    git -C "$main" add -A
    git -C "$main" commit -qm baseline
    git -C "$main" branch feature/add-auth
  } >/dev/null 2>&1
  wt="${main}-wt"
  git -C "$main" worktree add -q "$wt" feature/add-auth >/dev/null 2>&1
  printf '%s %s' "$main" "$wt"
}

t "BUG-23: a 'git -C <worktree> commit' on an invalid ledger is blocked"
  read -r main wt <<< "$(mk_worktree_fixture)"
  OUTPUT=$(cd "$main" && printf '{"tool_name":"Bash","tool_input":{"command":"git -C %s commit -m x"},"cwd":"%s"}' "$wt" "$wt" \
    | bash "$TRANSITION_HOOK" 2>&1)
  STATUS=$?
  expect_exit 2
  expect_out "workflow ledger does not validate"

t "BUG-23 control: the same commit with cwd INSIDE the worktree is blocked"
  read -r main wt <<< "$(mk_worktree_fixture)"
  OUTPUT=$(cd "$wt" && printf '{"tool_name":"Bash","tool_input":{"command":"git commit -m x"},"cwd":"%s"}' "$wt" \
    | bash "$TRANSITION_HOOK" 2>&1)
  STATUS=$?
  expect_exit 2
