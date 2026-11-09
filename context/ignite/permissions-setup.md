# Session Logging, Deny List and `defaultMode`

**Purpose**: Tell the user how to switch session logging on, and set the project's deny list and `defaultMode`.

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

**Existing projects.** A project ignited by an older version may still hold `.agent-logs/*.sh` and `*.py` copies, and a `SessionEnd` entry in `.claude/settings.local.json` that runs them. Ignite does not touch either. Say once that the user can delete them: the plugin's hook does the work now, and the old entry runs it a second time.

---

#### Configure `.claude/settings.local.json` (Deny List + `defaultMode`)

**Purpose**: Set up the boundary (`deny`) list, and make sure the project's `defaultMode` is one the user actually chose.

**Why no `allow` list.** Under `defaultMode: auto`, Claude Code *"auto-approves tool calls with background safety checks that verify actions align with your request"* — an allowlist adds nothing under that mode, since prompts are already suppressed. Under any other mode, the project has opted into being asked, and writing ~55 grants into the user's own settings file overrides that choice more than the prompts it saves inconveniences them. That is not Sparkle's call to make. **`deny` is the part `auto` cannot replace** — it is evaluated first (deny → ask → allow, first match wins) and blocks specific actions regardless of mode, so it stays.

> **NEVER overwrite an existing `.claude/settings.local.json`.** This file is user-authored — it may hold the user's own permissions, hooks, MCP config, and enabled plugins. A wholesale rewrite (or a "replace the whole file? [y/N]" prompt) is **prohibited**. Always perform a true deep-merge that *adds* sparkle's missing entries and *preserves everything already there*. If you cannot merge programmatically, show the user a diff of **only the additions** and ask to apply just those — never present the full file for replacement.

**Read existing `.claude/settings.local.json`** if it exists (parse it as JSON; if it's malformed, do not overwrite — report the parse error and show the additions for the user to merge by hand).

**1. Detect `permissions.defaultMode`** in the parsed object (absent means the platform default, which is *not* `auto`):

- **Already `"auto"`** → nothing to do here; continue to step 2.
- **`permissions.disableAutoMode` is `true`** (an organization forbids auto mode) → this project cannot use `auto`. Continue to step 2 and, in the summary, say plainly that routine operations will prompt — an honest "expect prompts," not a broken allowlist standing in for a mode the org has disabled.
- **Anything else (unset, or set to `default`/`plan`/`acceptEdits`/`bypassPermissions`)** → this project has not opted into `auto`. **Ask the user**:
  > `permissions.defaultMode` is not `auto`, so routine operations (git, edits, tests) will prompt for approval — this can stall autonomous subagent workflows. Set `permissions.defaultMode: "auto"` for this project? [y/N]
  - **Yes** → set `permissions.defaultMode: "auto"` in the merged object.
  - **No** → leave `defaultMode` exactly as found. Do not write an allowlist to route around the choice; say in the summary that routine operations will prompt.

**2. Deep-merge the following configuration** into the existing object, preserving every existing user-added entry (extra `allow`/`deny` patterns, hooks, enabled plugins, and any unknown keys):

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
4. **defaultMode**: set only per step 1 above (only on explicit user "yes"); otherwise preserve the existing value untouched.
5. **All other top-level keys** (e.g., `enabledPlugins`, `model`, `env`, custom keys): preserve as-is, untouched.

**How to apply the merge:**
- **Preferred** — compute the merged object in memory (start from the parsed existing object, add only the missing pieces per the rules above) and write the complete merged result back. Do not drop keys you didn't recognize.
- **If the file does not exist** — write the configuration above as the new file (plus `defaultMode` if the user agreed to it in step 1).
- **If you can't safely merge** (malformed JSON, ambiguous structure, or the user declines an automated merge) — present a diff of **only the additions** (the specific `deny` lines that are missing) and ask the user to apply those. Do **not** offer to replace the file.

**Display summary:**
```
PERMISSIONS CONFIGURED (.claude/settings.local.json)
  defaultMode: auto (routine operations run without prompts)
  Deny:  [N] patterns (rm -rf, sudo, curl, wget, .env files, SSH keys)

  To customize: Edit .claude/settings.local.json → permissions
```
When the user declined `auto` (or `disableAutoMode` forbids it), replace the first line with:
```
  defaultMode: <value> (routine operations will prompt for approval — this is your project's choice)
```

**Why these defaults:**
- **Deny rm -rf, sudo, curl, wget** — prevents destructive or network operations without explicit approval, regardless of mode
- **Deny .env, SSH** — prevents accidental exposure of secrets, regardless of mode
- **No allow list** — `auto` mode already suppresses prompts for everything not denied; outside `auto`, prompting is the user's own choice and Sparkle does not override it
