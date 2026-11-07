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
#              content, so for those the unstaged diff is scanned too. So does
#              a commit that an earlier `git add`/`git stage` in the same
#              command feeds (`git add x && git commit`): the hook runs before
#              the add, so the unstaged diff and every untracked file that is
#              not ignored are scanned as well (bug hunt 2026-11-07, BUG-276).
#   push    -- scans the commits about to leave the machine for the first
#              time: `git log -p --cc <pushed refs> --not --remotes <HEAD's
#              upstream>`, where the pushed refs come from the command itself
#              (its refspecs, `--all`, `--tags`; none means the current
#              branch). A branch's first `git push -u` is scanned too: no
#              remote-tracking ref has its commits yet, which is exactly what
#              the range says (bug hunt 2026-11-06, BUG-106 and BUG-119). An
#              unreasonably large outgoing range (>200 commits -- cost must
#              stay bounded, same principle as the characterization check in
#              ROADMAP.md Phase 2): skip with a graceful allow rather than
#              hang the hook or scan a whole history by accident.
#
# Every diff is read with --no-color --no-ext-diff --no-textconv: a repo's
# `color.ui = always`, an external diff driver or a textconv filter changes what
# the parser below sees, and `color.ui = always` once hid every added line from
# it (BUG-107).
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
hook_mentions_git "$VERBS_RE" || exit 0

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
Private key block	-----BEGIN ((RSA|EC|DSA|OPENSSH|ENCRYPTED) )?PRIVATE KEY-----|-----BEGIN PGP PRIVATE KEY BLOCK-----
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

# push_revs <dir> — what the `git push` hook_git_parse just read (HG_ARGS)
# sends, one rev-list argument per line: each refspec's source (the part before
# `:`, a leading `+` dropped) that resolves to a commit, `--branches` for
# `--all`/`--mirror`, `--tags` for `--tags`/`--mirror`, and `HEAD` when it names
# no refspec. The old scan read HEAD's `@{u}..HEAD` whatever the push named, so
# `git push origin other-branch` from an up-to-date branch scanned nothing
# (BUG-106). The first word after the options is the remote, never a refspec.
push_revs() {
  local a take="" k=0 src refspecs=0
  for a in "${HG_ARGS[@]}"; do
    if [ -n "$take" ]; then take=""; continue; fi
    case $a in
      --repo|-o|--push-option|--receive-pack|--exec) take=yes ;;
      --all|--branches) printf '%s
' --branches ;;
      --tags) printf '%s
' --tags ;;
      --mirror) printf '%s
' --branches --tags ;;
      -*) ;;
      *) k=$((k + 1)); [ "$k" -eq 1 ] && continue
         refspecs=$((refspecs + 1))
         src=${a#+}; src=${src%%:*}
         [ -n "$src" ] || continue
         git -C "$1" rev-parse --verify --quiet "$src^{commit}" >/dev/null 2>&1 && printf '%s
' "$src" ;;
    esac
  done
  [ "$refspecs" -eq 0 ] && printf '%s
' HEAD
  return 0
}

# untracked_lines <dir> — the content of every untracked file in <dir>'s
# repository that is not ignored: what a `git add -A` or `git add <new file>`
# before the commit would stage. A file over 1 MB is read only to that size.
untracked_lines() {
  local top f
  top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 0
  git -C "$top" ls-files -z --others --exclude-standard 2>/dev/null \
    | while IFS= read -r -d '' f; do
        [ -f "$top/$f" ] && head -c 1048576 "$top/$f" 2>/dev/null && echo
      done
}

# A `git add`/`git stage` segment earlier in the command, by the repository it
# stages into (its top level, space-separated). The hook runs before the whole
# command, so nothing that add stages is in the index yet when it looks.
ADDED_TOPS=" "

scan() {  # <verb> <dir> <segment>
  local verb="$1" dir="$2" seg="$3" added upstream count label
  local -a revs=()
  # Not a git repo at all: nothing this hook can enforce -- allow.
  git -C "$dir" rev-parse --show-toplevel >/dev/null 2>&1 || return 0

  if [ "$verb" = "add" ] || [ "$verb" = "stage" ]; then
    ADDED_TOPS="$ADDED_TOPS$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) "
    return 0
  fi

  if [ "$verb" = "commit" ]; then
    added=$(git -C "$dir" diff --cached --no-color --no-ext-diff --no-textconv -U0 2>/dev/null | added_lines)
    if commits_all "$seg" || commits_paths "$seg" || added_before "$dir"; then
      added="$added
$(git -C "$dir" diff --no-color --no-ext-diff --no-textconv -U0 2>/dev/null | added_lines)"
    fi
    if added_before "$dir"; then
      added="$added
$(untracked_lines "$dir")"
    fi
  else
    while IFS= read -r label; do revs+=("$label"); done < <(push_revs "$dir")
    [ "${#revs[@]}" -gt 0 ] || return 0
    # Commits no remote-tracking ref has: the ones leaving the machine for the
    # first time. HEAD's upstream is excluded too, for an upstream that is not a
    # remote-tracking ref (`branch.<name>.remote = .`).
    upstream=$(git -C "$dir" rev-parse --verify --quiet '@{u}' 2>/dev/null)
    revs+=(--not --remotes ${upstream:+"$upstream"})
    count=$(git -C "$dir" rev-list --count "${revs[@]}" 2>/dev/null)
    [ -z "$count" ] && return 0
    [ "$count" -eq 0 ] && return 0
    [ "$count" -gt "$MAX_PUSH_COMMITS" ] && return 0
    # --cc: plain `log -p` prints no diff at all for a merge commit, so a secret
    # typed while resolving a conflict was never read. The combined diff shows
    # only the hunks where the result matches NEITHER parent — the hand-resolved
    # content — so it adds little beyond what the merge itself introduced.
    added=$(git -C "$dir" log -p --cc --no-color --no-ext-diff --no-textconv "${revs[@]}" 2>/dev/null | added_lines)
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

# added_before <dir> — true when an earlier segment ran `git add`/`git stage` in
# <dir>'s repository.
added_before() {
  local top
  top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 1
  case $ADDED_TOPS in *" $top "*) return 0 ;; esac
  return 1
}

judged=0
judge() { judged=$((judged + 1)); scan "$@"; }
# add and stage are walked too, never scanned: they only mark the repository
# for the commit that follows them.
hook_each_git_segment "$VERBS_RE|add|stage" judge

# The whole command could run a verb but no segment ran git at all (a shape the
# splitter cannot read): fail closed the way the old whole-command reading did,
# scanning the staged diff in the payload's directory. A segment that ran git
# with another subcommand is a reading, not a miss (BUG-100).
[ "$judged" -eq 0 ] && [ "${HOOK_GIT_SEEN:-0}" -eq 0 ] && scan commit "${HOOK_CWD:-.}" "$COMMAND"

exit 0
