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
    → FRESH INSTALL (proceed to Step 3.1)
ELSE IF installed SCHEMA_VERSION < plugin SCHEMA_VERSION:
    → UPGRADE (proceed to Step 3.2)
ELSE:
    → SKIP (already up to date)
```

---

#### Step 3.1: Fresh Install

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

   Proceed to **Step 3.3** for the full `.claude/settings.local.json` setup.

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

#### Step 3.2: Upgrade Existing Scripts

When the installed `SCHEMA_VERSION` is older than the plugin's version, upgrade the scripts.

1. **Copy updated scripts from plugin templates** (overwrite existing):
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_hook_session_end.sh` to `.agent-logs/claude_hook_session_end.sh`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_transcript_to_md.py` to `.agent-logs/claude_transcript_to_md.py`
   - Copy `${CLAUDE_PLUGIN_ROOT}/templates/claude_telemetry.py` to `.agent-logs/claude_telemetry.py` (new in schema v3 — token/turn/latency telemetry)
   - Make the shell script executable: `chmod +x .agent-logs/claude_hook_session_end.sh`
   - Ensure `.gitignore` covers `.untracked/` (add if missing) — logs and telemetry write there now, not under `.agent-logs/`

2. **Check permissions**: Proceed to **Step 3.3** to ensure permissions are up to date.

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

#### Step 3.3: Configure `.claude/settings.local.json` (Hooks + Permissions)

**Purpose**: Set up both the SessionEnd hook and pre-approved permission patterns so that routine operations (git, file edits, tests) don't require constant human approval. This is critical for sub-agent workflows where permission prompts would block parallel execution.

> **Note — base patterns already provisioned.** `/sparkle:init` Step 0 ("Pre-Provision Permissions") already deep-merges the `permissions.allow` / `permissions.deny` arrays below into `.claude/settings.local.json` *before* discovery, so init runs without per-command prompts. When init reaches this step, re-applying the same deep-merge is therefore **idempotent** for the permission arrays (every entry is already present) — the only net-new additions here are the `hooks.SessionEnd` entry and (in Step 3.4) the ecosystem dev-tool patterns. Other entrypoints that load this file standalone (e.g. a re-run with logging newly enabled) still perform the full merge. Always re-run the merge as written — it is safe by construction.

> **NEVER overwrite an existing `.claude/settings.local.json`.** This file is user-authored — it may hold the user's own permissions, hooks, MCP config, and enabled plugins. A wholesale rewrite (or a "replace the whole file? [y/N]" prompt) is **prohibited**. Always perform a true deep-merge that *adds* sparkle's missing entries and *preserves everything already there*. If you cannot merge programmatically, show the user a diff of **only the additions** and ask to apply just those — never present the full file for replacement.

**Read existing `.claude/settings.local.json`** if it exists (parse it as JSON; if it's malformed, do not overwrite — report the parse error and show the additions for the user to merge by hand).

**Deep-merge the following configuration** into the existing object, preserving every existing user-added entry (extra `allow` patterns, custom `deny` rules, other hooks, enabled plugins, `defaultMode`, any unknown keys):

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
    "allow": [
      "Read",

      "Edit(memory-bank/**)",
      "Edit(.claude/settings.json)",
      "Edit(.claude/settings.local.json)",
      "Edit(.gitignore)",
      "Edit(README.md)",
      "Edit(CLAUDE.md)",

      "Bash(git status *)",
      "Bash(git status)",
      "Bash(git log *)",
      "Bash(git add *)",
      "Bash(git commit *)",
      "Bash(git diff *)",
      "Bash(git branch *)",
      "Bash(git checkout *)",
      "Bash(git switch *)",
      "Bash(git merge *)",
      "Bash(git stash *)",
      "Bash(git push *)",
      "Bash(git pull *)",
      "Bash(git fetch *)",
      "Bash(git worktree *)",
      "Bash(git rev-parse *)",
      "Bash(git -C *)",
      "Bash(git show *)",
      "Bash(git tag *)",

      "Bash(ls *)",
      "Bash(ls)",
      "Bash(mkdir -p *)",
      "Bash(find *)",
      "Bash(grep *)",
      "Bash(echo *)",
      "Bash(cat *)",
      "Bash(head *)",
      "Bash(tail *)",
      "Bash(tee *)",
      "Bash(wc *)",
      "Bash(sort *)",
      "Bash(diff *)",
      "Bash(cp *)",
      "Bash(mv *)",
      "Bash(rm /tmp/*)",
      "Bash(rm -r /tmp/*)",
      "Bash(rm -rf /tmp/*)",
      "Bash(pwd)",
      "Bash(python3 *)",
      "Bash(bash tests/*)",
      "Bash(bash .agent-logs/*)",
      "Bash(bash -c *)",
      "Bash(bash -n *)",
      "Bash(cd *)",
      "Bash(chmod +x *)",

      "WebSearch"
    ],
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
2. **permissions.allow**: Union with the existing array — add only entries from the list above that are not already present (compare verbatim). Never remove user-added entries (e.g., project-specific `Edit(src/**)`, framework commands like `Bash(terraform *)`, MCP tools).
3. **permissions.deny**: Union with the existing array — add missing entries; never remove existing ones.
4. **defaultMode** and any other `permissions.*` keys: preserve the existing value; do not change it.
5. **All other top-level keys** (e.g., `enabledPlugins`, `model`, `env`, custom keys): preserve as-is, untouched.

**How to apply the merge:**
- **Preferred** — compute the merged object in memory (start from the parsed existing object, add only the missing pieces per the rules above) and write the complete merged result back. Do not drop keys you didn't recognize.
- **If the file does not exist** — write the configuration above as the new file.
- **If you can't safely merge** (malformed JSON, ambiguous structure, or the user declines an automated merge) — present a diff of **only the additions** (the specific `allow`/`deny` lines and the `SessionEnd` hook that are missing) and ask the user to apply those. Do **not** offer to replace the file.

**After merge, proceed to Step 3.4 (Dev Tool Permissions).**

**Why these defaults:**
- **Read** always allowed — agents need to explore the codebase
- **Edit(memory-bank/**)** — agents update task state, progress, and docs continuously
- **Git commands** — branching, committing, and worktree operations are core to the workflow
- **Shell utilities** — `ls`, `mkdir`, `find`, `grep`, etc. are needed for codebase exploration
- **Deny rm -rf, sudo, curl, wget** — prevents destructive or network operations without explicit approval
- **Deny .env, SSH** — prevents accidental exposure of secrets

---

#### Step 3.4: Add Development Tool Permissions (CRITICAL for sub-agent workflows)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/init/dev-tool-permissions.md`

This step detects the project's ecosystems (Node.js, Python, Go, Rust, etc.) from manifest files and adds permission patterns for their test runners, build tools, linters, and type checkers. It also detects source directories and adds `Edit()` patterns so sub-agents can modify source and test files without prompts.

**Why this matters**: Without these permissions, every `npx jest`, `npm test`, `pytest`, `go test`, etc. triggers a "Do you want to proceed?" prompt that stalls autonomous sub-agent workflows. This is the #1 cause of agent workflow interruptions.

**After dev tool permissions are applied, display combined summary:**
```
PERMISSIONS CONFIGURED (.claude/settings.local.json)
  Base:  [N] patterns (Read, Edit memory-bank/**, git, shell utilities)
  Dev:   [N] patterns (test runners, build tools, linters, source edits)
  Deny:  [N] patterns (rm -rf, sudo, curl, wget, .env files, SSH keys)
  Total: [N] allow patterns

  To customize: Edit .claude/settings.local.json → permissions.allow
```