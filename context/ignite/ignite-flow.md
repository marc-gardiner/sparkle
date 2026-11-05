# Ignite — the default flow

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/ignite.md` when `/sparkle:ignite` is
invoked with no subcommand. This is the Sparkle-and-git bootstrap: everything from
the permission pre-provision through the final summary. The `e2e` and `ux`
subcommands do not load it — they have their own sub-flows in this directory.

Sections run top-to-bottom as written — nothing here jumps around except where a
step says so explicitly. A cross-reference (from this file or another) names a
section, same-file or with a leading repo-relative path for cross-file, in a single
backtick span with the section sign before the heading text — see any `§` reference
below for the live shape — written without backticks inside the citation even when
the real heading has them (the checker strips those before comparing), never a bare
number; `scripts/reference-guard.sh` (R3) checks that every such citation still
resolves.
`commands/doctor.md` cites
`context/ignite/ignite-flow.md § Scaffold the Dedicated sparkle-metadata Branch` by that name.

---

## Pre-Provision the Deny List and Confirm `defaultMode` (FIRST — before any bash) ⚡

**Why first**: init's discovery, brownfield, and git-environment gather all run shell commands. Under `permissions.defaultMode: auto`, those already run prompt-free — an allowlist adds nothing (see `context/ignite/permissions-setup.md § Configure .claude/settings.local.json` for why Sparkle stops writing one, ROADMAP.md Phase 12). What *is* worth doing before any bash runs is the deny list (a real boundary, not a convenience) and the one question this step needs an answer to before it can promise a low-prompt gather: is this project in `auto` mode at all.

Do this **using the Read and Write tools only — never bash** (so this step itself costs zero permission prompts):

1. **Read** `.claude/settings.local.json` if it exists (it may be absent on a fresh project).
2. **Deep-merge the deny list + `defaultMode` handling** from `context/ignite/permissions-setup.md § Configure .claude/settings.local.json` into it (deny-only; never write an `allow` array), following the deep-merge rules there (strict superset; never remove or overwrite an existing entry; preserve `env` and all unknown keys). This includes that section's `defaultMode` detection — ask it now, before the gather, not after.
3. **Write** the merged result back with the Write tool.
4. **Place the probe script for the gather**: **Read** `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-probe.sh` and **Write** it to `.agent-logs/sparkle-probe.sh` (the Write tool creates `.agent-logs/` if needed). Using Read+Write here avoids a `cp "${CLAUDE_PLUGIN_ROOT}/…"` bash call (the env-var expansion would otherwise force a prompt).

This is the same deny-list + `defaultMode` write `§ Setup Session Logging Hooks (Optional)` would perform; doing it now is idempotent — that step's merge becomes a no-op here and only adds the `SessionEnd` hook. If the user set `defaultMode: auto` in item 2 above, the probe call in the next step (and the rest of the gather) runs prompt-free; if they declined, the gather prompts like any other command — an accepted cost of a choice the project already made, not something Sparkle should route around.

Not a git repository → still do steps 1–4 (they're git-agnostic); the probe simply reports `is_git_repo: false`.

---

## Discovery (mandatory) — via the consolidated probe

Run the discovery + environment gather as a **single call** to the probe placed in
`§ Pre-Provision the Deny List` above:

```
bash .agent-logs/sparkle-probe.sh <metadata_branch>
```

This one script implements the `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` sequence (synchronous fetch — init is a mutating command) **plus** init's cheap detection signals, all in one invocation: repo/branch/remote, clean-tree porcelain, `fetch --prune`, in-flight `feature/*`/`chore/*`/`task/*` branches (local + remote), worktrees, .sparkle/CLAUDE.md presence, codebase-maturity counts (source files, commits, contributors), PR-CLI availability, and ecosystem manifests. Parse its `KEY: value` / `SECTION ===` output and hold it in memory for the rest of the command; pass it to subagents (brownfield explorers, refresh agents) in their dispatch prompts. `--offline` → run the probe but skip its fetch (it degrades to cached refs with `fetched: false`).

If `§ Pre-Provision the Deny List` confirmed (or the project already had) `defaultMode: auto`, this call runs without a prompt; otherwise it prompts once, same as any other bash call in this session. The per-command discovery in `discovery.md` remains the canonical contract — the probe is just the consolidated mechanism init uses.

**Init-specific tolerances** (init often runs on brand-new projects):
- Not a git repository → probe reports `is_git_repo: false`; continue with init (git workflow features are skipped later in `§ Git Environment Detection`).
- Git repo with no remote → probe skips the fetch and remote-branch listing; run the local steps only. No warning banner needed — this is a normal solo/fresh-repo state.
- Fetch fails (network, auth) → probe reports `fetched: false`; continue with local + cached refs, prefix subsequent output with `WARNING: cached refs only`.

### Clean-Tree Gate

After discovery, enforce invariant 7 — **skip gracefully if `.sparkle/` does not exist yet** (nothing to protect on first init). Use the probe's already-captured `porcelain_sparkle:` (current checkout) and `WORKTREES ===` output rather than re-running `git status`:

```
IF probe sparkle_exists: true AND probe porcelain_sparkle is non-empty
   (current checkout; for additional worktrees consult the probe's WORKTREES section):
    HALT with message:
    "Uncommitted Sparkle changes: <files>. Commit or stash before proceeding."
```

---

## Sparkle Integration

**Creates/Updates:**
- `CLAUDE.md` - **Project guidance for Claude Code** (Sparkle workflow configuration)
- `.sparkle/product.md` - Product & project context (foundation, objectives, repo structure, personas, integrations)
- `.sparkle/quality.md` - The quality topology, only when the human says yes to a proposal (`§ Quality Topology`); with none, the registry's defaults apply
- `.sparkle/standards.md` - Guiding principles, code organization, testing patterns, test execution
- `.sparkle/architecture.md` - Component structure, system architecture, design/integration patterns
- `.sparkle/technology.md` - Technology stack, external services, API, development commands
- `.sparkle/tasks/` - Directory for per-task slug files (created empty — there is no registry file; `git ls-tree <metadata_branch> .sparkle/tasks/` is the registry)
- `.sparkle/roadmap/` + `.sparkle/roadmap/versions/` - Per-feature and per-version roadmap files (created empty)
- `.sparkle/design/`, `.sparkle/reflection/`, `.sparkle/completed/` - Artifact directories (created empty)
- `.sparkle/.local/` - Gitignored advisory cache (discovery's `feature-index.json` lives here)
- `.sparkle/sparkle-config.md` - Machine-config only: version tracking, Git & Branching (v2) keys, team roster, E2E defaults (no reference/prose content — see `${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md`)
- `.sparkle/agent-rules/` + `.sparkle/agent-rules/_learned/` - Directories for user-authored and auto-generated learned rules (created empty; no default rule file is scaffolded — see `docs/agent-rules-examples.md` for copy-and-adapt starting points)
- `.gitignore` - Gains `.sparkle/.local/` and `.untracked/` entries
- `.agent-logs/` - Session logging scripts (copied from plugin; the logs they generate write to `.untracked/agent-logs/`, not here)
- `.claude/settings.local.json` - Hook configuration for session logging

**Does NOT create any state file, because v2 has none.** The task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on `metadata_branch`, and learning metadata lives in `_learned/*.md` frontmatter. A mutable registry or narrative log under `.sparkle/` is a category error, not a missing feature — anything outside the canonical set in `${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md` is drift, classified by its **Drift Classification Rule** and reported by `/sparkle:doctor` C8.

---

## Workflow

### Verify Sparkle Is Set Up

Check if `.sparkle/` directory and core files exist.

**If .sparkle/ does NOT exist or is empty:**
- Create the directory structure
- Proceed to `§ Brownfield Detection & Sparkle Bootstrap` (full discovery)

**If .sparkle/ exists with populated files:**
- Proceed to `§ Sparkle Refresh (Existing Repos)` (update existing files)

```
.sparkle/
├── tasks/            ← per-task slug files (<slug>.md); the directory listing IS the registry
├── roadmap/          ← per-feature files (<feat-slug>.md)
│   └── versions/     ← per-version files (<version-slug>.md)
├── design/           ← design decision documents (<slug>-<feature-type>.md)
├── reflection/       ← reflection documents (<slug>-reflection.md)
├── completed/        ← completed task close-out docs
├── .local/           ← gitignored advisory cache (never a truth source)
├── product.md        ← product & project context (foundation, objectives, personas)
├── quality.md        ← quality topology: which dimensions are enforced (optional; § Quality Topology)
├── standards.md      ← principles, code organization, testing patterns, test execution
├── architecture.md   ← component structure, system architecture, patterns, C4
├── technology.md     ← tech stack, external services, API, dev commands
├── sparkle-config.md ← machine-config only (version, git keys, team roster, E2E defaults)
└── (other files as needed)
```

---

### Brownfield Detection & Sparkle Bootstrap

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/brownfield-exploration.md`

This file contains the full brownfield detection workflow: codebase maturity assessment, repository structure detection (mono-repo vs poly-repo), classification criteria, 5 parallel explorer subagents, and result synthesis.

**Reuse the probe output**: the cheap classification signals — `source_file_count`, `commit_count`, `contributor_count` (from the probe's `MATURITY ===` section) and the `ECOSYSTEM ===` manifest list — were already gathered in Discovery. Use them directly for greenfield/brownfield classification rather than re-running `find`/`git rev-list`. The 5 parallel explorer subagents (which read code in depth) still run as before for brownfield projects.

If classified as **greenfield**, skip to `§ Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)`.

---

### Sparkle Refresh (Existing Repos)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/refresh.md`

This file contains the 3 parallel refresh agents (Tech Stack, Standards + Architecture, Product Brief) and the apply/log workflow. After refresh, proceed to `§ Git Environment Detection`.

---

### Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)

For greenfield projects, create minimal placeholder files (the blocks immediately below). The three blocks at the end of this step — **v2 directory structure**, **.gitignore entry**, and **sparkle-config.md** — run for BOTH greenfield and brownfield paths (brownfield runs them after `§ Brownfield Detection & Sparkle Bootstrap`'s synthesis writes the content files).

**Note**: Even greenfield projects should have repository structure recorded (from `context/ignite/brownfield-exploration.md § Repository Structure Detection (Mono-repo vs Poly-repo)`) — it goes in product.md § Project Foundation, per `${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md`.

**All four root files are scaffolded from their templates** — copy each with the Read and Write
tools (not `cp` — the plugin root is an env-var path, which would trigger a permission prompt as
a bash command), leaving every value as a placeholder:

| Write to | Copy from (under `${CLAUDE_PLUGIN_ROOT}/`) |
|---|---|
| `.sparkle/product.md` | `templates/product-template.md` |
| `.sparkle/standards.md` | `templates/standards-template.md` |
| `.sparkle/architecture.md` | `templates/architecture-template.md` |
| `.sparkle/technology.md` | `templates/technology-template.md` |

Then record the detected repository structure
(`context/ignite/brownfield-exploration.md § Repository Structure Detection (Mono-repo vs Poly-repo)`)
under `product.md`'s `## Project Foundation` section.

> **These were three inline four-line stubs until 2026-08-16**, while the templates they
> duplicate sat unused — 374 lines of section scaffolding no project ever received. The stub
> gave `architecture.md` a `## Component Structure` heading and nothing else, so every agent
> that later wrote to it arrived with no section vocabulary to conform to, which is how
> structure gets bolted on ad hoc. Scaffold the shape; leave the content empty.

**Create the v2 directory structure (no registry files):**

```bash
mkdir -p .sparkle/tasks \
         .sparkle/roadmap/versions \
         .sparkle/design \
         .sparkle/reflection \
         .sparkle/completed \
         .sparkle/.local \
         .sparkle/agent-rules/_learned

# git does not track empty directories — without a placeholder these dirs
# never reach metadata_branch via the init PR, even though init reports them
# as created. Add a .gitkeep to every tracked empty dir (NOT .local/, which
# is gitignored) so the structure actually lands.
touch .sparkle/tasks/.gitkeep \
      .sparkle/roadmap/.gitkeep \
      .sparkle/roadmap/versions/.gitkeep \
      .sparkle/design/.gitkeep \
      .sparkle/reflection/.gitkeep \
      .sparkle/completed/.gitkeep \
      .sparkle/agent-rules/.gitkeep \
      .sparkle/agent-rules/_learned/.gitkeep
```

(Remove each `.gitkeep` lazily once its directory has real tracked content, or leave it — it is inert.)

`.sparkle/agent-rules/` starts empty. Init scaffolds no default rule file: a generic
coding-standards rule (naming, error handling, "parameterized queries") is instruction a
current model already follows, and injected at `high` priority on `**/*` it is context cost on
every dispatch for no behavior change. `agent-rules/` is the user's extension point;
`docs/agent-rules-examples.md` holds copy-and-adapt starting points for when a project has a
convention the model keeps getting wrong.

**Add `.sparkle/.local/` to `.gitignore`:**

If `.gitignore` exists and does not already contain a `.sparkle/.local/` line, append it. If `.gitignore` does not exist, create it with that single line. (`.local/` is an advisory cache — it must never sync between machines.)

**Create sparkle-config.md with version stamp:**

Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` to get the current plugin version.

