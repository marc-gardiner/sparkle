# Ignite — the default flow

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/ignite.md` when `/sparkle:ignite` is
invoked with no subcommand. This is the Sparkle-and-git bootstrap: everything from
the discovery gather through the final summary. The `e2e` and `ux`
subcommands do not load it — they have their own sub-flows in this directory.

Sections run top-to-bottom as written — nothing here jumps around except where a
step says so explicitly. A cross-reference (from this file or another) names a
section, same-file or with a leading repo-relative path for cross-file, in a single
backtick span with the section sign before the heading text — see any `§` reference
below for the live shape — written without backticks inside the citation even when
the real heading has them (the checker strips those before comparing), never a bare
number; `scripts/reference-guard.sh` (its `section-cite` check) checks that every such citation still
resolves.

---

## Discovery (mandatory) — via the consolidated probe

Run the discovery + environment gather as a **single call** to the plugin's probe, in place:

```
bash "${CLAUDE_PLUGIN_ROOT}/templates/sparkle-probe.sh" <metadata_branch>
```

This one script implements the `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` sequence (synchronous fetch — init is a mutating command) **plus** init's cheap detection signals, all in one invocation: repo/branch/remote, clean-tree porcelain, `fetch --prune`, in-flight `<type>/*`/`sparkle/*` branches (local + remote), worktrees, .sparkle/CLAUDE.md presence, codebase-maturity counts (source files, commits, contributors), PR-CLI availability, ecosystem manifests, the project's own docs (`DOCS ===`, read by `context/ignite/brownfield-exploration.md`), and the quality configs the project already has (`QUALITY ===`, read by `§ Quality Topology`). Parse its `KEY: value` / `SECTION ===` output and hold it in memory for the rest of the command; pass it to the explorers in their dispatch prompts.

The probe script is not copied anywhere: it is a one-time reader, and a copy would end up in the init commit. A copy under `.sparkle/` is wrong too: the probe's `sparkle_exists` and `porcelain_sparkle` would then report a Sparkle that ignite has not made yet.

In `auto` mode this call runs without a prompt; otherwise it prompts once, same as any other bash call in this session. The per-command discovery in `discovery.md` remains the canonical contract — the probe is just the consolidated mechanism init uses.

**Init-specific tolerances** (init often runs on brand-new projects):
- Not a git repository → probe reports `is_git_repo: false`; continue with init (git workflow features are skipped later in `§ Git Environment Detection`).
- Git repo with no remote → probe skips the fetch and remote-branch listing; run the local steps only. No warning banner needed — this is a normal solo/fresh-repo state.
- Fetch fails (network, auth) → probe reports `fetched: false`; continue with local + cached refs, prefix subsequent output with `WARNING: cached refs only`.
- Probe reports `jq: missing` → tell the human now, before anything is written: Sparkle's hooks read their input with `jq`, so until it is installed every `git commit` and `git push` made from Claude Code is blocked, this command's own commit included. Give the install command from the probe's line for their system (`winget install jqlang.jq`, `brew install jq` or `sudo apt-get install jq`; https://jqlang.org/download/), and continue once they say it is installed.

### Clean-Tree Gate

After discovery, enforce the clean-tree rule — **skip gracefully if `.sparkle/` does not exist yet** (nothing to protect on first init). Use the probe's already-captured `porcelain_sparkle:` (current checkout) and `WORKTREES ===` output rather than re-running `git status`:

```
IF probe sparkle_exists: true AND probe porcelain_sparkle is non-empty
   (current checkout; for additional worktrees consult the probe's WORKTREES section):
    HALT with message:
    "Uncommitted Sparkle changes: <files>. [UNCOMMITTED SPARKLE EDITS]
     Fix: commit or stash them, then run /sparkle:ignite again."
```

---

## Sparkle Integration

**Creates/Updates:**
- `CLAUDE.md` - **Project guidance for Claude Code** (Sparkle workflow configuration)
- `.sparkle/profile.md` - The one project profile: purpose, personas, principles, architecture, layout, testing, stack, external systems, commands, known failures, and a `## Sources` table saying where each answer came from (format: `${CLAUDE_PLUGIN_ROOT}/templates/profile-template.md`, checked by `scripts/profile-check.sh`)
- `.sparkle/roadmap/profile-gaps.md` - Only when a profile question went unanswered: one `proposed` item, one bullet per open question
- `.sparkle/roadmap/doc-drift.md` - Only when the explorers found a doc that disagrees with the code: one `proposed` item, one bullet per mismatch
- `.sparkle/roadmap/quality-gaps.md` - Only when a quality check that fits the project needs something first and was not set up: one `proposed` item, one bullet per dimension (`context/ignite/quality-topology.md § Build the proposal`)
- `.sparkle/quality.md` - The quality topology, only when the human says yes to a proposal (`§ Quality Topology`); with none, the registry's defaults apply
- `.sparkle/tasks/` - Per-task slug files (the folder appears when the first task is written; there is no registry file; `git ls-tree <metadata_branch> .sparkle/tasks/` is the registry)
- `.sparkle/roadmap/` + `.sparkle/roadmap/versions/` - Per-feature and per-version roadmap files (each folder appears when its first file is written)
- `.sparkle/design/`, `.sparkle/reflection/`, `.sparkle/completed/` - Artifact directories (each appears when its first file is written)
- `.sparkle/.local/` - Gitignored advisory cache (discovery's `feature-index.json` lives here)
- `.sparkle/sparkle-config.md` - Machine-config only: version tracking, Git & Branching (v2) keys, and E2E defaults once `/sparkle:verify` adds them on its first browser run (no reference/prose content — see `${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md`)
- `.sparkle/agent-rules/` + `.sparkle/agent-rules/_learned/` - Directories for user-authored and auto-generated learned rules (each folder appears when its first rule is written; no default rule file is scaffolded — see `docs/agent-rules-examples.md` for copy-and-adapt starting points)
- `.gitignore` - Gains `.sparkle/.local/`, `.sparkle/.test-logs/`, `.claude-logs/` and `.untracked/` entries

**Does NOT create any state file, because v2 has none.** The task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on `metadata_branch`, and learning metadata lives in `_learned/*.md` frontmatter. A mutable registry or narrative log under `.sparkle/` is a category error, not a missing feature — anything outside the canonical set in `${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md` is drift, classified by its **Drift Classification Rule** and reported by `/sparkle:doctor`'s `naming-drift` check.

---

## Workflow

### Verify Sparkle Is Set Up

Check whether `.sparkle/profile.md` exists.

**If it does NOT exist** (no `.sparkle/`, an empty one, or one without a profile):
- Create the directory structure
- Proceed to `§ Brownfield Detection & Sparkle Bootstrap` (full discovery)

**If it exists:**
- Proceed to `§ Sparkle Refresh (Existing Repos)` (check it, refresh only what is stale)

```
.sparkle/
├── tasks/            ← per-task slug files (<slug>.md); the directory listing IS the registry
├── roadmap/          ← per-feature files (<feat-slug>.md)
│   └── versions/     ← per-version files (<version-slug>.md)
├── design/           ← design decision documents (<slug>-<feature-type>.md)
├── reflection/       ← reflection documents (<slug>-reflection.md)
├── completed/        ← completed task close-out docs
├── .local/           ← gitignored advisory cache (never a truth source)
├── profile.md        ← the project profile: what the project is and how it is built, tested and run
├── quality.md        ← quality topology: which dimensions are enforced (optional; § Quality Topology)
├── sparkle-config.md ← machine-config only (version, git keys; E2E defaults only after `/sparkle:verify`'s first browser run)
└── (other files as needed)
```

---

### Brownfield Detection & Sparkle Bootstrap

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/brownfield-exploration.md`

This file contains the full brownfield detection workflow: codebase maturity assessment, repository structure detection (mono-repo vs poly-repo), classification criteria, the project's own docs from the probe, 2 parallel explorer subagents, the init report and the gap questions, the gaps item, and writing `.sparkle/profile.md`.

**Reuse the probe output**: the cheap classification signals — `source_file_count`, `commit_count`, `contributor_count` (from the probe's `MATURITY ===` section) and the `ECOSYSTEM ===` manifest list — were already gathered in Discovery. Use them directly for greenfield/brownfield classification rather than re-running `find`/`git rev-list`. The 2 parallel explorer subagents (one reads the code, one digests the docs) run for brownfield projects.

If classified as **greenfield**, skip to `§ Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)`.

---

### Sparkle Refresh (Existing Repos)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/refresh.md`

This file says how a re-run checks the profile: one script run, and an explorer only for a stale or open question. After refresh, proceed to `§ Git Environment Detection`.

---

### Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)

A greenfield project has nothing to explore, so it runs no explorer. It writes `.sparkle/profile.md` from what exists, asks the two questions only its owner can answer, and records the rest as not there yet. The three blocks at the end of this step — **v2 directory structure**, **.gitignore entry**, and **sparkle-config.md** — run for BOTH greenfield and brownfield paths (brownfield runs them after `§ Brownfield Detection & Sparkle Bootstrap` has written the profile).

1. **Commands, from the manifest.** When the probe's `ECOSYSTEM ===` section lists a manifest that declares scripts (a `package.json` `scripts` block, a `pyproject.toml` script table, a `Makefile`), read it and write the commands it declares as `## Commands` subsections in the profile's format (`templates/profile-template.md`), `value`, sourced to that manifest. Never invent one. With no manifest, or none with scripts, `commands` is a `none` row.
2. **Purpose and personas, from the owner.** Ask the three-way question of `context/ignite/brownfield-exploration.md § Show the init report, then ask about the gaps` for these two questions only: `Point me at it`, `Give it now`, `It does not exist`. No explorer runs, so for `Point me at it` read the named file yourself and write a digest of at most 15 lines, each ending with the heading it came from. An answer that is not given leaves a `gap` row and a bullet in `.sparkle/roadmap/profile-gaps.md` (`context/ignite/brownfield-exploration.md § Gaps become one tracked item`). Nobody to ask: both are gaps.
3. **Everything else is `none`**, with Source `no code yet` and Checked `greenfield`: principles, architecture, layout, testing, stack and external systems have nothing to read. Ignite's refresh asks those rows again once code exists (`context/ignite/refresh.md`).
4. Write the profile, then run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh` and fix each `FAIL` before going on, as `context/ignite/brownfield-exploration.md § Write .sparkle/profile.md` does.

**Create only the folders that hold something now (no registry files, no placeholder files):**

```bash
mkdir -p .sparkle/.local
```

Create no other `.sparkle/` folder here, and add no `.gitkeep` or other empty placeholder
file. Git does not track an empty folder, so a folder made now would never reach
`metadata_branch` anyway, and a placeholder file is noise in the init PR. Each canonical
folder (`tasks/`, `roadmap/`, `roadmap/versions/`, `design/`, `reflection/`, `completed/`,
`agent-rules/`, `agent-rules/_learned/`) is created by whatever first writes a file into it
(`mkdir -p` before a shell write; the Write tool creates parents itself).
`/sparkle:doctor` does not report an absent empty canonical folder
(`context/sparkle-manifest.md § Drift Classification Rule`).

`.sparkle/agent-rules/` starts absent. Init scaffolds no default rule file: a generic
coding-standards rule (naming, error handling, "parameterized queries") is instruction a
current model already follows, and injected at `high` priority on `**/*` it is context cost on
every dispatch for no behavior change. `agent-rules/` is the user's extension point;
`docs/agent-rules-examples.md` holds copy-and-adapt starting points for when a project has a
convention the model keeps getting wrong.

**Add `.sparkle/.local/`, `.sparkle/.test-logs/` and `.claude-logs/` to `.gitignore`:**

For each of the three paths, if `.gitignore` exists and does not already contain that line, append it. If `.gitignore` does not exist, create it with the three lines. (`.local/` is an advisory cache and `.test-logs/` holds a task's fix-loop and adversarial logs, which only the build guard, the capture and the findings script read before the merge. `.claude-logs/` holds the full output the verifier agent saves from each command it runs. None may sync between machines. An un-ignored log file would be swept into the task PR by `git add -A`.)

**Create sparkle-config.md with version stamp:**

Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` to get the current plugin version.

