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
#    specifically (commands/close.md, context/git-operations.md) --
#    catching only `commit` would leave that half of the documented
#    invariant unenforced while the prose claims it is. `git merge --abort`
#    is exempted: it discards a merge in progress rather than landing one,
#    so it is the safe case, not the risk.
#
# 2. Never `gh pr merge` -- unconditional, no config lookup. commands/close.md
#    and context/close/merge-and-pr.md both state "never auto-merge the PR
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

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input
COMMAND="$HOOK_COMMAND"

# --- 2. `gh pr merge` -- unconditional, no I/O, checked first -------------
if printf '%s' "$COMMAND" | grep -qE '(^|[;&|]|[[:space:]])gh[[:space:]]+pr[[:space:]]+merge([[:space:]]|$)'; then
  {
    echo "protected-branch-guard: blocked 'gh pr merge' -- Sparkle never auto-merges a PR under any condition."
    echo "See \${CLAUDE_PLUGIN_ROOT}/commands/close.md and \${CLAUDE_PLUGIN_ROOT}/context/close/merge-and-pr.md."
    echo "Merge it yourself once you're satisfied, or ask a human to."
  } >&2
  exit 2
fi

# Fast path: not a `git commit`/`git merge`/`git rebase`/`git push` invocation.
# No I/O below this line for the overwhelming majority of Bash calls.
VERBS_RE='commit|merge|rebase|push'
printf '%s' "$COMMAND" | grep -qE "(^|[;&|]|[[:space:]])${HOOK_GIT_TOKENS}(${VERBS_RE})([[:space:]]|\$)" || exit 0

# EVERY git invocation in the command is judged on its own (hook_each_git_segment
# in lib/hook-common.sh). The old shape picked ONE verb for the whole command by
# precedence (push > rebase > merge > commit), so `git commit -m x && git push`
# was typed as a push, took the push branch, and exited 0 -- a commit straight
# onto a protected branch sailed through invariant 1 whenever it was chained
# with a push, which is how agents usually write it. The same whole-command
# reading exempted `git merge --abort; git merge feature` (the second merge
# lands) because `--abort` appeared SOMEWHERE in the command, and judged
# `cd <worktree> && git commit` against the session's directory rather than the
# worktree the commit lands in (bug hunt 2026-09-27).

# rolling_block <what> <branch> — the append-only rolling-branch refusal.
rolling_block() {
  {
    echo "protected-branch-guard: blocked a $1 on '$2', a shared rolling branch."
    echo "It is append-only -- other writers may already have pushed to it -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
    echo "If your own push was rejected non-fast-forward, 'git pull --rebase origin $2' to replay your un-pushed commits is the sanctioned recovery."
  } >&2
  exit 2
}

# --- 3. rebase/force-push on a shared rolling branch -----------------------
check_rolling() {  # <rebase|force-push> <dir> <segment>
  local what="$1" dir="$2" seg="$3" b b_re current
  if [ "$what" = "force-push" ]; then
    # An explicit rolling-branch name in the command (e.g. a refspec target)
    # is enough to block a force-push without needing to resolve HEAD.
    #
    # Match the name as a whole token, never as a substring: `sparkle-metadata-
    # backup` is a different branch (BUG-10, ROADMAP.md Phase 54). A rolling
    # branch appears bounded by whitespace, a `:` in a refspec, a `/` in a
    # fully-qualified ref, or the `+` of a forcing refspec; the name is escaped
    # so a regex metacharacter cannot widen the match.
    for b in $ROLLING_BRANCHES; do
      b_re=$(printf '%s' "$b" | sed 's/[][\\.^$*+?(){}|]/\\&/g')
      printf '%s' "$seg" | grep -qE -- "(^|[[:space:]:/+])${b_re}([[:space:]:]|\$)" && rolling_block "$what" "$b"
    done
  fi
  current=$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null)
  for b in $ROLLING_BRANCHES; do
    [ "$b" = "$current" ] && rolling_block "$what" "$b"
  done
  return 0
}

# is_force_push <segment> — `--force`, `--force-with-lease` ("safer" still
# rewrites shared history), `-f` alone or inside a short-flag cluster (`-uf`,
# BUG-32), or a `+<refspec>`: a leading `+` on a refspec is git's per-ref force
# flag (https://git-scm.com/docs/git-push#Documentation/git-push.txt-ltrefspecgt82308203),
# and `git push origin +HEAD:sparkle-metadata` rewrote a rolling branch with no
# force flag in sight (bug hunt 2026-09-27).
is_force_push() {
  printf '%s' "$1" | grep -qE -- '(^|[[:space:]])(-[a-zA-Z]*f[a-zA-Z]*|--force|--force-with-lease)([[:space:]=]|$)' && return 0
  printf '%s' "$1" | grep -qE -- '[[:space:]]push([[:space:]]+[^[:space:]]+)*[[:space:]]+\+[^[:space:]]'
}

# --- 1. commit/merge on a protected branch ----------------------------------
check_protected() {  # <commit|merge> <dir>
  local verb="$1" dir="$2" root config current raw list b
  # Not a git repo, no Sparkle config, or detached HEAD: nothing this hook can
  # enforce -- allow and let the normal permission flow handle it.
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
  config="$root/.sparkle/sparkle-config.md"
  [ -f "$config" ] || return 0
  current=$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null) || return 0

  raw=$(grep -oE 'protected_branches:[[:space:]]*\[[^]]*\]' "$config" | head -1)
  [ -z "$raw" ] && return 0

  # "protected_branches: [dev, main]" -> "dev main". Quotes are stripped:
  # `["main", 'dev']` is the same YAML list, and matching the quoted spelling
  # against the bare branch name failed OPEN on every quoted entry (bug hunt
  # 2026-09-27).
  list=$(printf '%s' "$raw" | sed -E 's/^protected_branches:[[:space:]]*\[//; s/\]$//; s/,[[:space:]]*/ /g' | tr -d "\"'")

  for b in $list; do
    b=$(printf '%s' "$b" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    if [ "$b" = "$current" ]; then
      {
        echo "protected-branch-guard: blocked a $verb on '$current', which is in protected_branches ($list)."
        echo "All writes to a protected branch go through a PR -- see \${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md."
        echo "Branch to feature/<slug>, task/<slug>, or chore/sparkle-admin instead."
      } >&2
      exit 2
    fi
  done
  return 0
}

judged=0
judge() {  # <verb> <dir> <segment>
  judged=$((judged + 1))
  case "$1" in
    commit) check_protected commit "$2" ;;
    # `git merge --abort` discards, it does not land -- not the risk this guards.
    merge)  hook_unquoted "$3" | grep -qE -- '(^|[[:space:]])--abort([[:space:]]|$)' || check_protected merge "$2" ;;
    # `git rebase --abort/--continue/--skip` finish or discard a rebase already in
    # flight -- blocking them would break the sanctioned `git pull --rebase`
    # recovery mid-conflict.
    rebase) hook_unquoted "$3" | grep -qE -- '(^|[[:space:]])--(abort|continue|skip)([[:space:]]|$)' || check_rolling rebase "$2" "$3" ;;
    push)   is_force_push "$(hook_unquoted "$3")" && check_rolling force-push "$2" "$3" ;;
  esac
  return 0
}

hook_each_git_segment "$VERBS_RE" judge

# The whole command matched a verb but no single segment did (a quoting shape the
# splitter cut through). Fail closed the way the old whole-command reading did:
# judge it as a commit in the payload's directory.
[ "$judged" -eq 0 ] && check_protected commit "${HOOK_CWD:-.}"

exit 0
