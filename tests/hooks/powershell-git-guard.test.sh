#!/usr/bin/env bash
# Tests for hooks/powershell-git-guard.sh -- the PreToolUse hook on the PowerShell tool that
# blocks a `git commit` or `git push` and says to use the Bash tool, since every commit guard
# reads Bash commands only (bug hunt 2026-11-13, CR-400). Payloads follow
# https://code.claude.com/docs/en/hooks#powershell: tool_name PowerShell, tool_input.command.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
HOOK="$ROOT/hooks/powershell-git-guard.sh"

# ps <command> -- pipes a PreToolUse PowerShell payload into the hook; STATUS, OUTPUT.
ps() {
  local json
  json=$(jq -n --arg cmd "$1" '{hook_event_name:"PreToolUse", tool_name:"PowerShell", tool_input:{command:$cmd}, cwd:"C:/w"}')
  OUTPUT=$(printf '%s' "$json" | bash "$HOOK" 2>&1)
  STATUS=$?
}

for c in 'git commit -m "x"' \
         'git push -u origin feat/x' \
         'git -C C:\w add -A; git -C C:\w commit -m x' \
         'Set-Location C:\w && git commit -am x' \
         'git.exe commit -m x' \
         "& 'C:\\Program Files\\Git\\cmd\\git.exe' commit -m x" \
         "git -C C:\\w \`"$'\r\n'"  commit -m x" \
         'git ci -m x' \
         'git -c alias.ci=commit ci -m x'; do
  one=${c//$'\r'/ }
  t "a PowerShell call that could commit or push is blocked: ${one//$'\n'/ }"
    ps "$c"
    expect_exit 2
    expect_out "with the Bash tool instead"
done

for c in 'git status' 'git log --oneline -5' 'Get-ChildItem -Recurse' 'Write-Output "committed"' 'git diff --stat'; do
  t "control: a PowerShell call that cannot commit or push goes ahead: $c"
    ps "$c"
    expect_exit 0
done

t "without jq, a PowerShell git commit is still blocked, and other calls go ahead"
  NOJQ="$TEST_TMP/nojq-bin"; mkdir -p "$NOJQ"
  for tool in cat dirname; do printf '#!/bin/sh\nexec %s "$@"\n' "$(command -v "$tool")" > "$NOJQ/$tool"; chmod +x "$NOJQ/$tool"; done
  OUTPUT=$(printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"PowerShell","tool_input":{"command":"git commit -m x"}}' \
    | PATH="$NOJQ" "$BASH" "$HOOK" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "with the Bash tool instead"
  OUTPUT=$(printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"PowerShell","tool_input":{"command":"Get-ChildItem"}}' \
    | PATH="$NOJQ" "$BASH" "$HOOK" 2>&1); STATUS=$?
  expect_exit 0

t "hooks.json runs it on PreToolUse for the PowerShell tool, with onFailure block"
  OUTPUT=$(jq -r '.hooks.PreToolUse[]? | select(.matcher == "PowerShell") | .hooks[]? | "\(.command)|\(.onFailure // "-")"' "$ROOT/hooks/hooks.json" | tr -d '\r'); STATUS=$?
  expect_out "bash \${CLAUDE_PLUGIN_ROOT}/hooks/powershell-git-guard.sh|block"
