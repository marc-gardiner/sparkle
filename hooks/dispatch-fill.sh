#!/bin/bash
# PreToolUse hook on the Agent tool: put the lens and rules blocks into a Sparkle dispatch, so the
# session does not type them (docs/quality-programme-design.md
# § The lenses are pasted, "The hook fills the blocks").
#
# The standards dispatch has to carry every lens's text, because an agent told to read a lens file
# mostly did not (§ The lenses are pasted), and the rules block the same way. Typed by the session, that was about
# 40 KB of output per standards dispatch on Hello World. Now the session writes one fill line in
# place of each block (scripts/lib/lens-block.sh, THE FILL LINE):
#   === FILL LENSES dir=<worktree> quality=<quality.md> task=<task file> <changed file>... ===
#   === FILL RULES dir=<worktree> task=<task file> <changed file>... ===
# and this hook runs scripts/quality-lenses.sh --inject or scripts/agent-rules-select.sh --inject
# in <worktree> with those arguments, and puts the output in place of the line.
#
# HOW THE PROMPT CHANGES. The hook returns the call's whole input with the new prompt as
# `updatedInput`: "Modifies the tool's input parameters before execution. Replaces the entire
# input object, so include unchanged fields alongside modified ones."
# (https://code.claude.com/docs/en/hooks#pretooluse-decision-control). It pairs it with
# `permissionDecision: "allow"`, because "When your hook returns `updatedInput` with no
# `permissionDecision` in auto mode, Claude Code can deny the changed call"
# (https://code.claude.com/docs/en/hooks#pretooluse-updatedinput-in-auto-mode); "Deny and ask
# rules are still evaluated regardless of what the hook returns" (same page, decision control).
# A probe on Claude Code 2.1.325 (2026-11-15) showed, in auto, default and bypassPermissions
# modes, for a foreground and a background Agent call: the subagent's transcript starts with the
# changed prompt, and the Agent call's PostToolUse `tool_input.prompt` is the changed prompt too.
# In auto mode, without "allow", the call was denied ("a hook changed the call's input after auto
# mode reviewed it").
#
# WHAT IS PROVEN, AND BY WHOM. Nothing here records anything. hooks/dispatch-record.sh reads the
# PostToolUse `tool_input.prompt`, which is the filled prompt, and re-hashes each block exactly as
# it does a pasted one, so the `lenses=` and `rules=` fields come from what this hook put in.
# scripts/commit-guard.sh's lenses-delivered and rules-delivered and scripts/quality-evidence.sh read those fields, unchanged.
# A block pasted by hand still works and is still re-hashed: the hook touches only fill lines.
#
# A LINE IT CANNOT FILL. The words are handed to the loader as separate arguments, never through a
# shell, and a line with any character outside a path's is refused (fill_parse). A refused line,
# or a loader that fails, denies the dispatch with the reason, so the session learns at once and
# not at the commit; nothing is sent, so no block is recorded, and commit-guard's workers-dispatched and lenses-delivered refuse the commit
# until a dispatch carries the blocks. If this hook cannot run at all (no jq, a crash, a timeout),
# the call goes out with the fill line in it: that is a dispatch with no lens block, which commit-guard's lenses-delivered
# refuses, and the standards agent's lenses step stops on it. So hooks.json does not set
# onFailure block here: a crash would otherwise stop every Agent call in every project.
#
# WHICH CALLS. Only an Agent (or the older Task) call to a `sparkle:` agent, and only the lines
# that are fill lines; every other call and line is left as it is, and a prompt with no fill line
# gets no output at all. A prompt that only mentions a fill line mid-sentence has none.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

HERE="$(cd "$(dirname "$0")" && pwd)"
PLUGIN_ROOT="$(cd "$HERE/.." && pwd)"
# shellcheck source=lib/hook-common.sh
. "$HERE/lib/hook-common.sh"
hook_read_input

case "$HOOK_TOOL" in Task|Agent) ;; *) exit 0 ;; esac
case "$HOOK_SUBAGENT" in sparkle:*) ;; *) exit 0 ;; esac
case "$HOOK_PROMPT" in *'=== FILL '*) ;; *) exit 0 ;; esac

# shellcheck source=../scripts/lib/rules-block.sh
. "$PLUGIN_ROOT/scripts/lib/rules-block.sh" || exit 0

# deny <why> -- refuse the dispatch, telling the session why (shown to Claude).
deny() {
  jq -cn --arg r "Sparkle could not fill the $1 line in this dispatch: $2. Fix the line (context/build-steps/standards-check.md) or paste the loader's output in its place, and dispatch again." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

base="${HOOK_CWD:-.}"
base="${base//\\//}"
out="" filled=0
while IFS= read -r line || [ -n "$line" ]; do
  bare="${line%$'\r'}"
  if [[ $bare =~ $FILL_LINE_RE ]]; then
    kind="${BASH_REMATCH[1]}"
    words="${bare#*=== FILL "$kind"}"; words="${words%===*}"
    fill_parse "$words" "$base" || deny "FILL $kind" "$FILL_WHY"
    if [ "$kind" = LENSES ]; then lens_fill "$PLUGIN_ROOT" || deny "FILL $kind" "$FILL_WHY"
    else rules_fill "$PLUGIN_ROOT" || deny "FILL $kind" "$FILL_WHY"; fi
    out+="$FILL_OUT"$'\n'
    filled=$((filled + 1))
  else
    out+="$line"$'\n'
  fi
done <<< "$HOOK_PROMPT"
[ "$filled" -gt 0 ] || exit 0
# The here-string added one newline after the prompt, which the loop read as one more line end.
out="${out%$'\n'}"

# The new prompt goes to jq on stdin, not as an argument: 40 KB is past Windows' command-line
# limit.
{ printf '%s' "$HOOK_INPUT"; printf '%s' "$out" | jq -Rs .; } | jq -cs --arg n "$filled" '
  {hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "allow",
    permissionDecisionReason: ("Sparkle filled " + $n + " lens or rules block(s) from its loaders"),
    updatedInput: (.[0].tool_input + {prompt: .[1]})}}'
exit 0
