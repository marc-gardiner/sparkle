#!/usr/bin/env bash
# powershell-git-guard.sh — PreToolUse hook on the PowerShell tool: blocks a `git commit` or
# `git push` run through it, and says to use the Bash tool.
#
# WHY. Claude Code offers a PowerShell tool next to Bash on Windows
# (https://code.claude.com/docs/en/hooks#powershell: tool_name `PowerShell`, the command in
# tool_input.command, the same fields as Bash). Every commit guard in hooks/hooks.json —
# protected-branch-guard, secrets-scan-guard, learned-rules-guard, task-commit-guard — reads
# shell commands and is matched to `Bash` only, so a commit or push made through PowerShell met
# none of them (bug hunt 2026-11-13, CR-400). Teaching each guard PowerShell's grammar is a
# second parser to keep right; sending commits and pushes back to Bash keeps one.
#
# WHAT. A superset, as the no-jq check in lib/hook-common.sh is: `git` (or `git.exe`, quoted
# or not, any path before it), then any words, then `commit` or `push` as a word; or a git
# invocation whose subcommand is not one of git's own, which may be an alias for either
# (_hook_maybe_alias). The pattern reads a line break as a space, so PowerShell's backtick
# continuation cannot split the words apart. Exit 2 blocks the call
# (https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event).
#
# FAILS CLOSED. Without jq, or on a payload jq cannot read, the raw payload is checked instead
# of the command, so a commit is still blocked (and so might be a call whose description alone
# names one: the Bash tool runs it). hooks.json sets onFailure block, so a crash blocks too.
# Every other PowerShell command goes ahead.

set -o pipefail

# shellcheck source=lib/hook-common.sh
. "$(dirname "$0")/lib/hook-common.sh"
hook_read_input

one=${HOOK_COMMAND:-$HOOK_INPUT}
HOOK_COMMAND=$one

PS_GIT='(^|[^[:alnum:]_.-])git(\.exe)?["'"'"']?([[:space:]]+[^[:space:]]+)*[[:space:]]+(commit|push)([^[:alnum:]_-]|$)'
if [[ $one =~ $PS_GIT ]] || _hook_maybe_alias; then
  {
    echo "powershell-git-guard: blocked a git commit or push run through the PowerShell tool -- Sparkle's commit guards (protected branches, secrets, learned rules, the commit guard) read Bash commands only."
    echo "Run git commit and git push with the Bash tool instead."
  } >&2
  exit 2
fi
exit 0
