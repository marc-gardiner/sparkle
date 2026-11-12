#!/bin/bash
# PreToolUse write gate: block a `git commit` while a learned rule that fails
# scripts/rules-safety-guard.sh could enter it. See ROADMAP.md Phase 22.
#
# The learning step (context/learning.md, run by /sparkle:close and
# /sparkle:reflect) writes .sparkle/agent-rules/_learned/*.md and commits them
# on chore/sparkle-learning; this hook guards that commit like any other.
# The only scan used to be scripts/rules-index.sh, run after the rules were
# written: it leaves a rejected rule out of the index and exits 0, so the file
# itself was committed, pushed and merged anyway, a note in the index the only
# trace. This hook moves the same scan to before the commit: an unsafe learned
# rule is never committed.
#
# A sibling of hooks/secrets-scan-guard.sh, not a check folded into it: a
# different question (is this rule file safe to hand to an agent, not is this
# added line a credential) over whole files, not added lines.
#
# What is scanned, for every `git commit` segment, in the repository it runs in:
#   * the STAGED copy of each added or modified `_learned/` .md file, any
#     `.sparkle/` in the repository (`git show :<path>`), and
#   * the WORKING-TREE copy of each modified or untracked (not ignored) one.
# Deliberately a superset: `git commit -a`, a commit that names paths, and a
# `git add x && git commit` take working-tree content the index does not hold
# yet when this hook runs. Rather than read which of those shapes the command
# is, an unsafe rule anywhere in the working tree blocks the commit until it is
# reworded or removed. A deleted rule never blocks.
#
# The verdict is rules-safety-guard.sh's exit code, never a judgment here: 1
# blocks, and so does 2 (a rule the guard could not scan is not a safe rule).
#
# Not covered: a commit made outside Claude Code (no hook runs), and commits
# that `git merge`, `cherry-pick` or `rebase` create. Those carry rule files
# that were committed once already, through this gate when Claude made them.
#
# Claude Code PreToolUse hook contract: stdin carries tool_input.command;
# exit 2 blocks unconditionally, regardless of any JSON printed.
# https://code.claude.com/docs/en/hooks
#
# There is deliberately NO override -- same no-override convention as
# scripts/rules-safety-guard.sh, scripts/commit-guard.sh and the other hooks.

set -o pipefail

SAFETY="$(dirname "$0")/../scripts/rules-safety-guard.sh"
# The pathspec every learned rule matches, wherever .sparkle/ sits in the repo.
LEARNED=':(glob)**/.sparkle/agent-rules/_learned/**'

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input

# Fast path: not a `git commit`. No I/O for the overwhelming majority of calls.
hook_mentions_git 'commit' || exit 0

TMP=""
trap '[ -n "$TMP" ] && rm -f "$TMP"' EXIT

block() {  # <path> <copy> <guard output>
  local why
  why=$(printf '%s\n' "$3" | grep '^  - ' | head -n 1 | sed 's/^  - //')
  {
    echo "learned-rules-guard: blocked a commit -- the $2 copy of $1 fails scripts/rules-safety-guard.sh (${why:-it could not be scanned})."
    echo "A learned rule that fails the safety scan is never committed (ROADMAP.md Phase 22). Reword the rule so it does not match, or remove the file from the working tree, then commit again."
  } >&2
  exit 2
}

# judge <path> <copy> <file to scan>
judge() {
  local out
  out=$(bash "$SAFETY" "$3" 2>&1) && return 0
  block "$1" "$2" "$out"
}

check() {  # <verb> <dir> <segment>
  local top f
  top=$(git -C "$2" rev-parse --show-toplevel 2>/dev/null) || return 0
  if [ -z "$TMP" ]; then
    TMP=$(mktemp "${TMPDIR:-/tmp}/learned-rules-guard.XXXXXX") || block "a learned rule" staged "cannot create a temp file"
  fi
  while IFS= read -r -d '' f; do
    case $f in *.md) ;; *) continue ;; esac
    git -C "$top" show ":$f" > "$TMP" 2>/dev/null || block "$f" staged "cannot read it from the index"
    judge "$f" staged "$TMP"
  done < <(git -C "$top" -c core.quotepath=false diff --cached --name-only --no-renames --diff-filter=AM -z -- "$LEARNED" 2>/dev/null)
  while IFS= read -r -d '' f; do
    case $f in *.md) ;; *) continue ;; esac
    [ -f "$top/$f" ] || continue
    judge "$f" working-tree "$top/$f"
  done < <(git -C "$top" -c core.quotepath=false diff --name-only --no-renames --diff-filter=AM -z -- "$LEARNED" 2>/dev/null
           git -C "$top" -c core.quotepath=false ls-files -z --others --exclude-standard -- "$LEARNED" 2>/dev/null)
  return 0
}

judged=0
count_and_check() { judged=$((judged + 1)); check "$@"; }
hook_each_git_segment 'commit' count_and_check

# The command could run a commit but no segment ran git at all (a shape the
# splitter cannot read): fail closed, checking the payload's directory, the
# same fallback hooks/secrets-scan-guard.sh uses.
[ "$judged" -eq 0 ] && [ "${HOOK_GIT_SEEN:-0}" -eq 0 ] && check commit "${HOOK_CWD:-.}" "$HOOK_COMMAND"

exit 0
