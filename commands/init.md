---
description: Initialize Memory Bank for the project
---

# INIT Command - Initialization & Memory Bank Setup

Initializes the Memory Bank system for the project. This command sets up the knowledge base that powers all other workflow commands.

**This command does NOT:**
- Create tasks (use `/sparkle:task` for Level 1 tasks)
- Evaluate complexity (happens in `/sparkle:task` or `/sparkle:roadmap`)
- Route to next workflow (user chooses next command)

---

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Step 0: Pre-Provision Permissions (FIRST — before any bash) ⚡

**Why first**: init's discovery, brownfield, and git-environment gather all run shell commands. If the permission allowlist is written *last* (the old order), every one of those compound commands triggers a "Do you want to proceed?" prompt and init becomes approval-heavy. Writing the base allowlist **first** — and routing the whole gather through a single consolidated script (Step "Discovery" below) — collapses ~7 prompts down to at most one.

Do this **using the Read and Write tools only — never bash** (so this step itself costs zero permission prompts):

1. **Read** `.claude/settings.local.json` if it exists (it may be absent on a fresh project).
2. **Deep-merge the `permissions` block** (the `allow` + `deny` arrays only — *not* the `SessionEnd` hook, which waits for the logging decision in Step 3) from `${CLAUDE_PLUGIN_ROOT}/context/init/permissions-setup.md` §3.3 into it, following the deep-merge rules there (strict superset; never remove or overwrite an existing entry; preserve `defaultMode`, `env`, and all unknown keys).
3. **Write** the merged result back with the Write tool.
4. **Place the probe script for the gather**: **Read** `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-probe.sh` and **Write** it to `.agent-logs/sparkle-probe.sh` (the Write tool creates `.agent-logs/` if needed). Using Read+Write here avoids a `cp "${CLAUDE_PLUGIN_ROOT}/…"` bash call (the env-var expansion would otherwise force a prompt).

This is the same allowlist Step 3 would write; doing it now is idempotent — Step 3's merge becomes a no-op for the permission arrays and only adds the `SessionEnd` hook + ecosystem dev-tool patterns. The allowlist includes `Bash(bash .agent-logs/*)`, which pre-approves the probe in the next step. (Claude Code hot-reloads `settings.local.json`; if for any reason the reload hasn't landed, the probe is a single non-compound `bash .agent-logs/...` call, so it costs at most one prompt instead of one-per-discovery-command.)

