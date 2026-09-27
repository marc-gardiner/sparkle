#!/bin/bash
# PreToolUse backstop: block a `git commit`/`git push` that would introduce a
# recognizable credential into tracked history. See ROADMAP.md Phase 2.
#
# Defense in depth, not a replacement for GitHub secret scanning + push
# protection: push protection is a paid GitHub Advanced Security feature on
# private repos, so it cannot be assumed for Sparkle's downstream consumers,
# and it only fires at push time -- after Sparkle has auto-committed task
# files, learned rules, research evidence briefs, and user-pasted critique
# locally, and after any local history already carries the secret. This
# fires before either write lands.
#
# A sibling hook to hooks/protected-branch-guard.sh, not a check folded into
# it: different question (what content is entering history, not which
# branch/verb), different blast radius if either has a bug, and scanning
# diff content is real I/O on every commit -- worth being able to reason
# about, test, and disable independently of the branch/verb guard.
#
# Scope, deliberately narrow:
#   commit  -- scans `git diff --cached` (only ADDED lines: '+' not '+++'),
#              i.e. exactly the content this commit is about to introduce.
#              Deleted lines (a secret being removed) never block.
#              `-a` and a commit that names paths also take working-tree
#              content, so for those the unstaged diff is scanned too.
#   push    -- scans the commits about to leave the machine for the first
#              time: `git log -p --cc <upstream>..HEAD`, upstream resolved via
#              @{u}. No resolvable upstream (e.g. first `git push -u`) or an
#              unreasonably large outgoing range (>200 commits -- cost must
#              stay bounded, same principle as the characterization check in
#              ROADMAP.md Phase 2): skip with a graceful allow rather than
#              hang the hook or scan main's entire history by accident.
#
# Patterns are well-known credential SHAPES (cloud/VCS/SaaS token formats,
# private-key blocks, generic secret-looking assignments) -- not a general
# entropy scanner. False negatives are expected and acceptable: this is a
# local backstop for the common, recognizable case, not a replacement for
# GitHub's own (far broader) secret scanning.
#
# Claude Code PreToolUse hook contract: stdin carries tool_input.command;
# exit 2 blocks unconditionally, regardless of any JSON printed.
# https://code.claude.com/docs/en/hooks
#
# There is deliberately NO override -- same no-override convention as
# scripts/commit-guard.sh, scripts/pr-body-guard.sh, and
# hooks/protected-branch-guard.sh.

set -o pipefail

MAX_PUSH_COMMITS=200

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input
COMMAND="$HOOK_COMMAND"

# Fast path: not a `git commit`/`git push` invocation. No I/O below this
# line for the overwhelming majority of Bash calls.
VERBS_RE='commit|push'
printf '%s' "$COMMAND" | grep -qE "(^|[;&|]|[[:space:]])${HOOK_GIT_TOKENS}(${VERBS_RE})([[:space:]]|\$)" || exit 0

# Every git invocation in the command is scanned on its own (hook_each_git_segment
# in lib/hook-common.sh), in the directory it actually runs in. The old shape
# picked ONE verb for the whole command, with push outranking commit, so
# `git commit -m x && git push` was scanned as a push: the outgoing range
# `@{u}..HEAD` is computed BEFORE the commit exists, so the staged content -- the
# one thing the commit was about to introduce -- was never read, and with no
# upstream yet the hook exited 0 without scanning anything (bug hunt 2026-09-27).

# The added lines of a unified diff, minus the file headers.
#
# The header to exclude is the three-character '+++ ' one specifically. The
# old filter, '^\+[^+]', excluded every line with two leading plusses -- and an
# ADDED line whose OWN first character is '+' renders as '++...', so a
# credential on such a line was silently skipped (bug hunt 2026-08-28,
# BUG-03). Both the diff --cached and the log -p path read through here, so
# they cannot drift apart again.
added_lines() {
  grep -E '^\+' | grep -vE '^\+\+\+ '
}

# commits_all <segment> — true when the commit stages tracked changes itself:
# `-a`/`--all`, alone or inside a short-flag cluster (`-am "msg"`). Those
# changes are NOT in the index when this hook runs, so `git diff --cached` alone
# never saw them -- the most common one-liner commit shape skipped the scan
# entirely (bug hunt 2026-09-27). Only the arguments AFTER the subcommand are
# read, so a global flag such as `-c` is never mistaken for one.
commits_all() {
  local args
  args=$(hook_unquoted "$1" | sed -E 's/.*[[:space:]]commit([[:space:]]|$)//')
  printf ' %s' "$args" | grep -qE -- '[[:space:]](-[a-zA-Z]*a[a-zA-Z]*|--all)([[:space:]]|$)'
}

