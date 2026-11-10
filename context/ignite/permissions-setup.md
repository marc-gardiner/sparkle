# Session Logging and the Deny List

**Purpose**: Tell the user how to switch session logging on, and set the project's deny list.

#### Session logging: nothing to copy

Ignite copies **no** session-logging script into the project and writes **no** `SessionEnd` hook into `.claude/settings.local.json`. The plugin already ships the one hook, in `hooks/hooks.json`: its `SessionEnd` entry runs `${CLAUDE_PLUGIN_ROOT}/templates/claude_hook_session_end.sh`. The scripts stay in the plugin and upgrade when the plugin does. A second `SessionEnd` entry in the project would run the hook twice.

Logging is off until the user turns it on. The switch is the environment variable `SPARKLE_SESSION_LOGS=1`; the wrapper script checks it and writes nothing otherwise. Tell the user, in the final summary:

```
SESSION LOGGING: off (nothing was copied into this project)
  To switch it on, add this to .claude/settings.local.json (or settings.json):
    { "env": { "SPARKLE_SESSION_LOGS": "1", "CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS": "30000" } }
  Logs are written to .untracked/agent-logs/claude/ (gitignored); /sparkle:reflect reads them.
```

**Why the second variable.** Claude Code gives `SessionEnd` hooks a 1.5 second budget by default. A per-hook `timeout` in a settings file raises it (up to 60 seconds), but the [hooks reference, SessionEnd section](https://code.claude.com/docs/en/hooks#sessionend) says "Timeouts set on plugin-provided hooks don't raise the budget." So the `"timeout": 60` on the plugin's own entry in `hooks/hooks.json` does not lift the 1.5 second budget; the user's `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` (milliseconds) does. Without it the log converter can be cut off on a long session.

Do not turn logging on for the user and do not write the `env` block unasked. It is a personal setting.

**`.gitignore`.** Make sure it covers `.untracked/` (ignite's one `.gitignore` edit adds it if missing). Logs and telemetry write under `.untracked/`, so no separate entries are needed.

---

#### Configure `.claude/settings.local.json` (Deny List)

**Purpose**: Set up the boundary (`deny`) list. Ignite neither asks about nor writes `permissions.defaultMode`.

**Why ignite leaves the permission mode alone.** On Claude Code v2.1.283 or later, interactive terminal and VS Code sessions already start in `auto` mode, on every plan. And a `defaultMode: "auto"` written into `.claude/settings.json` or `.claude/settings.local.json` does not take effect; it only works from `~/.claude/settings.json` or managed settings. Both are stated in the [permission modes docs](https://code.claude.com/docs/en/permission-modes), § Which mode a session starts in. So a question here could change nothing. A session that is not in `auto` (an older Claude Code, `claude -p`, or an organization that turned `auto` off) prompts for routine operations; that is the user's or their organization's setting, not Sparkle's.

**Why no `allow` list.** Under `defaultMode: auto`, Claude Code *"auto-approves tool calls with background safety checks that verify actions align with your request"* — an allowlist adds nothing under that mode, since prompts are already suppressed. Under any other mode, the project has opted into being asked, and writing ~55 grants into the user's own settings file overrides that choice more than the prompts it saves inconveniences them. That is not Sparkle's call to make. **`deny` is the part `auto` cannot replace** — it is evaluated first (deny → ask → allow, first match wins) and blocks specific actions regardless of mode, so it stays.

> **NEVER overwrite an existing `.claude/settings.local.json`.** This file is user-authored — it may hold the user's own permissions, hooks, MCP config, and enabled plugins. A wholesale rewrite (or a "replace the whole file? [y/N]" prompt) is **prohibited**. Always perform a true deep-merge that *adds* sparkle's missing entries and *preserves everything already there*. If you cannot merge programmatically, show the user a diff of **only the additions** and ask to apply just those — never present the full file for replacement.

**Read existing `.claude/settings.local.json`** if it exists (parse it as JSON; if it's malformed, do not overwrite — report the parse error and show the additions for the user to merge by hand).

**Deep-merge the following configuration** into the existing object, preserving every existing user-added entry (extra `allow`/`deny` patterns, hooks, enabled plugins, and any unknown keys):

```json
{
  "permissions": {
    "deny": [
      "Bash(rm -rf *)",
      "Bash(sudo *)",
      "Bash(curl *)",
      "Bash(wget *)",
      "Edit(.env)",
      "Edit(.env.*)",
      "Edit(~/.ssh/**)"
    ]
  }
}
```

**Deep-merge rules** (the result must be a strict superset of the existing file — no existing key, array element, or value is ever removed or replaced):

1. **hooks**: never touched. Ignite writes no hook; every existing `hooks` block and event (`SessionEnd`, `PreToolUse`, `PostToolUse`, `Stop`, etc.) is preserved exactly.
2. **permissions.deny**: Union with the existing array — add missing entries; never remove existing ones.
3. **permissions.allow**: never touched by this merge — an existing user-authored allowlist is left exactly as found, and none is added.
4. **defaultMode**: never touched; an existing value is preserved exactly.
5. **All other top-level keys** (e.g., `enabledPlugins`, `model`, `env`, custom keys): preserve as-is, untouched.

**How to apply the merge:**
- **Preferred** — compute the merged object in memory (start from the parsed existing object, add only the missing pieces per the rules above) and write the complete merged result back. Do not drop keys you didn't recognize.
- **If the file does not exist** — write the configuration above as the new file.
- **If you can't safely merge** (malformed JSON, ambiguous structure, or the user declines an automated merge) — present a diff of **only the additions** (the specific `deny` lines that are missing) and ask the user to apply those. Do **not** offer to replace the file.

**Display summary:**
```
PERMISSIONS CONFIGURED (.claude/settings.local.json)
  Deny:  [N] patterns (rm -rf, sudo, curl, wget, .env files, SSH keys)

  To customize: Edit .claude/settings.local.json → permissions
```

**Why these defaults:**
- **Deny rm -rf, sudo, curl, wget** — prevents destructive or network operations without explicit approval, regardless of mode
- **Deny .env, SSH** — prevents accidental exposure of secrets, regardless of mode
- **No allow list** — `auto` mode already suppresses prompts for everything not denied; outside `auto`, prompting is the user's own choice and Sparkle does not override it