Not a git repository → still do steps 1–4 (they're git-agnostic); the probe simply reports `is_git_repo: false`.

---

## Discovery (mandatory) — via the consolidated probe

Run the discovery + environment gather as a **single call** to the probe placed in Step 0:

```
bash .agent-logs/sparkle-probe.sh <metadata_branch>
```

This one script implements the `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` sequence (synchronous fetch — init is a mutating command) **plus** init's cheap detection signals, all in one invocation: repo/branch/remote, clean-tree porcelain, `fetch --prune`, in-flight `feature/*`/`chore/*`/`task/*` branches (local + remote), worktrees, memory-bank/CLAUDE.md presence, codebase-maturity counts (source files, commits, contributors), PR-CLI availability, and ecosystem manifests. Parse its `KEY: value` / `SECTION ===` output and hold it in memory for the rest of the command; pass it to sub-agents (brownfield explorers, refresh agents) in their dispatch prompts. `--offline` → run the probe but skip its fetch (it degrades to cached refs with `fetched: false`).

Because Step 0 pre-approved `Bash(bash .agent-logs/*)`, this call should run without a prompt; the per-command discovery in `discovery.md` remains the canonical contract (the probe is just the consolidated mechanism init uses).

**Init-specific tolerances** (init often runs on brand-new projects):
- Not a git repository → probe reports `is_git_repo: false`; continue with init (git workflow features are skipped later in Step 1.4).
- Git repo with no remote → probe skips the fetch and remote-branch listing; run the local steps only. No warning banner needed — this is a normal solo/fresh-repo state.
- Fetch fails (network, auth) → probe reports `fetched: false`; continue with local + cached refs, prefix subsequent output with `WARNING: cached refs only`.

### Clean-Tree Gate

After discovery, enforce invariant 7 — **skip gracefully if `memory-bank/` does not exist yet** (nothing to protect on first init). Use the probe's already-captured `porcelain_memory_bank:` (current checkout) and `WORKTREES ===` output rather than re-running `git status`:

```
IF probe memory_bank_exists: true AND probe porcelain_memory_bank is non-empty
   (current checkout; for additional worktrees consult the probe's WORKTREES section):
    HALT with message:
    "Uncommitted memory-bank changes: <files>. Commit or stash before proceeding."
```

---

## Memory Bank Integration

**Creates/Updates:**
- `CLAUDE.md` - **Project guidance for Claude Code** (Sparkle workflow configuration)
- `memory-bank/product.md` - Product & project context (foundation, objectives, repo structure, personas, NFRs, integrations)
- `memory-bank/standards.md` - Guiding principles, code organization, testing patterns, test execution
- `memory-bank/architecture.md` - Component structure, system architecture, design/integration patterns
- `memory-bank/technology.md` - Technology stack, external services, API, development commands
- `memory-bank/tasks/` - Directory for per-task slug files (created empty — there is no registry file; `git ls-tree <metadata_branch> memory-bank/tasks/` is the registry)
- `memory-bank/roadmap/` + `memory-bank/roadmap/versions/` - Per-feature and per-version roadmap files (created empty)
- `memory-bank/creative/`, `memory-bank/reflection/`, `memory-bank/archive/` - Artifact directories (created empty)
- `memory-bank/.local/` - Gitignored advisory cache (discovery's `feature-index.json` lives here)
- `memory-bank/sparkle-config.md` - Machine-config only: version tracking, Git & Branching (v2) keys, team roster, UAT defaults (no reference/prose content — see `${CLAUDE_PLUGIN_ROOT}/context/memory-bank-manifest.md`)
- `memory-bank/agent-rules/_learned/` - Directory for auto-generated learned rules (continuous learning)
- `memory-bank/agent-rules/base-standards.md` - Base coding standards (typing, error handling, security, comments, git), scaffolded once from `templates/base-standards-template.md`; never overwritten on re-init
- `.gitignore` - Gains `memory-bank/.local/` and `.untracked/` entries
- `.agent-logs/` - Session logging scripts (copied from plugin; the logs they generate write to `.untracked/agent-logs/`, not here)
- `.claude/settings.local.json` - Hook configuration for session logging

**Does NOT create** (removed in v2 — see `docs/parallelization-redesign-v0.4.md` §2): `tasks.md`, `roadmap.md`, `progress.md`, `learning-log.md`, `learning-metrics.md`. The task registry is `git ls-tree`, the progress timeline is `git log` on `metadata_branch`, and learning metadata lives in `_learned/*.md` frontmatter.

---

## Workflow

### Step 1: Verify Memory Bank Exists

Check if `memory-bank/` directory and core files exist.

**If memory-bank/ does NOT exist or is empty:**
- Create the directory structure
- Proceed to **Step 1.1: Brownfield Detection** (full discovery)

**If memory-bank/ exists with populated files:**
- Proceed to **Step 1.2: Memory Bank Refresh** (update existing files)

```
memory-bank/
├── tasks/            ← per-task slug files (<slug>.md); the directory listing IS the registry
├── roadmap/          ← per-feature files (<feat-slug>.md)
│   └── versions/     ← per-version files (<version-slug>.md)
├── creative/         ← design decision documents (<slug>-<feature-type>.md)
├── reflection/       ← reflection documents (<slug>-reflection.md)
├── archive/          ← completed task archives
├── .local/           ← gitignored advisory cache (never a truth source)
├── product.md        ← product & project context (foundation, objectives, personas, NFRs)
├── standards.md      ← principles, code organization, testing patterns, test execution
├── architecture.md   ← component structure, system architecture, patterns, C4
├── technology.md     ← tech stack, external services, API, dev commands
├── sparkle-config.md ← machine-config only (version, git keys, team roster, UAT defaults)
└── (other files as needed)
```

---

### Step 1.1: Brownfield Detection & Memory Bank Bootstrap

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/init/brownfield-exploration.md`

This file contains the full brownfield detection workflow: codebase maturity assessment, repository structure detection (mono-repo vs poly-repo), classification criteria, 5 parallel explorer sub-agents, and result synthesis.

**Reuse the probe output**: the cheap classification signals — `source_file_count`, `commit_count`, `contributor_count` (from the probe's `MATURITY ===` section) and the `ECOSYSTEM ===` manifest list — were already gathered in Discovery. Use them directly for greenfield/brownfield classification rather than re-running `find`/`git rev-list`. The 5 parallel explorer sub-agents (which read code in depth) still run as before for brownfield projects.

If classified as **greenfield**, skip to **Step 1.3: Create Minimal Memory Bank**.

---

### Step 1.2: Memory Bank Refresh (Existing Repos)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/init/memory-bank-refresh.md`

This file contains the 3 parallel refresh agents (Tech Stack, System Patterns, Product Brief) and the apply/log workflow. After refresh, proceed to **Step 1.4: Git Environment Detection**.

---

### Step 1.3: Create Minimal Memory Bank (Greenfield) + v2 Directory Structure (Both Paths)

For greenfield projects, create minimal placeholder files (the blocks immediately below). The three blocks at the end of this step — **v2 directory structure**, **.gitignore entry**, and **sparkle-config.md** — run for BOTH greenfield and brownfield paths (brownfield runs them after the Step 1.1 synthesis writes the content files).

**Note**: Even greenfield projects should have repository structure recorded (from Step 1.1.2) — it goes in `product.md` § Project Foundation (there is no separate `projectbrief.md`; see `${CLAUDE_PLUGIN_ROOT}/context/memory-bank-manifest.md`).

```markdown
# memory-bank/technology.md
## Technology Stack
[To be discovered as project evolves]

## Development Commands
[To be added]
```

```markdown
# memory-bank/standards.md
## Guiding Principles
[To be recorded as the project's conventions emerge]

## Test Execution Strategy
[To be added]
```

```markdown
# memory-bank/architecture.md
## Component Structure
[To be discovered as project evolves]

## System Architecture
[To be added]
```

**For product.md**: Copy from `${CLAUDE_PLUGIN_ROOT}/templates/product-template.md` and leave all values as placeholders. Record the detected repository structure (Step 1.1.2) under its `## Project Foundation` section.

**Create the v2 directory structure (no registry files):**

```bash
mkdir -p memory-bank/tasks \
         memory-bank/roadmap/versions \
         memory-bank/creative \
         memory-bank/reflection \
         memory-bank/archive \
         memory-bank/.local \
         memory-bank/agent-rules/_learned

# git does not track empty directories — without a placeholder these dirs
# never reach metadata_branch via the init PR, even though init reports them
# as created. Add a .gitkeep to every tracked empty dir (NOT .local/, which
# is gitignored) so the structure actually lands.
touch memory-bank/tasks/.gitkeep \
      memory-bank/roadmap/.gitkeep \
      memory-bank/roadmap/versions/.gitkeep \
      memory-bank/creative/.gitkeep \
      memory-bank/reflection/.gitkeep \
      memory-bank/archive/.gitkeep \
      memory-bank/agent-rules/_learned/.gitkeep
```

(Remove each `.gitkeep` lazily once its directory has real tracked content, or leave it — it is inert.)

**Scaffold `memory-bank/agent-rules/base-standards.md`** (both paths, idempotent — skip if the
file already exists, so a re-init never clobbers project-specific edits): copy
`${CLAUDE_PLUGIN_ROOT}/templates/base-standards-template.md` to
`memory-bank/agent-rules/base-standards.md` using the Read and Write tools (not `cp` — the plugin
root is an env-var path, which would trigger a permission prompt as a bash command). This gives
every initialized project a starting coding-standards rule file (typing, error handling, security,
comment style, git) at `high` priority instead of relying on `docs/agent-rules-examples.md` as a
manual copy-paste step. The next `/sparkle:plan`/`/sparkle:creative`/`/sparkle:build` picks it up
automatically via their existing agent-rules auto-reindex check — init does not need to run
`/sparkle:rules-index` itself.

Do **NOT** create `tasks.md`, `roadmap.md`, `progress.md`, `learning-log.md`, or `learning-metrics.md` — v2 has no mutable registry or narrative log files. The registry is `git ls-tree <metadata_branch> memory-bank/tasks/`; the timeline is `git log` on `metadata_branch`; learning metadata lives in `_learned/*.md` frontmatter (see `docs/parallelization-redesign-v0.4.md` §2).

**Add `memory-bank/.local/` to `.gitignore`:**

If `.gitignore` exists and does not already contain a `memory-bank/.local/` line, append it. If `.gitignore` does not exist, create it with that single line. (`.local/` is an advisory cache — it must never sync between machines.)

**Create sparkle-config.md with version stamp:**

Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` to get the current plugin version.

```markdown
# memory-bank/sparkle-config.md
## Sparkle

This section is auto-managed by `/sparkle:init`. Do not edit manually.

- **Sparkle Version**: [version from plugin.json]
- **Initialized**: [today's date YYYY-MM-DD]
- **Last Updated**: [today's date YYYY-MM-DD]

## Team

team:
  # <git-email>: <friendly first name> — self-populating; see
  # context/branch-routing.md § Team Roster. Do not collect the full team here.
```

Scaffold the `## Team` section **empty** (just the `team:` key and the comment, copied from `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Team). Do **not** interview for team members at init — the roster is crowd-sourced and fills in as each contributor makes their first write (the initializer's own entry is added automatically when this init commit is self-registered per the branch-routing § Team Roster step).

The `## Git & Branching (v2)` section is added in Step 1.4 after git detection and the branching interview.

---

### Step 1.4: Git Environment Detection

**Purpose**: Detect git repository and provider information for automated git workflow integration.

**Note**: This step runs for BOTH greenfield and brownfield projects after their respective memory bank setup.

**Reuse the probe output (Discovery) — do not re-run these detections as fresh bash.** The probe already gathered every signal below; read them from its report:

1. **Is it a git repository** — probe `is_git_repo:` (`false` → skip git workflow features).

2. **Git hosting provider** (only if git repo) — derive from the probe's `PRCLI ===` section (`gh`/`glab`/`bb` availability + auth) and `remote_url:`:
   - `remote_url` contains `github.com` → GitHub
   - contains `gitlab.com` or `gitlab.` → GitLab
   - contains `bitbucket.org` → Bitbucket
   - other/none → Unknown or Local-only

3. **Default branch** — probe `default_branch:` (falls back to current branch / `main` when there's no remote).

   (If you genuinely need a value the probe didn't capture, run a single targeted command — it matches the Step 0 allowlist — rather than re-running the whole detection battery.)

4. **Determine Archive Strategy** (only if git repo)

   Ask the user how they want completed tasks handled:
   ```
   How should completed tasks be delivered?

     1. Push & PR (Recommended for teams)
        Push the feature branch to remote and create a pull request.
        The branch is NOT merged locally - the PR process handles merging.

     2. Local Merge
        Merge the feature branch into main locally.
        No push to remote, no PR creation.

   How would you like to proceed? [1/2]:
   ```

   - If user selects 1: Archive Strategy = `push-and-pr`
   - If user selects 2: Archive Strategy = `local-merge`
   - If no remote URL detected: Default to `local-merge` (skip prompt)

5. **Multi-stage promotion question** (only if git repo; see `docs/parallelization-redesign-v0.4.md` §6)

   Ask the user:
   ```
   Do you have a dev branch you promote through?
   (i.e., features merge to dev first, and dev is later promoted to main by your team)

     1. No  - single protected branch (main)
     2. Yes - multi-stage promotion (feature → dev → main)

   How would you like to proceed? [1/2]:
   ```

   - If **No** (default): `metadata_branch: main` (or the detected default branch), `protected_branches: [main]`, `pr_target: main`
   - If **Yes**: propose the **dedicated `sparkle-metadata` lane** (recommended for teams; see
     `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`):
     ```
     Route memory-bank bookkeeping through a dedicated, auto-synced branch?

       1. Yes - dedicated sparkle-metadata lane (recommended for teams)
          Bookkeeping pushes directly to an unprotected `sparkle-metadata` branch; CI
          auto-syncs it to dev. Keeps dev's review queue + deploys free of doc-only churn.

       2. No  - classic mode
          metadata_branch = dev; bookkeeping reaches dev via PR (more PR/deploy churn).

     How would you like to proceed? [1/2]:
     ```
     - **Yes (1, default for teams)** — dedicated-lane mode:
       `metadata_branch: sparkle-metadata`, `protected_branches: [dev, main]`, `pr_target: dev`.
       Continue to sub-step 5b.
     - **No (2)** — classic multi-stage: `metadata_branch: dev`,
       `protected_branches: [dev, main]`, `pr_target: dev`. `sync_automation: none`. Skip 5b.
   - If not a git repo or no remote: skip the prompt and use the single-branch defaults (current branch or `main`)

   **Note**: the `dev → main` promotion is the team's release process — sparkle does not manage it.

5b. **Scaffold the dedicated `sparkle-metadata` lane** (only when sub-step 5 chose the dedicated
    lane; skip otherwise). Follow `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`.

    a. **Create the branch** off `pr_target` (skip if it already exists locally/remotely —
       check discovery):
       ```bash
       git branch sparkle-metadata origin/<pr_target> 2>/dev/null \
         || git branch sparkle-metadata <pr_target>
       ```
       Do NOT switch to it or push yet; the first bookkeeping command pushes it.

    b. **Render the sync automation for the detected host** (provider from sub-step 2 of this
       step). Generate the workflow file live from the contract's two-job spec + provider
       rendering map — `Guard` (revert out-of-scope, no-retrigger token) then `Sync`
       (`merge --no-ff` into `pr_target`, safety-assert, agentic resolver + validation gate).
       Per the provider map:
       - **GitHub** → `.github/workflows/sparkle-metadata-sync.yml`, `GITHUB_TOKEN`,
         `anthropics/claude-code-action`, `concurrency:` group.
       - **GitLab** → `.gitlab-ci.yml` include, `CI_JOB_TOKEN`, `claude` CLI in a job,
         `resource_group`.
       - **Azure DevOps** → pipeline YAML, `System.AccessToken`, `claude` CLI in a job,
         pipeline lock.
       - **Other host / no PR CLI** → scaffold nothing; print the contract as guidance.
         Record `sync_automation: none`.
       Set `sync_automation` to the rendered provider (`github-actions` / `gitlab-ci` /
       `azure-pipelines`), else `none`.

    c. **Best-effort deploy circuit breaker.** Detect the project's deploy workflow(s). If the
       shape is recognized, inject the `memory_bank_only` gate (always-green required-check
       shape; symmetric for prod promotion). If unrecognized, print the copy-paste snippet +
       wiring instructions and leave the file untouched. Never silently edit an unrecognized
       deploy file; report what was patched vs. left for manual wiring.

    d. **Provision labels** (repo-API, direct — same pattern as other label provisioning):
       ```bash
       gh label create "sparkle:sync" --color 0e8a16 --description "Sparkle: metadata sync" 2>/dev/null || true
       gh label create "needs-manual-review" --color d93f0b --description "Sparkle: manual review required" 2>/dev/null || true
       ```
       (GitLab: the `glab` equivalent; other hosts: skip.)

    e. **Print the secret instruction** (sparkle cannot set secrets):
       ```
       ACTION REQUIRED: add an ANTHROPIC_API_KEY secret to this repo so the sync workflow can
       resolve memory-bank conflicts agentically. <provider-specific path>
       ```

6. **Write the Git & Branching (v2) section to sparkle-config.md**

   Add (or update) the `## Git & Branching (v2)` section in `memory-bank/sparkle-config.md`, using the format from `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Git & Branching (v2):

   ```yaml
   metadata_branch: [main | dev | sparkle-metadata — from steps 5/5b]
   protected_branches: [[main] | [dev, main] — from step 5]
   pr_target: [main | dev — from step 5]
   sync_automation: [none | github-actions | gitlab-ci | azure-pipelines — from step 5b]
   archive_strategy: [push-and-pr or local-merge — from step 4]
   worktree_root: ~/sparkle-wt/<repo-slug>/
   ```

   `<repo-slug>` is the repository directory name, kebab-cased. These keys are read by every sparkle command for branch routing and protected-branch enforcement (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).

7. **Initialize the rolling `chore/sparkle-admin` branch** (only if git repo with at least one commit)

   Per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, all admin operations (roadmap edits, version management, learning curation) land on a single long-lived rolling branch:

   ```bash
   # Skip if the branch already exists locally or on the remote (check discovery results)
   git branch chore/sparkle-admin origin/<metadata_branch> 2>/dev/null \
     || git branch chore/sparkle-admin <metadata_branch>
   ```

   - Branch off `origin/<metadata_branch>` when a remote exists; otherwise off the local `<metadata_branch>`.
   - Do NOT switch to it — just create it. Do NOT push or open a PR yet; the first admin operation does that.
   - Skip silently if the branch already exists, if the repo has no commits yet (nothing to branch from — `/sparkle:roadmap` will create it on first use), or if this is not a git repo.

8. **Update product.md** (§ Project Foundation)

   Add or update the **Git Configuration** section:
   ```markdown
   ## Git Configuration
   - **Repository**: Yes/No
   - **Provider**: GitHub/GitLab/Bitbucket/Unknown/None
   - **CLI Available**: gh/glab/bb/none
   - **Remote URL**: [url or "none"]
   - **Default Branch**: [main/master/other]
   - **Metadata Branch**: [main/dev/sparkle-metadata]
   - **Routing Mode**: classic | dedicated-lane (sparkle-metadata)
   - **Sync Automation**: none | github-actions | gitlab-ci | azure-pipelines
   - **Archive Strategy**: push-and-pr / local-merge
   ```

9. **Check current branch status** (if git repo)
   ```bash
   git status --porcelain
   ```

   If working directory has uncommitted changes:
   - Display warning to user:
     ```
     ⚠️  Git Status Warning
     Working directory has uncommitted changes. These should be committed or stashed before starting new work.
     ```

---

### Step 1.5: Stamp Plugin Version

**Purpose**: Record which version of Sparkle manages this project's memory bank.

Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` to get the current plugin version.

**If `memory-bank/sparkle-config.md` exists:**
- Update the `**Sparkle Version**` field to the current plugin version
- Update the `**Last Updated**` field to today's date

**If `memory-bank/sparkle-config.md` does NOT exist:**
- Create it with the Sparkle section:
  ```markdown
  # Project Configuration

  ## Sparkle

  This section is auto-managed by `/sparkle:init`. Do not edit manually.

  - **Sparkle Version**: [version from plugin.json]
  - **Initialized**: [today's date YYYY-MM-DD]
  - **Last Updated**: [today's date YYYY-MM-DD]
  ```

In both cases, verify the `## Git & Branching (v2)` section exists (written in Step 1.4); if missing (e.g., refresh of an older v2 project), run Step 1.4 items 5-6 to add it.

This step runs for BOTH greenfield and brownfield paths, ensuring the version is always current after init.

---

### Step 2: Finalize and Display Summary

After Memory Bank setup is complete (but before Step 3 and 4), display intermediate summary:

```
MEMORY BANK INITIALIZED

Project: [Project Name]
Type: [Brownfield/Greenfield]
Repository: [Mono-repo (Tool) / Poly-repo]
Git Provider: [GitHub/GitLab/Bitbucket/None]

Memory Bank Files Created/Updated:
- memory-bank/product.md
- memory-bank/standards.md
- memory-bank/architecture.md
- memory-bank/technology.md
- memory-bank/tasks/            (empty — slug files land here)
- memory-bank/roadmap/          (+ roadmap/versions/)
- memory-bank/creative/, reflection/, archive/
- memory-bank/.local/           (gitignored advisory cache)
- memory-bank/sparkle-config.md  (incl. Git & Branching v2 settings)
- memory-bank/agent-rules/base-standards.md (base coding standards)

Proceeding to configure session logging and CLAUDE.md...
```

---

### Step 3: Setup Session Logging Hooks (Optional)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/init/permissions-setup.md`

This file contains the full session logging setup workflow: fresh install vs upgrade detection, script copying, `.claude/settings.local.json` hook and permissions configuration (with merge rules), and the default allow/deny pattern list.

---

### Step 4: CLAUDE.md Setup (IMPORTANT)

**Purpose**: Install or update the project's `CLAUDE.md` file with Sparkle guidance.

#### Why CLAUDE.md Matters

The `CLAUDE.md` file is **critical** for proper Sparkle workflow operation:

1. **Provides Project Context to Claude Code** - When Claude Code opens a project, it reads `CLAUDE.md` to understand how to work with the codebase
2. **Documents the Memory Bank System** - Explains where task tracking, context, and progress files are located
3. **Defines Complexity Levels & Workflows** - Guides Claude through the correct workflow for each task type
4. **Establishes Standards** - 12-Factor App, Observability, API conventions
5. **Enables Interruption Recovery** - Explains how state tracking and resumption work
6. **Configures Model Selection** - Documents which models to use for which operations

**Without a properly configured CLAUDE.md:**
- Claude Code won't know about the Memory Bank system
- Workflows like `/sparkle:build` may not function correctly
- Context files won't be loaded properly
- Quality standards won't be enforced

---

#### Step 4.1: Check for Existing CLAUDE.md

```bash
ls CLAUDE.md 2>/dev/null
```

**CASE A: No CLAUDE.md exists** → Proceed to Step 4.2 (Fresh Install)

**CASE B: CLAUDE.md exists** → Proceed to Step 4.3 (Merge/Update)

---

#### Step 4.2: Fresh Install (No Existing CLAUDE.md)

When no `CLAUDE.md` exists, copy the template from the plugin:

```bash
cp "${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md" ./CLAUDE.md
```

**Output to user:**
```
CLAUDE.MD INSTALLED

A new CLAUDE.md file has been created for this project with Sparkle
configuration. This file tells Claude Code how to work with this codebase.

Key sections included:
- Memory Bank System (file locations, workflow)
- Complexity Levels (Level 1-4 workflows)
- Product Roadmap Management
- Progressive Context Loading
- Model Selection Strategy
- Sub-Agent Architecture

Review and customize CLAUDE.md as needed for your project-specific requirements.
```

Proceed to Step 5.

---

#### Step 4.3: Merge with Existing CLAUDE.md

When a `CLAUDE.md` already exists, we need to merge the Sparkle-specific sections without losing existing project documentation.

**Step 4.3.1: Analyze Existing CLAUDE.md**

Read the existing `CLAUDE.md` and check for:
1. Does it already contain "Memory Bank System" section?
2. Does it already contain Sparkle command references?
3. What project-specific content exists that must be preserved?

```bash
# Check if already has Sparkle content
grep -l "Memory Bank System" CLAUDE.md 2>/dev/null
grep -l "sparkle-" CLAUDE.md 2>/dev/null
```

**If Sparkle content already exists:**
```
CLAUDE.MD ALREADY CONFIGURED

Your CLAUDE.md already contains Sparkle configuration.
No changes needed.

To update to the latest template, you can:
1. Run: /sparkle:init --force-claude-md
2. Or manually merge from: ${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md
```
Skip to Step 5.

**If NO Sparkle content exists:**

**Step 4.3.2: Present Merge Options**

```
CLAUDE.MD UPDATE REQUIRED

Your project has an existing CLAUDE.md file, but it doesn't contain
the Sparkle configuration needed for workflow commands.

Current CLAUDE.md contents:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[Show first 30 lines of existing CLAUDE.md]
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

OPTIONS:

  1. APPEND Sparkle configuration (Recommended)
     Keep your existing content and add Sparkle sections at the end.
     Your project-specific documentation is preserved.

  2. PREPEND Sparkle configuration
     Add Sparkle sections at the beginning, followed by your content.
     Ensures Claude Code sees Sparkle config first.

  3. REPLACE with Sparkle template
     Replace entire CLAUDE.md with the Sparkle template.
     ⚠️  Your existing content will be lost (backup created).

  4. SKIP - I'll merge manually
     Don't modify CLAUDE.md. You'll need to merge manually.
     Template location: ${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md

How would you like to proceed? [1/2/3/4]:
```

**If user selects 1 (Append):**

Do this with the Read and Write tools — **never** a shell heredoc (a single-quoted `<< 'HEREDOC'` delimiter would write the literal text `${EXISTING}`/`${TEMPLATE}` into the file and destroy the merge; this also violates the plugin's own Tool Usage Rule):

1. **Read** the existing `CLAUDE.md`.
2. **Read** `${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md`.
3. **Write** `CLAUDE.md` with the existing content, then a separator, then the template:
   ```
   <existing CLAUDE.md content>

   ---

   # Sparkle Configuration
   # (Added by /sparkle:init)

   <CLAUDE-template.md content>
   ```

**Output:**
```
CLAUDE.MD UPDATED (Appended)

Sparkle configuration has been appended to your CLAUDE.md.
Your existing project documentation has been preserved.

Structure:
- [Your existing content]
- ---
- [Sparkle Configuration]

Review the merged file to ensure it meets your needs.
```

**If user selects 2 (Prepend):**

Same Read + Write approach as Append (never a shell heredoc), with the order reversed:

1. **Read** the existing `CLAUDE.md`.
2. **Read** `${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md`.
3. **Write** `CLAUDE.md` with the template, then a separator, then the existing content:
   ```
   <CLAUDE-template.md content>

   ---

   # Project-Specific Documentation
   # (Original CLAUDE.md content follows)

   <existing CLAUDE.md content>
   ```

**Output:**
```
CLAUDE.MD UPDATED (Prepended)

Sparkle configuration has been added to the beginning of your CLAUDE.md.
Your existing project documentation follows after a separator.

Structure:
- [Sparkle Configuration]
- ---
- [Your existing content]

Review the merged file to ensure it meets your needs.
```

**If user selects 3 (Replace):**

```bash
# Create backup
cp CLAUDE.md CLAUDE.md.backup.$(date +%Y%m%d_%H%M%S)

# Copy template
cp "${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md" ./CLAUDE.md
```

**Output:**
```
CLAUDE.MD REPLACED

Your original CLAUDE.md has been backed up to:
  CLAUDE.md.backup.[timestamp]

The new CLAUDE.md contains the full Sparkle template.

To restore your original content:
  cp CLAUDE.md.backup.[timestamp] CLAUDE.md

To merge your original content manually:
  Review the backup file and add project-specific sections to the new CLAUDE.md.
```

**If user selects 4 (Skip):**

```
CLAUDE.MD NOT MODIFIED

You'll need to manually merge the Sparkle configuration.

Template location:
  ${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md

Copy the template contents into your CLAUDE.md, or append it to preserve
your existing documentation.

⚠️  Warning: Some Sparkle workflow commands may not function correctly
    until CLAUDE.md contains the Memory Bank configuration.
```

---

#### Step 4.4: Verify CLAUDE.md Installation

After installation or merge, verify the file contains required sections.

**IMPORTANT**: Use the **Grep** tool (not Bash) for each check below:

1. Grep for `Memory Bank System` in `CLAUDE.md`
2. Grep for `Complexity Levels` in `CLAUDE.md`
3. Grep for `sparkle:build` in `CLAUDE.md`
4. Grep for `Progressive Context Loading` in `CLAUDE.md`

All four Grep calls can run in parallel.

**If any check fails:**
```
⚠️  CLAUDE.MD VERIFICATION WARNING

Some expected sections are missing from CLAUDE.md:
[List missing sections]

The Sparkle workflow may not function correctly.
Consider re-running /sparkle:init or manually adding the missing sections.
```

**If all checks pass:**
```
✅ CLAUDE.MD VERIFIED

All required Sparkle sections are present.
```

---

### Step 4.5: Optional UAT Setup (Greenfield + Brownfield)

After CLAUDE.md is in place, prompt the user about UAT configuration. This step is **optional** — UAT is purely additive and projects without `uat-config.md` are unaffected.

**Skip this step entirely when:**
- `memory-bank/uat-config.md` already exists (already configured — leave alone)
- The project has no web/UI surface that could be UAT-walked (heuristic: no `package.json`, no `tsconfig.json`, no `.html` files in repo)

**Otherwise prompt:**

```
─────────────────────────────────────────────────────────────────────────────
OPTIONAL: Browser-Based User Acceptance Testing (/sparkle:uat)
─────────────────────────────────────────────────────────────────────────────

Sparkle v1.8 ships /sparkle:uat — agentic UAT that walks documented user
journeys in a real Chromium instance via the Claude-in-Chrome MCP. It emits
findings reports and, on PASS, generates framework-agnostic E2E specs.

UAT requires a one-time setup:
  - memory-bank/uat-config.md      — base URLs, persona map, auth strategy
  - memory-bank/ux-patterns.md     — UX consistency rules (or hand-author)

Configure UAT now? [y/N]:
```

If **N**: Skip to Step 5. UAT can be configured later by running `/sparkle:uat-init` directly.

If **Y**:

1. Run the `/sparkle:uat-init` workflow inline (one-question-at-a-time interview per `${CLAUDE_PLUGIN_ROOT}/commands/uat-init.md`).
2. After uat-config.md is written, ask:
   ```
   Scaffold ux-patterns.md from the v1.8 stub? [y/N]:
   ```
   If Y, run `/sparkle:ux-ingest --scaffold` inline (template-only — no live walk during init).
3. Add a one-line note to the final init summary so the user sees UAT was configured.

**Note**: do NOT run `/sparkle:ux-ingest --live-walk` during init. Live-walks require a working dev deployment and a captured persona token; that's a manual setup the user does between init and their first UAT run.

---

### Step 4.6: Optional C4 Architecture Documentation (Brownfield Only)

After UAT setup, recommend `/sparkle:c4` for **large brownfield codebases**. C4 documentation is purely additive — projects that don't run `/sparkle:c4` are unaffected — but for enterprise-scale codebases it provides the file-level mapping that lets `/sparkle:plan`, `/sparkle:creative`, and `/sparkle:build` ground decisions in the existing system.

**Skip this step entirely when:**
- The project was classified as **greenfield** in Step 1.1 (too small to need C4)
- `memory-bank/c4/c4-index.md` already exists (already configured — leave alone)

**Otherwise, evaluate "large" (heuristic, OR-combined):**
- 3 or more components listed in `memory-bank/architecture.md` § Component Structure (from Step 1.1.4 Agent 2 output), OR
- 50 or more source files matched in Step 1.1's brownfield exploration (use **Glob** to count files matching common source patterns: `**/*.{ts,tsx,js,jsx,py,go,rs,java,kt,rb,php,cs,swift}` excluding `node_modules`, `.git`, `vendor`, build dirs)

**If "large" → prompt:**

```
─────────────────────────────────────────────────────────────────────────────
OPTIONAL: C4 Architecture Documentation (/sparkle:c4)
─────────────────────────────────────────────────────────────────────────────

This project was detected as a large brownfield codebase ([N components,
M source files]). Sparkle v1.8 ships /sparkle:c4 — agentic C4 architecture
documentation that walks every source directory bottom-up and synthesizes
into Code → Component → Container → Context levels.

It is idempotent: re-running only re-walks subtrees whose source-directory
hashes have changed. Higher levels regenerate when their inputs change.

Configure C4 documentation now? [y/N]:

  y - Run /sparkle:c4 inline now (~2-10 min depending on repo size)
  N - Skip; you can run /sparkle:c4 anytime later

```

**If N**: Skip to Step 5. C4 can be configured later by running `/sparkle:c4` directly. The init summary should mention it as a recommended next step.

**If Y**:
1. Run the `/sparkle:c4` workflow inline (full bottom-up build — see `${CLAUDE_PLUGIN_ROOT}/commands/c4.md`).
2. After completion, add a one-line note to the final init summary so the user sees C4 was configured.
3. The c4-annotator agent will idempotently add the `## C4 Architecture` section to `architecture.md` and `## C4 References` section to `technology.md`.

**If "not large" (greenfield-or-small brownfield)**: Skip silently. The user can still run `/sparkle:c4` at any time; the recommendation is heuristic, not a gate.

---

### Step 4.7: Commit Init Writes (Branch Routing)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, `/sparkle:init` writes land on **`chore/sparkle-init`** with a PR to `<metadata_branch>` — sparkle never commits directly to a protected branch (invariant 5).

**Decide the path:**

- **Protected-branch project** (a remote exists AND the current branch is in `protected_branches` from Step 1.5 — typically `main` or `dev`): route through `chore/sparkle-init`.
- **Unprotected / solo project** (no git repo → skip this step entirely; no remote; fresh repo with no commits; or current branch is not protected): a direct commit on the current branch is acceptable. Stage the init writes, commit with `chore: initialize sparkle memory bank (v2)`, and continue to Step 5.

**Protected-branch path** (follows the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — chore branches skip worktrees and use stash-around-checkout):

1. Create `chore/sparkle-init` off `origin/<metadata_branch>` if it doesn't exist; switch to it. Init's writes are new/untracked files plus `CLAUDE.md`/`.gitignore` edits — they carry across the checkout.
2. Stage the init writes: `memory-bank/`, `CLAUDE.md`, `.gitignore`, and the session-logging scripts (`.agent-logs/*.sh`, `.agent-logs/*.py` — these stay tracked; only what they generate under `.untracked/` does not). (Respect the project's ignore rules — `memory-bank/.local/` and `.claude/settings.local.json` stay uncommitted.)
3. Commit: `chore: initialize sparkle memory bank (v2)`
4. Push to origin.
5. **Provision the full `sparkle:*` label set** (idempotent; once, up front so every future sparkle PR can attach its category label — `gh` silently drops `--label` for a non-existent label). Skip silently if no PR CLI. Run the `ensure_label` batch from `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § Label provisioning:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:init"                   c5def5 "Sparkle: Memory Bank initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
6. Open a PR to `<metadata_branch>` via `gh`/`glab`/`bb`, title prefixed `[sparkle:init]`, following `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` (`--label sparkle:init`, risk class `additive`).
7. Print the PR URL, then switch back to the previous branch.

**If the PR CLI is missing or unauthenticated**: halt before PR creation, leave the branch pushed, and print the branch URL so the user can open the PR manually. **Never silently fall back to a direct commit on a protected branch.**

**Note**: until the init PR merges into `<metadata_branch>`, other sparkle commands won't see the memory bank on the metadata branch. Tell the user to merge the `[sparkle:init]` PR before starting their first task.

---

### Step 4.8: CODEOWNERS Offer (optional)

If the repo has a remote AND `.github/CODEOWNERS` does not already declare owners for `memory-bank/` paths (Grep), offer:

```
Sparkle routes all memory-bank changes through PRs. A CODEOWNERS entry
auto-requests review from your team on every sparkle PR.

Write a starter .github/CODEOWNERS entry for memory-bank/? [y/N]:
```

- If **Y**: prompt for the reviewer handle or team (e.g., `@your-team/sparkle-reviewers`), then create/append `.github/CODEOWNERS`:
  ```
  # Memory Bank — review all sparkle state changes
  memory-bank/ <handle>
  ```
  Include the file in the Step 4.7 commit (or commit it the same way if Step 4.7 already ran).
- If **N**: skip — `/sparkle:doctor` will surface a YELLOW reminder on multi-contributor repos.

---

### Step 5: Final Summary and Next Steps

After all setup steps complete (Memory Bank, Session Logging, CLAUDE.md), display final summary:

```
╔═══════════════════════════════════════════════════════════════════════════════╗
║                        SPARKLE MEMORY BANK INITIALIZED                         ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║                                                                               ║
║ Project: [Project Name]                                                       ║
║ Type: [Brownfield/Greenfield]                                                 ║
║ Repository: [Mono-repo (Tool) / Poly-repo]                                    ║
║ Git Provider: [GitHub/GitLab/Bitbucket/None]                                  ║
║                                                                               ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║ FILES CREATED/UPDATED                                                         ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║                                                                               ║
║ Project Root:                                                                 ║
║   ✓ CLAUDE.md              - Claude Code guidance (Sparkle workflows)          ║
║                                                                               ║
║ Memory Bank (memory-bank/):                                                   ║
║   ✓ product.md             - Product & project context (foundation, NFRs)    ║
║   ✓ standards.md           - Principles, code org, testing, test execution   ║
║   ✓ architecture.md        - Component structure, architecture, patterns     ║
║   ✓ technology.md          - Tech stack, services, API, dev commands         ║
║   ✓ tasks/                 - Per-task slug files (git ls-tree = registry)     ║
║   ✓ roadmap/ + versions/   - Per-feature & per-version roadmap files          ║
║   ✓ creative/, reflection/, archive/ - Artifact directories                   ║
║   ✓ .local/                - Advisory cache (gitignored)                      ║
║   ✓ sparkle-config.md      - Machine-config: version, git, team, UAT         ║
║   ✓ agent-rules/_learned/  - Continuous learning rules directory              ║
║   ✓ agent-rules/base-standards.md - Base coding standards (edit freely)       ║
║                                                                               ║
║ Git:                                                                          ║
║   ✓ .gitignore             - memory-bank/.local/, .untracked/ entries added   ║
║   ✓ chore/sparkle-admin     - Rolling admin branch [created / already exists]  ║
║   ✓ sparkle:* PR labels     - Provisioned (6) [or: skipped — no PR CLI]        ║
║   ✓ Init PR: [URL]         - [sparkle:init] → <metadata_branch>                ║
║     (or: committed directly to [branch] — unprotected/solo project)           ║
║                                                                               ║
║ Session Logging:                                                              ║
║   ✓ .agent-logs/           - Session logging scripts                          ║
║   ✓ .claude/settings.local.json - Hook configuration                          ║
║                                                                               ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║ NEXT STEPS                                                                    ║
╠═══════════════════════════════════════════════════════════════════════════════╣
║                                                                               ║
║ [If a PR was opened] Merge the [sparkle:init] PR first: [URL]                  ║
║                                                                               ║
║ For features requiring planning (Level 2-4):                                  ║
║   /sparkle:roadmap feature create [name]                                       ║
║                                                                               ║
║ For quick bug fixes or simple tasks (Level 1):                                ║
║   /sparkle:task [description]                                                  ║
║                                                                               ║
╚═══════════════════════════════════════════════════════════════════════════════╝

Next likely: /sparkle:roadmap feature create <name>
```

(R8 breadcrumb: the final display always ends with `Next likely: /sparkle:roadmap feature create <name>` — or `Next likely: /sparkle:task <description>` when the user indicated their first piece of work is a quick fix.)

---

## Usage

```
/sparkle:init
```

No arguments needed. The command will:
1. Detect and analyze the codebase (brownfield vs greenfield)
2. Create or refresh the Memory Bank files (v2 structure — slug files, no registries)
3. Set up git integration (detect provider, CLI tools, branching model, rolling admin branch)
4. Configure session logging hooks (if not already set up)
5. **Install or merge CLAUDE.md** (critical for workflow operation)
6. Commit via `chore/sparkle-init` + PR on protected-branch projects
7. Display summary and next steps

---

## When to Run

- **First time on a project**: Creates full Memory Bank
- **After significant codebase changes**: Refreshes Memory Bank
- **Starting fresh session**: Verifies Memory Bank is current
- **User requests refresh**: Forces full refresh

---

## Next Steps After Init

| Scenario | Command |
|----------|---------|
| Quick bug fix or typo | `/sparkle:task Fix the typo in README` |
| Simple Level 1 task | `/sparkle:task [task description]` |
| New feature (Level 2+) | `/sparkle:roadmap feature create [name]` |
| View roadmap | `/sparkle:roadmap view` |
| Existing task to continue | Discovery lists in-flight `task/*`/`feature/*` branches — resume with `/sparkle:build <slug>` |