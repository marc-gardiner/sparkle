# Session Logging

**Purpose**: Tell the user how to switch session logging on.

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
