# Setup Session Logging Hooks (Optional)

**Purpose**: Set up session logging hooks that capture Claude Code transcripts for reflection analysis.

**Check installation status and version**:
```bash
# Check if scripts exist
ls .agent-logs/claude_hook_session_end.sh 2>/dev/null

# If scripts exist, check installed version vs plugin version
grep 'SCHEMA_VERSION' .agent-logs/claude_transcript_to_md.py 2>/dev/null
grep 'SCHEMA_VERSION' "${CLAUDE_PLUGIN_ROOT}/templates/claude_transcript_to_md.py" 2>/dev/null
```

**Decision tree:**

```
IF .agent-logs/claude_hook_session_end.sh does NOT exist:
    → FRESH INSTALL (proceed to § Fresh Install)
ELSE IF installed SCHEMA_VERSION < plugin SCHEMA_VERSION:
    → UPGRADE (proceed to § Upgrade Existing Scripts)
ELSE:
    → SKIP (already up to date)
```

---

#### Fresh Install

1. **Create .agent-logs directory and copy scripts**:
   ```bash
   mkdir -p .agent-logs
   ```

2. **Copy the session logging scripts from plugin templates**:
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_hook_session_end.sh` to `.agent-logs/claude_hook_session_end.sh`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_transcript_to_md.py` to `.agent-logs/claude_transcript_to_md.py`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_telemetry.py` to `.agent-logs/claude_telemetry.py` (token/turn/latency telemetry — run by the same SessionEnd wrapper)
   - Make the shell script executable: `chmod +x .agent-logs/claude_hook_session_end.sh`

3. **Create or update `.claude/settings.local.json`** with hook configuration and permissions.

   Proceed to `§ Configure .claude/settings.local.json` for the full setup.

4. **Add to .gitignore** (if not already present):
   ```
   # Generated content — reports, scratch, and session logs/telemetry
   # (2026-08-08: logs moved under .untracked/ so no separate entries are needed)
   .untracked/
   ```
   The scripts themselves (`.agent-logs/*.sh`, `.agent-logs/*.py`) stay tracked — only what they generate lives under `.untracked/`.

5. **Log setup**:
   ```
   SESSION LOGGING CONFIGURED
   - Scripts: .agent-logs/
   - Hooks & Permissions: .claude/settings.local.json
   - Logs will be saved to: .untracked/agent-logs/claude/
   ```

---

#### Upgrade Existing Scripts

When the installed `SCHEMA_VERSION` is older than the plugin's version, upgrade the scripts.

1. **Copy updated scripts from plugin templates** (overwrite existing):
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_hook_session_end.sh` to `.agent-logs/claude_hook_session_end.sh`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_transcript_to_md.py` to `.agent-logs/claude_transcript_to_md.py`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_telemetry.py` to `.agent-logs/claude_telemetry.py` (new in schema v3 — token/turn/latency telemetry)
   - Make the shell script executable: `chmod +x .agent-logs/claude_hook_session_end.sh`
   - Ensure `.gitignore` covers `.untracked/` (add if missing) — logs and telemetry write there now, not under `.agent-logs/`

2. **Check permissions**: Proceed to `§ Configure .claude/settings.local.json` to ensure permissions are up to date.

3. **Log upgrade**:
   ```
   SESSION LOGGING UPGRADED
   - Schema version: [old] → [new]
   - Scripts updated: .agent-logs/
   - Logs now write to: .untracked/agent-logs/claude/ (was .agent-logs/claude/ before 2026-08-08)
   - Existing logs preserved at their old path; new sessions log to the new one
   ```

**Note**: Session logs written before 2026-08-08 remain at `.agent-logs/claude/{date}/` and are preserved — they are not moved automatically. New sessions log to `.untracked/agent-logs/claude/{date}/`. `/sparkle:reflect` checks the new path first and falls back to the old one.

---

#### Configure `.claude/settings.local.json` (Hooks + Deny List + `defaultMode`)

**Purpose**: Set up the SessionEnd hook and the boundary (`deny`) list, and make sure the project's `defaultMode` is one the user actually chose.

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

**2. Deep-merge the following configuration** into the existing object, preserving every existing user-added entry (extra `allow`/`deny` patterns, other hooks, enabled plugins, and any unknown keys):

```json
{
  "hooks": {
    "SessionEnd": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .agent-logs/claude_hook_session_end.sh"
          }
        ]
      }
    ]
  },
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

1. **hooks.SessionEnd**: If the file already has a `SessionEnd` hook running `.agent-logs/claude_hook_session_end.sh`, leave it untouched. If `SessionEnd` exists with *other* hooks, **append** sparkle's hook entry to the array rather than replacing it. Never overwrite an existing `hooks` block. Preserve all other hook events (`PreToolUse`, `PostToolUse`, `Stop`, etc.) exactly.
2. **permissions.deny**: Union with the existing array — add missing entries; never remove existing ones.
3. **permissions.allow**: never touched by this merge — an existing user-authored allowlist is left exactly as found, and none is added.
4. **defaultMode**: set only per step 1 above (only on explicit user "yes"); otherwise preserve the existing value untouched.
5. **All other top-level keys** (e.g., `enabledPlugins`, `model`, `env`, custom keys): preserve as-is, untouched.

**How to apply the merge:**
- **Preferred** — compute the merged object in memory (start from the parsed existing object, add only the missing pieces per the rules above) and write the complete merged result back. Do not drop keys you didn't recognize.
- **If the file does not exist** — write the configuration above as the new file (plus `defaultMode` if the user agreed to it in step 1).
- **If you can't safely merge** (malformed JSON, ambiguous structure, or the user declines an automated merge) — present a diff of **only the additions** (the specific `deny` lines and the `SessionEnd` hook that are missing) and ask the user to apply those. Do **not** offer to replace the file.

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