```markdown
# .sparkle/sparkle-config.md
## Sparkle

This section is auto-managed by `/sparkle:ignite`. Do not edit manually.

- **Sparkle Version**: [version from plugin.json]
- **Initialized**: [today's date YYYY-MM-DD]
- **Last Updated**: [today's date YYYY-MM-DD]

## Team

team:
  # <git-email>: <friendly first name> — self-populating; see
  # context/branch-routing.md § Team Roster. Do not collect the full team here.
```

Scaffold the `## Team` section **empty** (just the `team:` key and the comment, copied from `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Team). Do **not** interview for team members at init — the roster is crowd-sourced and fills in as each contributor makes their first write (the initializer's own entry is added automatically when this init commit is self-registered per the branch-routing § Team Roster step).

The `## Git & Branching (v2)` section is added in `§ Git Environment Detection` after git detection and the branching interview.

---

### Git Environment Detection

**Purpose**: Detect git repository and provider information for automated git workflow integration.

**Note**: This step runs for BOTH greenfield and brownfield projects after their respective Sparkle setup.

**Reuse the probe output (Discovery) — do not re-run these detections as fresh bash.** The probe already gathered every signal below; read them from its report. Everything below runs in this order — nothing here is optional to reorder, only some parts are conditionally skipped:

- **Is it a git repository** — probe `is_git_repo:` (`false` → skip git workflow features).

- **Git hosting provider** (only if git repo; Sparkle supports GitHub only — see CHANGELOG.md) —
  derive from the probe's `PRCLI ===` section (`gh` availability + auth) and `remote_url:`:
  - `remote_url` contains `github.com` → GitHub
  - other/none → Unknown or Local-only

- **Default branch** — probe `default_branch:` (falls back to current branch / `main` when there's no remote).

  (If you genuinely need a value the probe didn't capture, run a single targeted command rather than re-running the whole detection battery.)

- **Determine Close Strategy** (only if git repo)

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

  - If user selects 1: Close Strategy = `push-and-pr`
  - If user selects 2: Close Strategy = `local-merge`
  - If no remote URL detected: Default to `local-merge` (skip prompt)

#### Multi-Stage Promotion Question

Only if git repo. Ask the user:
```
Do you have a dev branch you promote through?
(i.e., features merge to dev first, and dev is later promoted to main by your team)

  1. No  - single protected branch (main)
  2. Yes - multi-stage promotion (feature → dev → main)

How would you like to proceed? [1/2]:
```

- If **No** (default): `metadata_branch: main` (or the detected default branch), `protected_branches: [main]`, `pr_target: main`
- If **Yes**: propose the **dedicated `sparkle-metadata` branch** (recommended for teams; see
  `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`):
  ```
  Route Sparkle bookkeeping through a dedicated, auto-synced branch?

    1. Yes - dedicated sparkle-metadata branch (recommended for teams)
       Bookkeeping pushes directly to an unprotected `sparkle-metadata` branch; CI
       auto-syncs it to dev. Keeps dev's review queue + deploys free of doc-only churn.

    2. No  - classic mode
       metadata_branch = dev; bookkeeping reaches dev via PR (more PR/deploy churn).

  How would you like to proceed? [1/2]:
  ```
  - **Yes (1, default for teams)** — dedicated-lane mode:
    `metadata_branch: sparkle-metadata`, `protected_branches: [dev, main]`, `pr_target: dev`.
    Continue to `§ Scaffold the Dedicated sparkle-metadata Branch`.
  - **No (2)** — classic multi-stage: `metadata_branch: dev`,
    `protected_branches: [dev, main]`, `pr_target: dev`. `sync_automation: none`. Skip that section.
- If not a git repo or no remote: skip the prompt and use the single-branch defaults (current branch or `main`)

**Note**: the `dev → main` promotion is the team's release process — sparkle does not manage it.

#### Scaffold the Dedicated `sparkle-metadata` Branch

Only when the Multi-Stage Promotion Question above chose the dedicated metadata branch; skip otherwise.
Follow `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`.

- **Create the branch** off `pr_target` (skip if it already exists locally/remotely —
  check discovery):
  ```bash
  git branch sparkle-metadata origin/<pr_target> 2>/dev/null \
    || git branch sparkle-metadata <pr_target>
  ```
  Do NOT switch to it or push yet; the first bookkeeping command pushes it.

- **Render the sync automation for GitHub** (Sparkle's only supported host — see
  CHANGELOG.md). Generate the workflow file live from the contract's two-job spec —
  `Guard` (revert out-of-scope, no-retrigger token) then `Sync` (`merge --no-ff` into
  `pr_target`, safety-assert, agentic resolver + validation gate):
  - **GitHub** → `.github/workflows/sparkle-metadata-sync.yml`, `GITHUB_TOKEN`,
    `anthropics/claude-code-action`, `concurrency:` group. `sync_automation: github-actions`.
  - **No PR CLI / no remote** → scaffold nothing; print the contract as guidance.
    Record `sync_automation: none`.

- **Best-effort deploy circuit breaker.** Detect the project's deploy workflow(s). If the
  shape is recognized, inject the `memory_only` gate (always-green required-check
  shape; symmetric for prod promotion). If unrecognized, print the copy-paste snippet +
  wiring instructions and leave the file untouched. Never silently edit an unrecognized
  deploy file; report what was patched vs. left for manual wiring.

- **The sync workflow and a patched deploy file are `.github/` writes:**
  `§ Commit Init Writes (Branch Routing)` says where they are committed.

- **Provision labels** (repo-API, direct — same pattern as other label provisioning):
  ```bash
  gh label create "sparkle:sync" --color 0e8a16 --description "Sparkle: metadata sync" 2>/dev/null || true
  gh label create "needs-manual-review" --color d93f0b --description "Sparkle: manual review required" 2>/dev/null || true
  ```

- **Print the secret instruction** (sparkle cannot set secrets):
  ```
  ACTION REQUIRED: add a CLAUDE_CODE_OAUTH_TOKEN secret to this repo so the sync workflow can
  resolve Sparkle conflicts agentically. Generate it locally with `claude setup-token` (Pro/Max
  subscription — Sparkle never uses a metered ANTHROPIC_API_KEY), then add it under
  Settings → Secrets and variables → Actions.
  ```

#### Write the Git & Branching (v2) Section to sparkle-config.md

Add (or update) the `## Git & Branching (v2)` section in `.sparkle/sparkle-config.md`, using the format from `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Git & Branching (v2):

```yaml
metadata_branch: [main | dev | sparkle-metadata — from the promotion question above]
protected_branches: [[main] | [dev, main]]
pr_target: [main | dev]
sync_automation: [none | github-actions — set by the sparkle-metadata branch scaffold above]
close_strategy: [push-and-pr or local-merge — from Determine Close Strategy above]
worktree_root: ~/sparkle-wt/<repo-slug>/
```

`<repo-slug>` is the repository directory name, kebab-cased. These keys are read by every sparkle command for branch routing and protected-branch enforcement (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).

Then, still within Git Environment Detection:

- **Initialize the rolling `chore/sparkle-admin` branch** (only if git repo with at least one commit)

  Per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, all admin operations (roadmap edits, version management, learning curation) land on a single long-lived rolling branch:

  ```bash
  # Skip if the branch already exists locally or on the remote (check discovery results)
  git branch chore/sparkle-admin origin/<metadata_branch> 2>/dev/null \
    || git branch chore/sparkle-admin <metadata_branch>
  ```

  - Branch off `origin/<metadata_branch>` when a remote exists; otherwise off the local `<metadata_branch>`.
  - Do NOT switch to it — just create it. Do NOT push or open a PR yet; the first admin operation does that.
  - Skip silently if the branch already exists, if the repo has no commits yet (nothing to branch from — `/sparkle:roadmap` will create it on first use), or if this is not a git repo.

- **Update product.md** (§ Project Foundation)

  Add or update the **Git Configuration** section:
  ```markdown
  ## Git Configuration
  - **Repository**: Yes/No
  - **Provider**: GitHub/Unknown/None
  - **CLI Available**: gh/none
  - **Remote URL**: [url or "none"]
  - **Default Branch**: [main/master/other]
  - **Metadata Branch**: [main/dev/sparkle-metadata]
  - **Routing Mode**: classic | dedicated-lane (sparkle-metadata)
  - **Sync Automation**: none | github-actions
  - **Close Strategy**: push-and-pr / local-merge
  ```

- **Check current branch status** (if git repo)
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

### Stamp Plugin Version

**Purpose**: Record which version of Sparkle manages this project.

Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` to get the current plugin version.

**If `.sparkle/sparkle-config.md` exists:**
- Update the `**Sparkle Version**` field to the current plugin version
- Update the `**Last Updated**` field to today's date

**If `.sparkle/sparkle-config.md` does NOT exist:**
- Create it with the Sparkle section:
  ```markdown
  # Project Configuration

  ## Sparkle

  This section is auto-managed by `/sparkle:ignite`. Do not edit manually.

  - **Sparkle Version**: [version from plugin.json]
  - **Initialized**: [today's date YYYY-MM-DD]
  - **Last Updated**: [today's date YYYY-MM-DD]
  ```

In both cases, verify the `## Git & Branching (v2)` section exists (written in
`§ Git Environment Detection`); if missing (e.g., refresh of an older v2 project), run the Multi-Stage Promotion
Question through Write the Git & Branching (v2) Section sub-steps of that section to add it.

This step runs for BOTH greenfield and brownfield paths, ensuring the version is always current after init.

---

### Finalize and Display Summary

After Sparkle setup is complete (but before session logging and CLAUDE.md setup below), display
intermediate summary:

```
SPARKLE INITIALIZED

Project: [Project Name]
Type: [Brownfield/Greenfield]
Repository: [Mono-repo (Tool) / Poly-repo]
Git Provider: [GitHub/None]

Sparkle Files Created/Updated:
- .sparkle/product.md
- .sparkle/standards.md
- .sparkle/architecture.md
- .sparkle/technology.md
- .sparkle/tasks/            (empty — slug files land here)
- .sparkle/roadmap/          (+ roadmap/versions/)
- .sparkle/design/, reflection/, completed/
- .sparkle/.local/           (gitignored advisory cache)
- .sparkle/sparkle-config.md  (incl. Git & Branching v2 settings)
- .sparkle/agent-rules/       (empty — add rule files when a convention needs enforcing)

Proceeding to configure session logging and CLAUDE.md...
```

---

### Setup Session Logging Hooks (Optional)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/permissions-setup.md`

This file contains the full session logging setup workflow: fresh install vs upgrade detection, script copying, `.claude/settings.local.json` hook and permissions configuration (with merge rules), and the default allow/deny pattern list.

---

### CLAUDE.md Setup (IMPORTANT)

**Purpose**: Install or update the project's `CLAUDE.md` file with Sparkle guidance.

#### Why CLAUDE.md Matters

The `CLAUDE.md` file is **critical** for proper Sparkle workflow operation:

1. **Provides Project Context to Claude Code** - When Claude Code opens a project, it reads `CLAUDE.md` to understand how to work with the codebase
2. **Documents Sparkle** - Explains where task tracking, context, and progress files are located
3. **Defines the Workflow** - Scout splits work into tasks; each task's steps (which it keeps and which it drops) pick its commands
4. **Establishes Standards** - 12-Factor App, Observability, API conventions
5. **Configures Model Selection** - Documents which models to use for which operations

**Without a properly configured CLAUDE.md:**
- Claude Code won't know about the project's Sparkle setup
- Workflows like `/sparkle:build` may not function correctly
- Context files won't be loaded properly
- Quality standards won't be enforced

---

#### Check for Existing CLAUDE.md

```bash
ls CLAUDE.md 2>/dev/null
```

**CASE A: No CLAUDE.md exists** → Proceed to `§ Fresh Install (No Existing CLAUDE.md)`

**CASE B: CLAUDE.md exists** → Proceed to `§ Merge with Existing CLAUDE.md`

---

#### Fresh Install (No Existing CLAUDE.md)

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
- Sparkle (file locations, workflow)
- Workflow (Scout, and the steps each task keeps)
- Product Roadmap Management
- Progressive Context Loading
- Model Selection Strategy
- Subagent Architecture

Review and customize CLAUDE.md as needed for your project-specific requirements.
```

Proceed to `§ Verify CLAUDE.md Installation` (there is nothing to merge on a fresh install, so
this skips `§ Merge with Existing CLAUDE.md` specifically — everything after Verify still runs).

---

#### Merge with Existing CLAUDE.md

When a `CLAUDE.md` already exists, we need to merge the Sparkle-specific sections without losing existing project documentation.

**Analyze Existing CLAUDE.md**

Read the existing `CLAUDE.md` and check for:
1. Does it already contain a "## Sparkle" (or older "## Memory") section?
2. Does it already contain Sparkle command references?
3. What project-specific content exists that must be preserved?

```bash
# Check if already has Sparkle content
grep -lE "^## (Sparkle|Memory)$" CLAUDE.md 2>/dev/null
grep -l "sparkle-" CLAUDE.md 2>/dev/null
```

**If Sparkle content already exists:**
```
CLAUDE.MD ALREADY CONFIGURED

Your CLAUDE.md already contains Sparkle configuration.
No changes needed.

To update to the latest template, you can:
1. Run: /sparkle:ignite --force-claude-md
2. Or manually merge from: ${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md
```
Proceed to `§ Verify CLAUDE.md Installation` (nothing to merge — the check above already
confirmed Sparkle content is present; Verify runs its own, stricter section check).

**If NO Sparkle content exists:**

**Present Merge Options**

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
   # (Added by /sparkle:ignite)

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
    until CLAUDE.md contains the Sparkle configuration.
```

---

#### Verify CLAUDE.md Installation

After installation or merge, verify the file contains required sections.

**IMPORTANT**: Use the **Grep** tool (not Bash) for each check below:

1. Grep for `^## Sparkle` (or the older `^## Memory`) in `CLAUDE.md`
2. Grep for `### Workflow` (or the older `Complexity Levels`) in `CLAUDE.md`
3. Grep for `sparkle:build` in `CLAUDE.md`
4. Grep for `Progressive Context Loading` in `CLAUDE.md`

All four Grep calls can run in parallel.

**If any check fails:**
```
⚠️  CLAUDE.MD VERIFICATION WARNING

Some expected sections are missing from CLAUDE.md:
[List missing sections]

The Sparkle workflow may not function correctly.
Consider re-running /sparkle:ignite or manually adding the missing sections.
```

**If all checks pass:**
```
✅ CLAUDE.MD VERIFIED

All required Sparkle sections are present.
```

---

### Quality Topology (Greenfield + Brownfield + Refresh)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/quality-topology.md` and follow it in full.

It proposes `.sparkle/quality.md` from the surfaces the project has (UI, API, model calls, a
data store) and from any Non-Functional Requirements group an older product.md filled in,
shows the result, and writes it, removing that product.md section, only when the human says
yes. Nothing to propose → it skips silently, and the registry's defaults apply. Then, whatever
the answer, it offers the CI workflow that topology asks for (`scripts/quality-ci.sh`, with the
commands build Step 7 runs) and writes it only on yes. Runs on every path, after the Sparkle
files exist and before the optional setups below.

---

### Optional E2E Setup (Greenfield + Brownfield)

After CLAUDE.md is in place, prompt the user about E2E configuration. This step is **optional** — E2E is purely additive and projects without `e2e-config.md` are unaffected.

**Skip this step entirely when:**
- `.sparkle/e2e-config.md` already exists (already configured — leave alone)
- The project has no web/UI surface that could be E2E-walked (heuristic: no `package.json`, no `tsconfig.json`, no `.html` files in repo)

**Otherwise prompt:**

```
─────────────────────────────────────────────────────────────────────────────
OPTIONAL: Browser-Based End-to-End Verification (/sparkle:verify)
─────────────────────────────────────────────────────────────────────────────

Sparkle ships /sparkle:verify — agentic E2E that walks documented user
journeys in a real Chromium instance via the Claude-in-Chrome MCP. It emits
findings reports and, on PASS, generates framework-agnostic E2E specs.

E2E requires a one-time setup:
  - .sparkle/e2e-config.md      — base URLs, persona map, auth strategy
  - .sparkle/ux-patterns.md     — UX consistency rules (or hand-author)

Configure E2E now? [y/N]:
```

If **N**: continue to `§ Optional C4 Architecture Documentation (Brownfield Only)`. E2E can be
configured later by running `/sparkle:ignite e2e` directly.

If **Y**:

1. Run the `/sparkle:ignite e2e` sub-flow inline (one-question-at-a-time interview per `${CLAUDE_PLUGIN_ROOT}/context/ignite/e2e-init.md`).
2. After e2e-config.md is written, ask:
   ```
   Scaffold ux-patterns.md? [y/N]:
   ```
   If Y, run the `/sparkle:ignite ux` sub-flow inline in `--scaffold` mode (template-only — no live walk during init), per `${CLAUDE_PLUGIN_ROOT}/context/ignite/ux-ingest.md`.
3. Add a one-line note to the final init summary so the user sees E2E was configured.

**Note**: do NOT run `/sparkle:ignite ux --live-walk` during init. Live-walks require a working dev deployment and a captured persona token; that's a manual setup the user does between init and their first E2E run.

---

### Optional C4 Architecture Documentation (Brownfield Only)

After E2E setup, recommend `/sparkle:c4` for **large brownfield codebases**. C4 documentation is purely additive — projects that don't run `/sparkle:c4` are unaffected — but for enterprise-scale codebases it provides the file-level mapping that lets `/sparkle:spec`, `/sparkle:design`, and `/sparkle:build` ground decisions in the existing system.

**Skip this step entirely when:**
- The project was classified as **greenfield** in `§ Brownfield Detection & Sparkle Bootstrap` (too small to need C4)
- `.sparkle/c4/c4-index.md` already exists (already configured — leave alone)

**Otherwise, evaluate "large" (heuristic, OR-combined):**
- 3 or more components listed in .sparkle/architecture.md § Component Structure (from `context/ignite/brownfield-exploration.md § Launch Explorer Subagents (Brownfield Only)`, Agent 2's output), OR
- 50 or more source files matched in that same brownfield exploration (use **Glob** to count files matching common source patterns: `**/*.{ts,tsx,js,jsx,py,go,rs,java,kt,rb,php,cs,swift}` excluding `node_modules`, `.git`, `vendor`, build dirs)

**If "large" → prompt:**

```
─────────────────────────────────────────────────────────────────────────────
OPTIONAL: C4 Architecture Documentation (/sparkle:c4)
─────────────────────────────────────────────────────────────────────────────

This project was detected as a large brownfield codebase ([N components,
M source files]). Sparkle ships /sparkle:c4 — agentic C4 architecture
documentation that walks every source directory bottom-up and synthesizes
into Code → Component → Container → Context levels.

It is idempotent: re-running only re-walks subtrees whose source-directory
hashes have changed. Higher levels regenerate when their inputs change.

Configure C4 documentation now? [y/N]:

  y - Run /sparkle:c4 inline now (~2-10 min depending on repo size)
  N - Skip; you can run /sparkle:c4 anytime later

```

**If N**: continue to `§ Optional Learner Loop Setup (Greenfield + Brownfield)`. C4 can be
configured later by running `/sparkle:c4` directly. The init summary should mention it as a
recommended next step.

**If Y**:
1. Run the `/sparkle:c4` workflow inline (full bottom-up build — see `${CLAUDE_PLUGIN_ROOT}/commands/c4.md`).
2. After completion, add a one-line note to the final init summary so the user sees C4 was configured.
3. The c4-annotator agent will idempotently add the `## C4 Architecture` section to `architecture.md` and `## C4 References` section to `technology.md`.

**If "not large" (greenfield-or-small brownfield)**: Skip silently. The user can still run `/sparkle:c4` at any time; the recommendation is heuristic, not a gate.

---

### Optional Learner Loop Setup (Greenfield + Brownfield)

After the C4 offer, prompt about the Learner Loop — the SBOM-backed skill map for the human
running Sparkle (docs/learner-loop-design.md § 3-5, ROADMAP.md Phase 71 Step 0). Purely
additive and entirely local: everything it writes lives under the gitignored
`.sparkle/.local/learning/` tree, so a project that skips it is unaffected.

**Skip this step entirely when:**
- `.sparkle/.local/learning/skill-map.yaml` already exists (already configured — Sparkle
  Refresh's SBOM diff sub-step takes over on re-runs, per `context/ignite/refresh.md`).
- Discovery's `ECOSYSTEM ===` section found no package manifest (nothing to build an SBOM
  from).

**Otherwise**, load `${CLAUDE_PLUGIN_ROOT}/context/ignite/sbom-init.md` inline and follow it in
full — it owns the opt-in prompt, SBOM tool selection and run, the toolchain interview, and
deriving the first `skill-map.yaml`. Skipped silently if the user declines, same as E2E and
C4 above. Add a one-line note to the final init summary (`§ Final Summary and Next Steps`) when
it completes.

---

### CODEOWNERS Offer (optional)

If the repo has a remote AND `.github/CODEOWNERS` does not already declare owners for `.sparkle/` paths (Grep), offer:

```
Sparkle routes every change to its files through PRs. A CODEOWNERS entry
auto-requests review from your team on every sparkle PR.

Write a starter .github/CODEOWNERS entry for .sparkle/? [y/N]:
```

- If **Y**: prompt for the reviewer handle or team (e.g., `@your-team/sparkle-reviewers`), then create/append `.github/CODEOWNERS`:
  ```
  # Sparkle — review all Sparkle changes
  .sparkle/ <handle>
  ```
  It is a `.github/` write: `§ Commit Init Writes (Branch Routing)`, next, says where it is
  committed.
- If **N**: skip — `/sparkle:doctor` will surface a YELLOW reminder on multi-contributor repos.

---

### Commit Init Writes (Branch Routing)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (invariant 5), `/sparkle:ignite` writes land on **`chore/sparkle-init`** with a PR to `<metadata_branch>`.

**Decide the path:**

- **Protected-branch project** (a remote exists AND the current branch is in `protected_branches`, set in `§ Git Environment Detection` — typically `main` or `dev`): route through `chore/sparkle-init`.
- **Unprotected / solo project** (no git repo → skip this step entirely; no remote; fresh repo with no commits; or current branch is not protected): a direct commit on the current branch is acceptable. Stage the init writes, ignite's `.github/` writes included, commit with `chore: initialize sparkle (v2)`, and continue to `§ Final Summary and Next Steps`.

**Ignite's `.github/` writes are project code, not Sparkle metadata.** They are the CI workflow (`.github/workflows/sparkle-quality-per-pr.yml`, `§ Quality Topology`), the sync workflow (`.github/workflows/sparkle-metadata-sync.yml`) and any deploy workflow the circuit breaker patched (`§ Scaffold the Dedicated sparkle-metadata Branch`), and `.github/CODEOWNERS` (`§ CODEOWNERS Offer (optional)`). They belong on `pr_target`: the CI workflow runs on pull requests into it, GitHub asks code owners for review from a pull request's base branch ([docs](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners#codeowners-file-location)), and `sparkle-metadata` may differ from `pr_target` only under `.sparkle/` (`context/metadata-branch-sync.md § The Sparkle-only invariant`). On the protected-branch path they join the init commit **only when `pr_target` is `metadata_branch`** (the default), because then the init PR lands there. When they differ (the dedicated `sparkle-metadata` lane, whose `Guard` job reverts anything outside `.sparkle/`), leave them out of the commit, uncommitted in the working tree, and add to the final summary: `Commit <each .github/ file ignite wrote> in a pull request to <pr_target>; the init PR goes to <metadata_branch>, where they would not take effect.` The unprotected path's direct commit takes them all.

**Protected-branch path** (follows the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — chore branches skip worktrees and use stash-around-checkout):

1. Create `chore/sparkle-init` off `origin/<metadata_branch>` if it doesn't exist; switch to it. Init's writes are new/untracked files plus `CLAUDE.md`/`.gitignore` edits — they carry across the checkout.
2. Stage the init writes: `.sparkle/`, `CLAUDE.md`, `.gitignore`, the session-logging scripts (`.agent-logs/*.sh`, `.agent-logs/*.py` — these stay tracked; only what they generate under `.untracked/` does not), and ignite's `.github/` writes when `pr_target` is `metadata_branch` (above). (Respect the project's ignore rules — `.sparkle/.local/` and `.claude/settings.local.json` stay uncommitted.)
3. Commit: `chore: initialize sparkle (v2)`
4. Push to origin.
5. **Provision the full `sparkle:*` label set** (idempotent; once, up front so every future sparkle PR can attach its category label — `gh` silently drops `--label` for a non-existent label). Skip silently if no PR CLI. Run the `ensure_label` batch from `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § Label provisioning:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:ignite"                   c5def5 "Sparkle: state initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
6. Open a PR to `<metadata_branch>` via `gh`, title prefixed `[sparkle:ignite]`, following `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` (`--label sparkle:ignite`, risk class `additive`).
7. Print the PR URL, then switch back to the previous branch.

**If the PR CLI is missing or unauthenticated**: halt before PR creation, leave the branch pushed, and print the branch URL so the user can open the PR manually. **Never silently fall back to a direct commit on a protected branch.**

**Note**: until the init PR merges into `<metadata_branch>`, other sparkle commands won't see the Sparkle files on the metadata branch. Tell the user to merge the `[sparkle:ignite]` PR before starting their first task.

---

### Final Summary and Next Steps

After all setup steps complete (Sparkle, Session Logging, CLAUDE.md), display final summary:

```
SPARKLE INITIALIZED

Project: [Project Name]
Type: [Brownfield/Greenfield]
Repository: [Mono-repo (Tool) / Poly-repo]
Git Provider: [GitHub/None]

Files created/updated:
  Project Root:
    - CLAUDE.md              - Claude Code guidance (Sparkle workflows)
  Sparkle (.sparkle/):
    - product.md             - Product & project context (foundation, personas)
    - quality.md             - Quality topology [written / not proposed / declined]
    - standards.md           - Principles, code org, testing, test execution
    - architecture.md        - Component structure, architecture, patterns
    - technology.md          - Tech stack, services, API, dev commands
    - tasks/                 - Per-task slug files (git ls-tree = registry)
    - roadmap/ + versions/   - Per-feature & per-version roadmap files
    - design/, reflection/, completed/ - Artifact directories
    - .local/                - Advisory cache (gitignored)
    - sparkle-config.md      - Machine-config: version, git, team, E2E
    - agent-rules/ + _learned/ - Rule files (empty) + continuous-learning dir
  Git:
    - .gitignore             - .sparkle/.local/, .untracked/ entries added
    - .github/workflows/sparkle-quality-per-pr.yml - CI on every PR [written / current / declined / not written — no test, build or lint command / left for a PR to <pr_target>]
    - chore/sparkle-admin    - Rolling admin branch [created / already exists]
    - sparkle:* PR labels    - Provisioned (6) [or: skipped — no PR CLI]
    - Init PR: [URL]         - [sparkle:ignite] → <metadata_branch>
      (or: committed directly to [branch] — unprotected/solo project)
  Session Logging:
    - .agent-logs/           - Session logging scripts
    - .claude/settings.local.json - Hook configuration

Next steps:
  [If a PR was opened] Merge the [sparkle:ignite] PR first: [URL]

  For any change — Scout splits it into session-sized tasks:
    /sparkle:task "<request>"

  For a feature to track on the roadmap:
    /sparkle:roadmap feature create [name]

Next likely: /sparkle:task "<request>"
```

(R8 breadcrumb: the final display always ends with `Next likely: /sparkle:roadmap feature create <name>` — or `Next likely: /sparkle:task <description>` when the user indicated their first piece of work is a quick fix.)

