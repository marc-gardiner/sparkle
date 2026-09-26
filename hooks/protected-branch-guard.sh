#!/bin/bash
# PreToolUse backstop for three of Sparkle's riskiest invariants, all in the
# same file family and none of them enforced anywhere else. See ROADMAP.md
# Phase 2 and ${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md.
#
# 1. Never commit OR merge locally into a branch in protected_branches.
#    Two verbs, not one: `git commit` while HEAD is on a protected branch,
#    and `git merge` while HEAD is on a protected branch (a merge commit
#    lands without ever invoking `git commit` as its own subcommand).
#    Several files state "never merge locally into a protected branch"
#    specifically (commands/ship.md, context/git-operations.md) --
#    catching only `commit` would leave that half of the documented
#    invariant unenforced while the prose claims it is. `git merge --abort`
#    is exempted: it discards a merge in progress rather than landing one,
#    so it is the safe case, not the risk.
#
# 2. Never `gh pr merge` -- unconditional, no config lookup. commands/ship.md
#    and context/ship/merge-and-pr.md both state "never auto-merge the PR
#    under any condition." Auto-merging bypasses human review entirely, the
#    single most consequential unsupervised action Sparkle could take.
#
# 3. Never rebase or force-push the shared rolling branches -- fixed names
#    (chore/sparkle-admin, sparkle-metadata; see context/branch-routing.md
#    and context/metadata-branch-sync.md), not read from config: multiple
#    writers may already have pushed to these branches, so rewriting their
#    history (rebase while checked out on one of them) or force-pushing over
#    it (--force/-f/--force-with-lease -- "safer" force-with-lease still
#    rewrites shared history) can silently drop someone else's commit.
#    `git rebase --abort/--continue/--skip` are exempted: they finish or
#    discard a rebase already in flight rather than starting a new rewrite --
#    this is what the sanctioned recovery in branch-routing.md ("git pull
#    --rebase origin chore/sparkle-admin to replay your own un-pushed
#    commits") can legitimately need mid-conflict.
#
# Defense in depth, not a replacement for GitHub branch protection (see
# CHANGELOG.md's "local backstop" reframe): this fires locally, before the
# write exists, and does not assume any given consumer repo has server-side
# branch protection or required-reviewer rules configured at all.
#
# Claude Code PreToolUse hook contract: stdin carries tool_input.command;
# exit 2 blocks unconditionally, regardless of any JSON printed.
# https://code.claude.com/docs/en/hooks
#
# Scoped to `git commit`/`git merge`/`git rebase`/`git push`/`gh pr merge`
# only, and fast-exits on every other Bash call before any filesystem or git
# I/O -- a hook on the hottest path costs more than it catches and gets
# disabled (the same caution hooks/hooks.json and ROADMAP.md Phase 6 already
# state for this event: do NOT scope to Read).
#
# There is deliberately NO override -- same no-override convention as
# scripts/commit-guard.sh and scripts/pr-body-guard.sh.

set -o pipefail

ROLLING_BRANCHES="chore/sparkle-admin sparkle-metadata"

HOOK_INPUT=$(cat)
COMMAND=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

# --- 2. `gh pr merge` -- unconditional, no I/O, checked first -------------
if printf '%s' "$COMMAND" | grep -qE '(^|[;&|]|[[:space:]])gh[[:space:]]+pr[[:space:]]+merge([[:space:]]|$)'; then
  {
    echo "protected-branch-guard: blocked 'gh pr merge' -- Sparkle never auto-merges a PR under any condition."
    echo "See \${CLAUDE_PLUGIN_ROOT}/commands/ship.md and \${CLAUDE_PLUGIN_ROOT}/context/ship/merge-and-pr.md."
    echo "Merge it yourself once you're satisfied, or ask a human to."
  } >&2
  exit 2
fi

# Fast path: not a `git commit`/`git merge`/`git rebase`/`git push` invocation.
# No I/O below this line for the overwhelming majority of Bash calls.
#
# The token group tolerates ANY global git flag between `git` and the
# subcommand -- `-C <path>` (quoted or not), but also `-c key=val`,
# `--git-dir=`, `--no-pager`, and anything else -- not just `-C`. A narrower
# alternation that only tolerated `-C` matched no verb at all for
# `git -c user.name=x commit`, so `[ -z "$VERB_MATCH" ] && exit 0` fired and
# none of the three invariants below were enforced (bug hunt 2026-09-26,
# BUG-31, shared root cause with hooks/secrets-scan-guard.sh). The tolerant
# shape already existed in hooks/workflow-transition-guard.sh; this reuses it.
VERB_MATCH=$(printf '%s' "$COMMAND" | grep -oE '(^|[;&|]|[[:space:]])git([[:space:]]+("[^"]*"|[^[:space:]]+))*[[:space:]]+(commit|merge|rebase|push)([[:space:]]|$)')
[ -z "$VERB_MATCH" ] && exit 0

# The verb is the SUBCOMMAND token -- the last word of each match -- not any
# verb-shaped word elsewhere in the matched fragment, which also spans the
# `-C <path>` argument. Grepping the whole fragment let a worktree path such
# as .sparkle/worktrees/task-add-push-notifications type a `commit` as a
# `push`, which then took the section-3 branch and exited 0 -- invariant 1
# was not enforced at all (bug hunt 2026-08-28, BUG-01). Reordering the greps
# would not fix it: a path carrying two verb words would still mis-type.
#
# grep -oE emits one match per line and every match ENDS with its subcommand,
# so anchoring at end-of-line picks the verb out of each. Precedence below is
# unchanged, for a compound command naming more than one. If the extraction
# somehow yields nothing, VERB stays "commit" -- the verb that blocks, so the
# failure mode stays closed.
VERBS=$(printf '%s\n' "$VERB_MATCH" | grep -oE '(commit|merge|rebase|push)[[:space:]]?$' | tr -d '[:space:]')

