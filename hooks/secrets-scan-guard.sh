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
#   push    -- scans the commits about to leave the machine for the first
#              time: `git log -p <upstream>..HEAD`, upstream resolved via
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

HOOK_INPUT=$(cat)
COMMAND=$(printf '%s' "$HOOK_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

# Fast path: not a `git commit`/`git push` invocation. No I/O below this
# line for the overwhelming majority of Bash calls.
#
# The token group tolerates ANY global git flag between `git` and the
# subcommand -- `-C <path>` (quoted or not), but also `-c key=val`,
# `--git-dir=`, `--no-pager`, and anything else -- not just `-C`. A narrower
# alternation that only tolerated `-C` matched no verb at all for
# `git -c commit.gpgsign=false commit`, so `[ -z "$VERB_MATCH" ] && exit 0`
# fired and the staged diff was never scanned (bug hunt 2026-09-26, BUG-31,
# shared root cause with hooks/protected-branch-guard.sh). The tolerant shape
# already existed in hooks/workflow-transition-guard.sh; this reuses it.
VERB_MATCH=$(printf '%s' "$COMMAND" | grep -oE '(^|[;&|]|[[:space:]])git([[:space:]]+("[^"]*"|[^[:space:]]+))*[[:space:]]+(commit|push)([[:space:]]|$)')
[ -z "$VERB_MATCH" ] && exit 0

# The verb is the SUBCOMMAND token -- the last word of each match -- not any
# verb-shaped word elsewhere in the matched fragment, which also spans the
# `-C <path>` argument. Grepping the whole fragment meant `git -C
# /repos/push-service commit` was scanned as a PUSH: @{u} does not resolve,
# the hook exits 0, and the staged diff -- the content the commit is about to
# introduce -- was never scanned at all (bug hunt 2026-08-28, BUG-02; the
# same defect and the same fix as hooks/protected-branch-guard.sh, BUG-01).
#
# grep -oE emits one match per line and every match ENDS with its subcommand,
# so anchoring at end-of-line picks the verb out of each. If the extraction
# somehow yields nothing, VERB stays "commit" -- the branch that scans the
# staged diff, so the failure mode stays closed.
VERBS=$(printf '%s\n' "$VERB_MATCH" | grep -oE '(commit|push)[[:space:]]?$' | tr -d '[:space:]')

VERB="commit"
printf '%s\n' "$VERBS" | grep -qx 'push' && VERB="push"

TARGET_DIR=$(printf '%s' "$COMMAND" | grep -oE -- '-C[[:space:]]+("[^"]+"|[^[:space:]]+)' | head -1 | sed -E 's/^-C[[:space:]]+//; s/^"(.*)"$/\1/')
[ -z "$TARGET_DIR" ] && TARGET_DIR=$(printf '%s' "$HOOK_INPUT" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$TARGET_DIR" ] && TARGET_DIR="."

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

# Not a git repo at all: nothing this hook can enforce -- allow.
git -C "$TARGET_DIR" rev-parse --show-toplevel >/dev/null 2>&1 || exit 0

if [ "$VERB" = "commit" ]; then
  ADDED=$(git -C "$TARGET_DIR" diff --cached -U0 2>/dev/null | added_lines)
else
  UPSTREAM=$(git -C "$TARGET_DIR" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
  # No upstream to diff against (e.g. the first `git push -u`): nothing safe
  # to bound the scan by -- allow rather than guess a range.
  [ -z "$UPSTREAM" ] && exit 0
  COMMIT_COUNT=$(git -C "$TARGET_DIR" rev-list --count "$UPSTREAM..HEAD" 2>/dev/null)
  [ -z "$COMMIT_COUNT" ] && exit 0
  [ "$COMMIT_COUNT" -eq 0 ] && exit 0
  [ "$COMMIT_COUNT" -gt "$MAX_PUSH_COMMITS" ] && exit 0
  ADDED=$(git -C "$TARGET_DIR" log -p "$UPSTREAM..HEAD" 2>/dev/null | added_lines)
fi

[ -z "$ADDED" ] && exit 0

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

MATCH_LABEL=""
while IFS=$'\t' read -r label regex; do
  [ -z "$label" ] && continue
  if printf '%s\n' "$ADDED" | grep -qE -- "$regex"; then
    MATCH_LABEL="$label"
    break
  fi
done <<< "$CASE_SENSITIVE_PATTERNS"

# Generic "name = 'looks like a secret'" assignment, case-insensitive since
# variable naming case varies (API_KEY, api_key, apiKey). The value's quotes
# are optional: real .env files and shell `export` lines are conventionally
# UNQUOTED (DATABASE_PASSWORD=abcdefgh12345678ijklmnop), and a
# quote-mandatory pattern never matched that -- the single most common
# secret-file convention defeating the one pattern meant to catch what the
# vendor-specific formats above miss (bug hunt 2026-09-26, BUG-33).
if [ -z "$MATCH_LABEL" ]; then
  if printf '%s\n' "$ADDED" | grep -qiE -- '(api[_-]?key|secret|password|passwd|access[_-]?key|private[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"']?[A-Za-z0-9/+=_-]{8,}["'"'"']?'; then
    MATCH_LABEL="Generic secret-looking assignment"
  fi
fi

[ -z "$MATCH_LABEL" ] && exit 0

{
  echo "secrets-scan-guard: blocked a $VERB -- added content matches a known credential shape ($MATCH_LABEL)."
  echo "This is a local backstop, not a replacement for GitHub secret scanning -- see hooks/secrets-scan-guard.sh."
  echo "If this is a false positive (a test fixture, a doc example), rewrite it so it does not match the pattern -- e.g. break up the literal or use an obviously-fake placeholder value."
} >&2
exit 2