```markdown
# .sparkle/sparkle-config.md
## Sparkle

This section is auto-managed by `/sparkle:ignite`. Do not edit manually.

- **Sparkle Version**: [version from plugin.json]
- **Initialized**: [today's date YYYY-MM-DD]
- **Last Updated**: [today's date YYYY-MM-DD]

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

- **Default branch** — probe `default_branch:` (the probe tries `origin/HEAD`, then the remote's own HEAD, then the current branch, then `main`, so the last two are only for a repo with no remote answer).

  (If you genuinely need a value the probe didn't capture, run a single targeted command rather than re-running the whole detection battery.)

- **On a re-run, show the saved answers first** (only if git repo)

  When `.sparkle/sparkle-config.md` already holds `close_strategy`, `metadata_branch`,
  `protected_branches` and `pr_target`, and perhaps `universe_path`, from an earlier run, show them
  in one block and ask once: keep these answers (the default) or change them. Keep: skip Determine
  Close Strategy, the Multi-Stage Promotion Question and the universe pick in `§ Story Complete Spec
  Gate Offer`, and write the same values back. Change: ask those questions as written below. Asking
  four questions again whose answers are on disk only costs the person time. With no saved answers
  (a first run), ask as written below.

- **Determine Close Strategy** (only if git repo)

  Ask the user how they want completed tasks handled:
  ```
  How should completed tasks be delivered?

    1. Push & PR (Recommended for teams)
       Push the task branch to remote and create a pull request.
       The branch is NOT merged locally - the PR process handles merging.

    2. Local Merge
       Merge the task branch into main locally.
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
- If **Yes**: `metadata_branch: dev`, `protected_branches: [dev, main]`, `pr_target: dev`
- If not a git repo or no remote: skip the prompt and use the single-branch defaults (current branch or `main`)

