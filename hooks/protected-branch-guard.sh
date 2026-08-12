#!/bin/bash
# PreToolUse backstop for the single riskiest invariant in Sparkle: never
# commit OR merge locally into a branch in protected_branches. That rule
# used to be prose in 17+ files and nowhere else -- nothing failed closed on
# it. See ROADMAP.md Phase 2 and ${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md.
#
# Two verbs, not one: `git commit` while HEAD is on a protected branch, and
# `git merge` while HEAD is on a protected branch (a merge commit lands
# without ever invoking `git commit` as its own subcommand). Several files
# state "never merge locally into a protected branch" specifically
# (commands/archive.md, context/git-operations.md) -- catching only `commit`
# would leave that half of the documented invariant unenforced while the
# prose claims it is. `git merge --abort` is exempted: it discards a merge
# in progress rather than landing one, so it is the safe case, not the risk.
#
# Defense in depth, not a replacement for GitHub branch protection (see
# CHANGELOG.md's "local backstop" reframe): this fires locally, before the
# write exists, and does not assume any given consumer repo has server-side
# branch protection configured at all.
#
# Claude Code PreToolUse hook contract: stdin carries tool_input.command;
# exit 2 blocks unconditionally, regardless of any JSON printed.
# https://code.claude.com/docs/en/hooks
#
# Scoped to `git commit`/`git merge` only, and fast-exits on every other
# Bash call before any filesystem or git I/O -- a hook on the hottest path
# costs more than it catches and gets disabled (the same caution
# hooks/hooks.json and ROADMAP.md Phase 6 already state for this event: do
# NOT scope to Read).
#
# There is deliberately NO override -- same no-override convention as
# scripts/commit-guard.sh and scripts/pr-body-guard.sh.

set -o pipefail

HOOK_INPUT=$(cat)
COMMAND=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

# Fast path: not a `git commit`/`git merge` invocation. No I/O below this
# line for the overwhelming majority of Bash calls.
VERB_MATCH=$(printf '%s' "$COMMAND" | grep -oE '(^|[;&|]|[[:space:]])git([[:space:]]+-C[[:space:]]+("[^"]+"|[^[:space:]]+))?[[:space:]]+(commit|merge)([[:space:]]|$)')
[ -z "$VERB_MATCH" ] && exit 0

# `git merge --abort` discards, it does not land -- not the risk this guards.
if printf '%s' "$VERB_MATCH" | grep -q 'merge' && printf '%s' "$COMMAND" | grep -q -- '--abort'; then
  exit 0
fi

# Which worktree does this commit target? Prefer an explicit `-C <path>`;
# fall back to the hook's own cwd.
TARGET_DIR=$(printf '%s' "$COMMAND" | grep -oE -- '-C[[:space:]]+("[^"]+"|[^[:space:]]+)' | head -1 | sed -E 's/^-C[[:space:]]+//; s/^"(.*)"$/\1/')
[ -z "$TARGET_DIR" ] && TARGET_DIR=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$TARGET_DIR" ] && TARGET_DIR="."

# Not a git repo, no Sparkle config, or detached HEAD: nothing this hook can
# enforce -- allow and let the normal permission flow handle it.
REPO_ROOT=$(git -C "$TARGET_DIR" rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$REPO_ROOT/.sparkle/sparkle-config.md"
[ -f "$CONFIG" ] || exit 0
CURRENT_BRANCH=$(git -C "$TARGET_DIR" symbolic-ref --quiet --short HEAD 2>/dev/null) || exit 0

PROTECTED_RAW=$(grep -oE 'protected_branches:[[:space:]]*\[[^]]*\]' "$CONFIG" | head -1)
[ -z "$PROTECTED_RAW" ] && exit 0

# "protected_branches: [dev, main]" -> "dev main"
PROTECTED_LIST=$(printf '%s' "$PROTECTED_RAW" | sed -E 's/^protected_branches:[[:space:]]*\[//; s/\]$//; s/,[[:space:]]*/ /g')

VERB="commit"
printf '%s' "$VERB_MATCH" | grep -q 'merge' && VERB="merge"

for b in $PROTECTED_LIST; do
  b=$(printf '%s' "$b" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
  if [ "$b" = "$CURRENT_BRANCH" ]; then
    {
      echo "protected-branch-guard: blocked a $VERB on '$CURRENT_BRANCH', which is in protected_branches ($PROTECTED_LIST)."
      echo "All writes to a protected branch go through a PR -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
      echo "Branch to feature/<slug>, task/<slug>, or chore/sparkle-admin instead."
    } >&2
    exit 2
  fi
done

exit 0