VERB="commit"
printf '%s\n' "$VERBS" | grep -qx 'merge'  && VERB="merge"
printf '%s\n' "$VERBS" | grep -qx 'rebase' && VERB="rebase"
printf '%s\n' "$VERBS" | grep -qx 'push'   && VERB="push"

# `git merge --abort` discards, it does not land -- not the risk this guards.
if [ "$VERB" = "merge" ] && printf '%s' "$COMMAND" | grep -q -- '--abort'; then
  exit 0
fi

# `git rebase --abort/--continue/--skip` finish or discard a rebase already
# in flight -- not the risk this guards, and blocking them would break the
# sanctioned `git pull --rebase` recovery mid-conflict.
if [ "$VERB" = "rebase" ] && printf '%s' "$COMMAND" | grep -qE -- '--(abort|continue|skip)'; then
  exit 0
fi

# --- 3. rebase/force-push on a shared rolling branch -----------------------
if [ "$VERB" = "rebase" ] || [ "$VERB" = "push" ]; then
  IS_FORCE_PUSH=0
  if [ "$VERB" = "push" ]; then
    # `-f` also matches inside a combined short-flag cluster (`-uf`,
    # `-fu`, ...) -- an ordinary git idiom bundling set-upstream and force
    # into one token. Matching `-f` only as a whole standalone token missed
    # every combined form, so `git push -uf origin <rolling-branch>` fell
    # through to the bare `[ "$VERB" = "push" ] && exit 0` below with
    # IS_FORCE_PUSH still 0 (bug hunt 2026-09-26, BUG-32). A single-dash
    # cluster can never collide with the double-dash `--force`/
    # `--force-with-lease` literals, so both alternatives coexist safely.
    printf '%s' "$COMMAND" | grep -qE -- '(^|[[:space:]])(-[a-zA-Z]*f[a-zA-Z]*|--force|--force-with-lease)([[:space:]=]|$)' && IS_FORCE_PUSH=1
  fi

  if [ "$VERB" = "rebase" ] || [ "$IS_FORCE_PUSH" -eq 1 ]; then
    # An explicit rolling-branch name in the command (e.g. a refspec target)
    # is enough to block a force-push without needing to resolve HEAD.
    #
    # Match the name as a whole token, never as a substring. `grep -qF` on the
    # whole command blocked `git push --force origin sparkle-metadata-backup`
    # as a force-push on `sparkle-metadata` -- a different branch, a legal
    # operation, and no override to get past it (BUG-10, ROADMAP.md Phase 54).
    # A rolling branch appears in a command bounded by whitespace, a `:` in a
    # refspec, or a `/` in a fully-qualified ref, so those are the boundaries;
    # `chore/sparkle-admin`'s own `/` is literal in an ERE and needs no
    # escaping, but the name is escaped anyway so a config value carrying a
    # regex metacharacter cannot widen the match.
    ROLLING_HIT=""
    if [ "$IS_FORCE_PUSH" -eq 1 ]; then
      for b in $ROLLING_BRANCHES; do
        b_re=$(printf '%s' "$b" | sed 's/[][\\.^$*+?(){}|]/\\&/g')
        printf '%s' "$COMMAND" | grep -qE -- "(^|[[:space:]:/])${b_re}([[:space:]:]|\$)" && ROLLING_HIT="$b"
      done
    fi

    if [ -z "$ROLLING_HIT" ]; then
      TARGET_DIR=$(printf '%s' "$COMMAND" | grep -oE -- '-C[[:space:]]+("[^"]+"|[^[:space:]]+)' | head -1 | sed -E 's/^-C[[:space:]]+//; s/^"(.*)"$/\1/')
      [ -z "$TARGET_DIR" ] && TARGET_DIR=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd // empty' 2>/dev/null)
      [ -z "$TARGET_DIR" ] && TARGET_DIR="."
      CURRENT_BRANCH=$(git -C "$TARGET_DIR" symbolic-ref --quiet --short HEAD 2>/dev/null)
      for b in $ROLLING_BRANCHES; do
        [ "$b" = "$CURRENT_BRANCH" ] && ROLLING_HIT="$b"
      done
    fi

    if [ -n "$ROLLING_HIT" ]; then
      VERB_DESC="rebase"
      [ "$IS_FORCE_PUSH" -eq 1 ] && VERB_DESC="force-push"
      {
        echo "protected-branch-guard: blocked a $VERB_DESC on '$ROLLING_HIT', a shared rolling branch."
        echo "It is append-only -- other writers may already have pushed to it -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
        echo "If your own push was rejected non-fast-forward, 'git pull --rebase origin $ROLLING_HIT' to replay your un-pushed commits is the sanctioned recovery."
      } >&2
      exit 2
    fi
  fi

  [ "$VERB" = "rebase" ] && exit 0
  [ "$VERB" = "push" ] && exit 0
fi

# --- 1. commit/merge on a protected branch ----------------------------------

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