# commits_paths <segment> — true when the commit names paths:
# `git commit app.env -m x` commits those files' WORKING-TREE content, which is
# not in the index either, so it has the same blind spot `-a` had. Reading the
# pathspec means walking the arguments: a word that is not an option, and not the
# value of one that takes a separate value (`-m msg`, `-am msg`, `--author x`),
# is a path. Quoted spans become one placeholder word rather than vanishing, so
# `-m "msg" app.env` still reads `app.env` as the path and not as -m's value.
# Deliberately a superset: any path at all sends the whole unstaged diff to the
# scan, rather than parsing which files each pathspec matches.
commits_paths() {
  local args w take="" after_dd="" words
  args=$(printf '%s' "$1" | sed -E 's/"[^"]*"/Q/g; s/'"'"'[^'"'"']*'"'"'/Q/g' \
    | sed -E 's/.*[[:space:]]commit([[:space:]]|$)//')
  # read -a, not an unquoted `for w in $args`: an unquoted `-*` must stay one
  # word, not be glob-expanded against whatever directory the hook runs in.
  read -r -a words <<< "$args"
  for w in "${words[@]}"; do
    if [ -n "$after_dd" ]; then return 0; fi
    if [ -n "$take" ]; then take=""; continue; fi
    case "$w" in
      --) after_dd=yes ;;
      --pathspec-from-file*) return 0 ;;
      --message|--file|--reuse-message|--reedit-message|--author|--date|--template|--cleanup|--fixup|--squash|--trailer) take=yes ;;
      --*) ;;
      -*[mFCct]) take=yes ;;   # a short cluster whose LAST flag takes the next word
      -*) ;;
      [0-9]\>*|\>*|[0-9]\<*|\<*|\&\>*) ;;   # a redirection, not an argument
      *) return 0 ;;
    esac
  done
  return 1
}

# --- pattern set ------------------------------------------------------------
# label<TAB>regex. Case-sensitive: token prefixes are fixed-case by spec
# (AKIA is always uppercase, ghp_ is always lowercase).
CASE_SENSITIVE_PATTERNS='
AWS Access Key ID	AKIA[0-9A-Z]{16}
Private key block	-----BEGIN (RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----
GitHub token	gh[pousr]_[A-Za-z0-9]{36}
GitHub fine-grained PAT	github_pat_[A-Za-z0-9_]{22,}
Slack token	xox[baprs]-[0-9A-Za-z-]{10,}
Stripe live key	sk_live_[0-9a-zA-Z]{24,}
Google API key	AIza[0-9A-Za-z_-]{35}
'

# match_label <added-text> — the first pattern's label that matches, or empty.
match_label() {
  local label regex
  while IFS=$'\t' read -r label regex; do
    [ -z "$label" ] && continue
    if printf '%s\n' "$1" | grep -qE -- "$regex"; then
      printf '%s' "$label"
      return 0
    fi
  done <<< "$CASE_SENSITIVE_PATTERNS"

  # Generic "name = 'looks like a secret'" assignment, case-insensitive since
  # variable naming case varies (API_KEY, api_key, apiKey). The value's quotes
  # are optional: real .env files and shell `export` lines are conventionally
  # UNQUOTED (DATABASE_PASSWORD=abcdefgh12345678ijklmnop), and a
  # quote-mandatory pattern never matched that -- the single most common
  # secret-file convention defeating the one pattern meant to catch what the
  # vendor-specific formats above miss (bug hunt 2026-09-26, BUG-33).
  if printf '%s\n' "$1" | grep -qiE -- '(api[_-]?key|secret|password|passwd|access[_-]?key|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"']?[A-Za-z0-9/+=_-]{8,}["'"'"']?'; then
    printf '%s' "Generic secret-looking assignment"
  fi
  return 0
}

scan() {  # <verb> <dir> <segment>
  local verb="$1" dir="$2" seg="$3" added upstream count label
  # Not a git repo at all: nothing this hook can enforce -- allow.
  git -C "$dir" rev-parse --show-toplevel >/dev/null 2>&1 || return 0

  if [ "$verb" = "commit" ]; then
    added=$(git -C "$dir" diff --cached -U0 2>/dev/null | added_lines)
    if commits_all "$seg" || commits_paths "$seg"; then
      added="$added
$(git -C "$dir" diff -U0 2>/dev/null | added_lines)"
    fi
  else
    upstream=$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
    # No upstream to diff against (e.g. the first `git push -u`): nothing safe
    # to bound the scan by -- allow rather than guess a range.
    [ -z "$upstream" ] && return 0
    count=$(git -C "$dir" rev-list --count "$upstream..HEAD" 2>/dev/null)
    [ -z "$count" ] && return 0
    [ "$count" -eq 0 ] && return 0
    [ "$count" -gt "$MAX_PUSH_COMMITS" ] && return 0
    # --cc: plain `log -p` prints no diff at all for a merge commit, so a secret
    # typed while resolving a conflict was never read. The combined diff shows
    # only the hunks where the result matches NEITHER parent — the hand-resolved
    # content — so it adds little beyond what the merge itself introduced.
    added=$(git -C "$dir" log -p --cc "$upstream..HEAD" 2>/dev/null | added_lines)
  fi

  [ -z "${added//[[:space:]]/}" ] && return 0
  label=$(match_label "$added")
  [ -z "$label" ] && return 0

  {
    echo "secrets-scan-guard: blocked a $verb -- added content matches a known credential shape ($label)."
    echo "This is a local backstop, not a replacement for GitHub secret scanning -- see hooks/secrets-scan-guard.sh."
    echo "If this is a false positive (a test fixture, a doc example), rewrite it so it does not match the pattern -- e.g. break up the literal or use an obviously-fake placeholder value."
  } >&2
  exit 2
}

judged=0
judge() { judged=$((judged + 1)); scan "$@"; }
hook_each_git_segment "$VERBS_RE" judge

# The whole command matched a verb but no single segment did (a quoting shape the
# splitter cut through): fail closed the way the old whole-command reading did,
# scanning the staged diff in the payload's directory.
[ "$judged" -eq 0 ] && scan commit "${HOOK_CWD:-.}" "$COMMAND"

exit 0