**Note**: the `dev → main` promotion is the team's release process — sparkle does not manage it.

#### Write the Git & Branching (v2) Section to sparkle-config.md

Add (or update) the `## Git & Branching (v2)` section in `.sparkle/sparkle-config.md`, using the format from `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Git & Branching (v2):

```yaml
metadata_branch: [main | dev — from the promotion question above]
protected_branches: [[main] | [dev, main]]
pr_target: [main | dev]
close_strategy: [push-and-pr or local-merge — from Determine Close Strategy above]
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Write `worktree_root` exactly as shown, with the `<repo-slug>` placeholder left in: this file is shared, and
`scripts/worktree-root.sh` fills the name in on each machine. Never write a filled-in or personal path here;
a person who wants their worktrees elsewhere puts one path in the gitignored `.sparkle/.local/worktree_root`
(`${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Worktree Location). These keys are read by every sparkle command for branch routing and protected-branch enforcement (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).

Then, still within Git Environment Detection:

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

After Sparkle setup is complete (but before the CLAUDE.md setup below), display
intermediate summary:

```
<repo-name> · Sparkle files done

Project: [Project Name]
Type: [Brownfield/Greenfield]
Repository: [Mono-repo (Tool) / Poly-repo]
Git Provider: [GitHub/None]

Sparkle Files Created/Updated:
- .sparkle/profile.md
- .sparkle/roadmap/profile-gaps.md  (only when a profile question is open)
- .sparkle/roadmap/doc-drift.md  (only when a doc disagrees with the code)
- .sparkle/roadmap/quality-gaps.md  (only when a quality check needs something first and was not set up)
- .sparkle/.local/           (gitignored advisory cache)
- .sparkle/sparkle-config.md  (incl. Git & Branching v2 settings)
- (tasks/, roadmap/, design/, reflection/, completed/ and agent-rules/ appear when first written to)

Proceeding to configure CLAUDE.md...
```

**Say once when the stack is not supported.** Supported stacks are .NET/C#, TypeScript/JavaScript
(Node, Bun, Vue) and Python (README.md § Honest Limits). Take the project's main language from
`.sparkle/profile.md` § Stack as written above (its first language line), or, when the profile
has no Stack section, from the probe's `ECOSYSTEM ===` manifests. When that language is not one of
the supported stacks, add one line to this summary, above `Proceeding to ...`:
`Note: <language> is not a supported stack. Sparkle will run, but its rows for <language> (test,
build and lint commands, mutation and SBOM tools, C4 extraction) are not supported.` Say it here
only, not again in the final summary. With no language found, say nothing.

---

### Secrets Deny Rules Note

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/secrets-deny.md`

Ignite writes no settings file. The file holds the `permissions.deny` block to print in the final summary for the human to paste into `.claude/settings.json`.

---

### CLAUDE.md Setup

**Purpose**: Install or update the project's `CLAUDE.md` file with Sparkle guidance.

#### Why CLAUDE.md Matters

Claude Code reads `CLAUDE.md` at the start of every session. The Sparkle block in it is short on
purpose (`templates/CLAUDE-template.md`, 25 lines at most): `/sparkle:go` is the starting point, the
three rules for working with branches, and a pointer to where everything else lives. Without it a
session does not know the project uses Sparkle.

#### Apply the Sparkle block

The template is one block, wrapped in `<!-- sparkle:begin -->` and `<!-- sparkle:end -->`. Append it
as it is: add no heading, no `# CLAUDE.md` title and no intro line of your own. The markers, not a
heading, say whether Sparkle is already there.

Run this with the Bash tool, so the user's own text is never retyped. It handles all three cases,
and it keeps the file's own line endings: a file with CRLF line endings stays CRLF (the markers are
matched with the carriage returns taken off, so a CRLF file's block is found, not appended twice).

```bash
T="${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-template.md"
if [ ! -f CLAUDE.md ]; then
  cp "$T" CLAUDE.md                                   # no file: it holds just the block
else
  CRLF=no; [ "$(tr -cd '\r' < CLAUDE.md | wc -c)" -gt 0 ] && CRLF=yes
  tr -d '\r' < CLAUDE.md > CLAUDE.md.sparkle-lf
  if grep -q '^<!-- sparkle:begin -->$' CLAUDE.md.sparkle-lf && grep -q '^<!-- sparkle:end -->$' CLAUDE.md.sparkle-lf; then
    # block present: replace exactly the lines from begin to end, in place
    awk -v tpl="$T" '
      /^<!-- sparkle:begin -->$/ && !done { while ((getline l < tpl) > 0) print l; skip = 1; done = 1; next }
      skip && /^<!-- sparkle:end -->$/ { skip = 0; next }
      !skip { print }
    ' CLAUDE.md.sparkle-lf > CLAUDE.md.sparkle-new
  else
    # no block: append it after the user's text, one blank line between
    { cat CLAUDE.md.sparkle-lf; printf '\n'; cat "$T"; } > CLAUDE.md.sparkle-new
  fi
  if [ "$CRLF" = yes ]; then awk '{ printf "%s\r\n", $0 }' CLAUDE.md.sparkle-new > CLAUDE.md; else cp CLAUDE.md.sparkle-new CLAUDE.md; fi
  rm -f CLAUDE.md.sparkle-lf CLAUDE.md.sparkle-new
fi
```

Run again on a file that has the block, it changes only the block. When `CLAUDE.md` is a source in
`.sparkle/profile.md`, the brownfield step has already run it, before it recorded that source's blob
id (`context/ignite/brownfield-exploration.md § Write .sparkle/profile.md`); this run then changes
nothing, and still prints the line below. A file with just one of the two
markers counts as "no block": show it to the user and ask before appending a second copy.

**Output to user** (one line, naming which case ran):
```
CLAUDE.md: created | updated the Sparkle block in place | appended the Sparkle block
```

#### Verify CLAUDE.md Installation

Use the **Grep** tool (not Bash): search `CLAUDE.md` for `^<!-- sparkle:begin -->\r?$` and for
`^<!-- sparkle:end -->\r?$`. Each must match exactly once. If either does not:

```
CLAUDE.MD VERIFICATION WARNING

The Sparkle block is missing or has a stray marker in CLAUDE.md.
Re-run /sparkle:ignite, or add templates/CLAUDE-template.md by hand.
```

---

### Quality Topology (Greenfield + Brownfield + Refresh)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ignite/quality-topology.md` and follow it in full.

It proposes `.sparkle/quality.md` from the surfaces the project has (UI, API, model calls, a
data store) and from the quality targets a project doc states (both come back from the brownfield
explorers), shows the result, and writes it only when the human says yes, as `advise` (recommended; reported, never blocks) or `enforce`. It proposes only dimensions the project can read now, and lists the rest as "needs X first". Nothing to propose → it skips silently, and the registry's defaults apply. Then, whatever
the answer, it offers the CI workflow that topology asks for (`scripts/quality-ci.sh`, with the
commands build's verifier runs) and writes it only on yes; it does not offer it when the project's own CI already runs every one of those commands (`scripts/ci-parity.sh`). Last, it shows the sparkle profile
(`scripts/quality-profile.sh`) beside the config files the probe found covering a dimension
outside Sparkle, and copies that list into `quality.md`'s Notes only on yes; a config file is
never a reading. Runs on every path, after the Sparkle files exist and before the optional
setups below.

---

### Story Complete Spec Gate Offer (Greenfield + Brownfield)

Offer the opt-in spec gate (`CLAUDE.md` § Story Complete Spec Gate) when the project keeps a
Story Complete universe. Find the universes folder:

1. `nsm-context root` when `command -v nsm-context` succeeds. It prints the absolute path of the
   universes folder on stdout and exits 1 (reason on stderr) when it cannot resolve one
   ([Story Complete](https://github.com/marc-gardiner/story-complete): `nsm-context --help`). It prints a
   path even when the folder does not exist yet, so use it only if that directory exists.
2. Otherwise a `.story-complete.toml` at the repo root (its folder setting names the universes
   folder), or a `universes/` folder at the repo root.

Each subfolder of the universes folder is one universe. If there are none, say nothing and skip.
Otherwise list them and ask which one to gate on, or none. On a pick, add a `## Story Complete`
section to `.sparkle/sparkle-config.md` with `- **universe_path**: <repo-relative path>`
(format: `${CLAUDE_PLUGIN_ROOT}/templates/sparkle-config-template.md` § Story Complete), then
confirm with `bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh --presence .` (the script needs the project root as its last argument). Show its `spec:` line; on
`ERROR` (for example `nsm-validate` is not installed) keep the key and print the line, since it
names the fix. When nobody can be asked (a non-interactive run), write nothing and add one line to
the summary naming the universes found and how to set the key by hand.

### Known Failures (Greenfield + Brownfield)

After `.sparkle/profile.md` is written, run its Full Suite command (`## Commands` › `### Full Suite`)
once. For each test that fails, run that test alone on the target branch (`pr_target`) in a throwaway
worktree (`git worktree add --detach <path> origin/<pr_target>`). Where it fails there too, it is a
known failure: ask whether to add a row to the profile's `## Known Failures` table (test id, what
fails, since when or which branch, why it is known). When nobody can be asked, add the row and say so
in the summary. A test that fails only here is not a known failure: report it, do not list it.

Set the `known-failures` row in `## Sources` from what happened, in every case, because the profile
was written before this step ran:

| What happened | `known-failures` row | `## Known Failures` section |
|---|---|---|
| a known failure was listed | `value`; Source `ran at ignite on origin/<pr_target>`; Checked the date | the table, under the format's heading |
| the suite ran and nothing failed on the target branch | `none`; Source `ran at ignite, none failing`; Checked the date | left out |
| no Full Suite command, or it could not run | `none`; Source `no Full Suite to run at ignite`; Checked the date | left out |

### Optional E2E Setup (Greenfield + Brownfield)

Ignite sets up no browser E2E. `/sparkle:verify` asks its own setup questions (base URLs, persona map, auth strategy, UX patterns) on its first browser run, so there is nothing to ask here and nothing to run first.

This heading stays because `§ Quality Topology` reads the project's web/UI heuristic from it: a `package.json`, a `tsconfig.json` or an `.html` file in the repo.

---

### Optional C4 Architecture Documentation (Brownfield Only)

Ignite does not run `/sparkle:c4` and does not ask whether to. In the run that showed it, C4's
orchestration inside the ignite session pushed it to a 360k-token context, close to the 400k cap.
C4 is a long job of its own (it dispatches up to nine kinds of agent), so it gets its own session.

What ignite does is name it, in `§ Final Summary and Next Steps`, as an optional next step. List it
only when **all** of these hold, and say nothing otherwise:
- The project was classified as **brownfield** in `§ Brownfield Detection & Sparkle Bootstrap`.
- `.sparkle/c4/c4-index.md` does not exist (C4 has not been run).
- It is **large** (either): 3 or more rows in the profile's `## Layout` table, or 50 or
  more source files matched by **Glob** on `**/*.{ts,tsx,js,jsx,py,go,rs,java,kt,rb,php,cs,swift}`, excluding
  `node_modules`, `.git`, `vendor` and build directories.

C4 documentation is purely additive: a project that never runs `/sparkle:c4` is unaffected.

---

### Commit Init Writes (Branch Routing)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (the protected-branch rule), `/sparkle:ignite` writes land on **`sparkle/ignite`** with a PR to `<metadata_branch>`.

**Decide the path:**

- **Protected-branch project** (a remote exists AND the current branch is in `protected_branches`, set in `§ Git Environment Detection` — typically `main` or `dev`): route through `sparkle/ignite`.
- **Unprotected / solo project** (no git repo → skip this step entirely; no remote; fresh repo with no commits; or current branch is not protected): a direct commit on the current branch is acceptable. Stage the init writes, ignite's `.github/` writes included, commit with `chore: initialize sparkle (v2)`, and continue to `§ Final Summary and Next Steps`.

**Ignite's `.github/` write is project code, not Sparkle metadata.** It is the CI workflow (`.github/workflows/sparkle-quality-per-pr.yml`, `§ Quality Topology`). It belongs on `pr_target`: the workflow runs on pull requests into it. On the protected-branch path it joins the init commit **only when `pr_target` is `metadata_branch`** (the default), because then the init PR lands there. When the two differ (a project whose code merges into a different branch than the one holding Sparkle state, `context/branch-routing.md § Sparkle File Taxonomy`), leave it out of the commit, uncommitted in the working tree, and add to the final summary: `Commit <the .github/ file ignite wrote> in a pull request to <pr_target>; the init PR goes to <metadata_branch>, where it would not take effect.` The unprotected path's direct commit takes it too.

**Before either path commits, check the profile once more.** The Known Failures step and the quality step run after the profile was first written, and either may have changed it:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh
```

Exit 1: show each `FAIL` line, correct the profile or the gaps file, and run it again; never commit a profile that fails. Exit 2 (not a git checkout, or no commit yet) means there is nothing to check sources against: say so and go on. `STALE` lines at this point mean a source moved while ignite ran: refresh that Checked cell. The exception is `CLAUDE.md`: its Checked blob was taken after the Sparkle block went in (`context/ignite/brownfield-exploration.md § Write .sparkle/profile.md`), and the check reads `HEAD`, which does not hold the block until this commit, so its `STALE` line goes away once the commit is made.

**Protected-branch path** (follows the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — Sparkle's own branches skip worktrees and use stash-around-checkout):

1. Create `sparkle/ignite` off `origin/<metadata_branch>` if it doesn't exist; switch to it. Ignite's writes are new/untracked files plus `CLAUDE.md`/`.gitignore` edits — they carry across the checkout.
2. Stage the init writes: `.sparkle/`, `CLAUDE.md`, `.gitignore`, and ignite's `.github/` writes when `pr_target` is `metadata_branch` (above). (Respect the project's ignore rules — `.sparkle/.local/`, `.sparkle/.test-logs/` and `.claude-logs/` stay uncommitted.)
3. Commit: `chore: initialize sparkle (v2)`
4. Push to origin.
5. **Provision the full `sparkle:*` label set** (idempotent; once, up front so every future sparkle PR can attach its category label — `gh` silently drops `--label` for a non-existent label). Skip silently if no PR CLI. Run the `ensure_label` batch from `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § Label provisioning:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:admin"                  1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:ignite"                   c5def5 "Sparkle: state initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
6. Open a PR to `<metadata_branch>` via `gh`, title per `context/pr-conventions.md § Titles` (the project's own commit style, e.g. `chore: initialize sparkle`), following `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` (`--label sparkle:ignite`, risk class `additive`).
   The body follows `context/pr-conventions.md § The PR body` and two more rules, both written for this PR:
   - **Name the profile** (`context/pr-conventions.md § Section rules`). `Verification` gets one bullet for `.sparkle/profile.md` (the one agent-written document this PR adds): what it was built from (the project docs the doc explorer digested, the code and config the code explorer read, and what the human gave), its `## Sources` table in a line (how many answers are `derived`, `value`, `owner`, `gap` and `none`), and the 3-5 values most worth a human checking (a command, a count, a version). `scripts/pr-body-guard.sh` (`reference-docs`) refuses a body that leaves the file out.
   - **List every doc mismatch the explorers reported** (`context/ignite/brownfield-exploration.md § Two explorers, in parallel`) as a `🔍 **Found**` beat in `Story`: the document and place, what it says, what the code shows. Ignite does not edit that document, and does not leave the mismatch out.
   - **When a profile question is open**, add a `📌 **Deferred**` beat naming `.sparkle/roadmap/profile-gaps.md`, where it is tracked.
   - **When the explorers reported doc mismatches**, add a `📌 **Deferred**` beat naming `.sparkle/roadmap/doc-drift.md`, where they are kept after this PR merges (the `🔍 **Found**` beats above stay).
   - **When a quality check needs something first**, add a `📌 **Deferred**` beat naming `.sparkle/roadmap/quality-gaps.md`, where each one is tracked with what it needs.
   Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/pr-body-guard.sh <body-file>` and publish that same file with `--body-file`.
7. Print the PR URL, then switch back to the previous branch.

**If the PR CLI is missing or unauthenticated**: halt before PR creation and leave the branch pushed. Print "The PR tool is missing or not signed in, so no PR was opened; your work is pushed on <branch>. [PR CLI NOT AVAILABLE]" and "Fix: open the PR yourself: <branch URL>" (or install and sign in to `gh`, then run /sparkle:ignite again). **Never silently fall back to a direct commit on a protected branch.**

**Note**: until the init PR merges into `<metadata_branch>`, other sparkle commands won't see the Sparkle files on the metadata branch. Tell the user to merge the init PR before starting their first task.

---

### Final Summary and Next Steps

After all setup steps complete (Sparkle, CLAUDE.md), display final summary:

```
<repo-name> · ignite done

Project: [Project Name]
Type: [Brownfield/Greenfield]
Repository: [Mono-repo (Tool) / Poly-repo]
Git Provider: [GitHub/None]

Files created/updated:
  Project Root:
    - CLAUDE.md              - Claude Code guidance (Sparkle workflows)
  Sparkle (.sparkle/):
    - profile.md             - Project profile: purpose, principles, layout, testing, commands, and where each came from
    - roadmap/profile-gaps.md - Open profile questions, one bullet each [only when there are any]
    - roadmap/doc-drift.md   - Docs that disagree with the code, one bullet each [only when there are any]
    - roadmap/quality-gaps.md - Quality checks that need something first, one bullet each [only when there are any]
    - quality.md             - Quality topology [written / not proposed / declined]
    - tasks/                 - Per-task slug files (git ls-tree = registry)
    - roadmap/ + versions/   - Per-feature & per-version roadmap files
    - design/, reflection/, completed/ - Artifact directories
    - .local/                - Advisory cache (gitignored)
    - sparkle-config.md      - Machine-config: version, git (E2E defaults after /sparkle:verify's first browser run)
    - agent-rules/ + _learned/ - appear when a rule is first written
  Git:
    - .gitignore             - .sparkle/.local/, .sparkle/.test-logs/, .claude-logs/, .untracked/ entries added
    - .github/workflows/sparkle-quality-per-pr.yml - CI on every PR [written / current / declined / not offered — your CI already runs <commands> / not written — no test, build or lint command / left for a PR to <pr_target>]; the sparkle-verdict job needs the SPARKLE_TOKEN repository secret
    - sparkle:* PR labels    - Provisioned (<how many `ensure_label` lines the label step ran>) [or: skipped — no PR CLI]
    - Init PR: [URL]         - sparkle:ignite → <metadata_branch>
      (or: committed directly to [branch] — unprotected/solo project)
  Secrets:
    - [the permissions.deny block from context/ignite/secrets-deny.md, or: already in .claude/settings.json]

Before you start:
  [If a PR was opened] Merge the init PR first: [URL]

  [A linter was found] Optional: turn on its rule for TODO-style markers, so unfinished work is
  flagged where the linter runs. ESLint: [`no-warning-comments`](https://eslint.org/docs/latest/rules/no-warning-comments).
  Ruff: [`FIX001`](https://docs.astral.sh/ruff/rules/line-contains-fixme/) (FIXME),
  [`FIX002`](https://docs.astral.sh/ruff/rules/line-contains-todo/) (TODO), and
  [`ERA001`](https://docs.astral.sh/ruff/rules/commented-out-code/) for commented-out code.
  Name only the rules for the linter you found. Ignite does not edit the linter config. No .NET
  rule is named: none was confirmed in official docs.

  Start with your idea — shape it into a spec and tasks:
    /sparkle:spec "<your idea>"

  For a quick fix you can state in a sentence (second option):
    /sparkle:build "<request>"

  For a feature to track on the roadmap:
    /sparkle:roadmap feature create [name]

  [Large brownfield codebase, no C4 yet] Optional, in its own session, not this one:
    /sparkle:c4   - maps the code as C4 architecture docs

Next likely: /sparkle:spec "<your idea>"
```

(the Next-likely breadcrumb: the final display always ends with `Next likely: /sparkle:spec "<your idea>"` — or `Next likely: /sparkle:build "<request>"` only when the user said their first piece of work is a quick fix.)

