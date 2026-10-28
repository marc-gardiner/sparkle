---
description: Track what you're building and when — features, versions, releases
argument-hint: [subcommand] [args...] [--slug <feat-slug>] [--level 1-4] [--priority high|medium|low] [--yes] [--offline]
---

# ROADMAP - Product Roadmap Management

Manage the product roadmap with version-based feature tracking, complexity evaluation, release management, and task linking.

This is the **admin-operations hub**: every mutating roadmap operation lands as one commit on the long-lived rolling `chore/sparkle-admin` branch and reaches `metadata_branch` via the single rolling admin PR (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — Rolling `chore/sparkle-admin` PR). Exception: `feature link` rides on the active feature branch (spec §4.1).

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.** Roadmap
manages features and versions rather than work items — it enters `ops.roadmap`,
task-independent, so it records no provenance, and `entry.slug-check` /
`entry.sync-check` / `entry.branch-check` skip. Deltas:

- **Classify the subcommand first.** If `$ARGUMENTS` is empty, skip the lane
  entirely — Step 0.1 displays usage and stops.
- `view` is read-only: `entry.discovery-check` fetches in the background behind a
  "syncing…" indicator, and `entry.clean-tree-check` skips
  (`command_writes_no_memory`). Every mutating subcommand
  (`feature create/update/move/link/unlink`, `version create/activate/release`)
  runs both for real.
- `--offline` skips the fetch with a `WARNING: cached refs only` banner.

---

## Step 0.1: Check Arguments

**Arguments provided**: `$ARGUMENTS`

### If No Arguments Provided

If `$ARGUMENTS` is empty or blank, display this usage summary and STOP:

```
ROADMAP - Product Roadmap Management

USAGE:
  /sparkle:roadmap [operation] [subcommand] [args...]

VIEW OPERATIONS:
  /sparkle:roadmap view                    View full roadmap summary
  /sparkle:roadmap view [version]          View specific version (e.g., v1.0.0, next)

FEATURE OPERATIONS:
  /sparkle:roadmap feature create [name] [description?]
                                   Create new feature in 'next' backlog
                                   (Evaluates and stores complexity level;
                                    --slug <feat-slug> overrides the derived slug)
  /sparkle:roadmap feature update [feat-slug] [description?]
                                   Update feature metadata
  /sparkle:roadmap feature move [feat-slug] [ver]  Move feature to different version
  /sparkle:roadmap feature link [feat-slug] [task-slug]   Link task to feature
  /sparkle:roadmap feature unlink [feat-slug] [task-slug] Unlink task from feature

VERSION OPERATIONS:
  /sparkle:roadmap version create [name]   Create new version (e.g., v1.0.0)
  /sparkle:roadmap version activate [name] Activate version (freeze features)
  /sparkle:roadmap version release [name]  Release version (permanently lock)

EXAMPLES:
  /sparkle:roadmap view                    Show full roadmap
  /sparkle:roadmap view v1.0.0             Show v1.0.0 details
  /sparkle:roadmap feature create Auth     Create "Auth" feature (prompts for description)
  /sparkle:roadmap feature create Auth User login and registration system
                                   Create with inline description
  /sparkle:roadmap feature update newsletter-distribution Updated description here
                                   Update feature description
  /sparkle:roadmap feature move payment-integration v1.1.0
  /sparkle:roadmap version create v1.0.0
  /sparkle:roadmap version activate v1.0.0

All mutating operations land on the rolling chore/sparkle-admin branch and
its single admin PR (feature link rides the active feature branch instead).
```

### If Arguments Provided

Continue to the appropriate operation section below based on the command structure.

---

## When to Use

Use `/sparkle:roadmap` to:
- View the roadmap or specific versions
- Create, update, and move features (with automatic complexity evaluation)
- Create versions and manage version lifecycle (activate, release)
- Link tasks to features

## Sparkle Integration

There is no monolithic roadmap file and no task registry file. The roadmap is **per-entity files** read from the metadata branch; the task registry **is** `git ls-tree <metadata_branch> .sparkle/tasks/` plus in-flight branch tips from discovery.

**Reads (via `git show` / `git ls-tree` — never the local working tree, invariant 6):**
- `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/` - Feature listing (the `versions/` subdirectory holds version files)
- `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` - Feature details (frontmatter: `version`, `linked_tasks`, `status`, plus `priority`, `complexity`)
- `git show <metadata_branch>:.sparkle/roadmap/versions/<version-slug>.md` - Version status + feature slug list
- `git show <metadata_branch>:.sparkle/tasks/<task-slug>.md` - Completed-task lookups for linking; in-flight task state comes from `git show feature/<task-slug>:.sparkle/tasks/<task-slug>.md` (discovery index)
- `.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, plugin version (config bootstrap)
- `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md` - Complexity decision tree

**Read order for roadmap entities (mutating ops):** read from the `chore/sparkle-admin` tip when that branch exists — it is `metadata_branch` plus any not-yet-merged admin commits — otherwise from `<metadata_branch>`. `view` reads both and marks admin-only entries *(pending merge)*.

**Updates (one commit per operation on `chore/sparkle-admin`, pushed; the rolling admin PR to `metadata_branch` is opened or extended — see Admin Write Path below):**
- `.sparkle/roadmap/<feat-slug>.md` - Created/updated feature files
- `.sparkle/roadmap/versions/<version-slug>.md` - Created/updated version files (feature slug lists, status transitions)

**Exception — `feature link` / `feature unlink` of an in-flight task (rides the active `feature/<task-slug>` branch, no PR — spec §4.1):**
- `.sparkle/roadmap/<feat-slug>.md` - `linked_tasks` frontmatter gains/loses `<task-slug>`
- `.sparkle/tasks/<task-slug>.md` - `feature:` frontmatter + Roadmap/Branch header fields

---

## Identifier Resolution

Features are identified by `<feat-slug>` (kebab-case, derived from the feature name per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`). Tasks are identified by `<task-slug>`. **There are no numeric IDs** — the slug is the identifier everywhere.

---

## Admin Write Path (rolling `chore/sparkle-admin` PR)

Every mutating operation in this command (except `feature link`/`unlink` of an in-flight task) writes through this sequence, per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` §Rolling `chore/sparkle-admin` PR and §Chore Branches and Worktrees:

```
1. Freshness check (from discovery): if the previous chore/sparkle-admin PR
   was merged or closed, reset chore/sparkle-admin to the new
   origin/<metadata_branch> HEAD and open a fresh PR before writing.
2. Chore ops skip worktrees — stash-around-checkout in the primary checkout:
   stash (only if dirty with NON-Sparkle changes; dirty Sparkle state
   already halted at the Clean-Tree Gate), checkout chore/sparkle-admin
   (create off origin/<metadata_branch> if missing).
3. Make this operation's edits.
4. ONE commit per admin operation, clear conventional message — e.g.
   roadmap(feature): create newsletter-distribution
   roadmap(feature): move payment-integration to v1.1.0
   roadmap(version): release v1.0.0
5. Append-only: NEVER rebase or force-push chore/sparkle-admin.
6. Push to origin.
7. If no PR from chore/sparkle-admin to <metadata_branch> is open: create it
   via gh. If one is open: the push extends it.
   (PR CLI missing/unauthed: halt here, leave the branch pushed, print the
   branch URL — never fall back to a direct commit.)
8. Update the PR description's running "## Changes" list with this
   operation (e.g., "- Created roadmap feature: newsletter-distribution").
9. Return to the previous branch (pop the stash if one was made).
```

The rolling PR is *expected* to stay open and accumulate commits; review-and-merge happens on the team's rhythm.

PR title, body, labels, and the mutating-change callout follow `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` — prefix `[sparkle:chore-admin]`, label `sparkle:chore-admin`; feature moves and other mutating operations get the `REVIEW: mutating change` callout, feature/version creation is `additive`.

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before any roadmap-edit work-dispatch step. Its purpose: enforce canonical naming from the c4 glossary in roadmap entries (feature names, persona references, action verbs).

**Procedure**:

If `git show <metadata_branch>:.sparkle/c4/c4-glossary.md` fails (file absent on the metadata branch):
- Log: "ℹ Glossary not built (run /sparkle:c4 to enable canonical-term enforcement). Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** the glossary via `git show <metadata_branch>:.sparkle/c4/c4-glossary.md` and parse `## Canonical Terms` per-category tables + `## Bounded Contexts` table.
2. **Scope**: system-wide (roadmap entries touch global vocabulary).
3. **Build the Term Pack** capped at ~2KB:
   - Top 30 most-frequent canonicals across all categories combined
   - All rows in `## Bounded Contexts`
   - Never drop bounded-context entries or `is_canonical_persona=true` roles when truncating
4. **Inject** into all roadmap-edit prompts (or, if the command edits the roadmap directly without a subagent, prepend this Naming Conventions reminder to your own working context):

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     <Canonical> (preferred over: <variants>)
  action:     <canonical> (preferred over: <variants>)
  qualifier:  <canonical>
  role:       <canonical> (canonical persona)
  event:      <Canonical>

BOUNDED CONTEXTS (term has component-specific meaning):
  - In `<component>`, `<term>` = <definition>. Does NOT refer to <other component context>.

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block at the end:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

5. After the roadmap edit completes, search the produced text for `NEW_TERMS_INTRODUCED:`. If present, surface to the user:

```
⚠ N new term(s) introduced this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.

---

## Version Gate

Before processing any operation, verify Sparkle compatibility.

1. Use **Glob** to check if `.sparkle/sparkle-config.md` exists.

2. **If sparkle-config.md does not exist:**
   ```
   SPARKLE VERSION UNKNOWN

   No .sparkle/sparkle-config.md found.
   Run /sparkle:ignite to set up or update Sparkle in this project.
   ```
   **STOP** — do not proceed.

3. **If sparkle-config.md exists**: Read it and extract the `**Sparkle Version**` value.

4. Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` and extract the `version` value.

5. **Compare versions** (major.minor only — patch differences are OK):
   - If project major.minor matches plugin major.minor: **Continue** to operations.
   - If project version is older:
     ```
     SPARKLE VERSION MISMATCH

     Project Sparkle:  v[project_version]
     Installed plugin:      v[plugin_version]

     This project's Sparkle files predate the current release.
     Run /sparkle:ignite to bring this project's Sparkle files to the latest format.
     ```
     **STOP** — do not proceed until the refresh is complete.

---

## Operations

### View Operations

#### View Full Roadmap
```
/sparkle:roadmap
/sparkle:roadmap view
```

`view` aggregates the per-entity files at read time — there is no stored summary to keep in sync:

1. **List entities**: `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/` (feature files) and `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/versions/` (version files)
2. **Read frontmatter** of each version file and each feature file via `git show <metadata_branch>:.sparkle/roadmap/...`
3. **Pending admin changes**: run the same listing against the `chore/sparkle-admin` tip; entries present there but not on `<metadata_branch>` display with *(pending merge — chore/sparkle-admin)*
4. **Linked-task status**: in-flight tasks from the discovery index (`feature/*` branch tips); completed tasks from `git show <metadata_branch>:.sparkle/tasks/<task-slug>.md` (status COMPLETE)
5. **Compute summary statistics** (total features, versions by status, progress percentages) from what was read

Displays:
- Summary statistics (total features, versions by status)
- All versions with their features
- All features with their status, **complexity level**, and linked tasks
- Features at `status: proposed` marked *(proposed — unassessed)* and counted
  separately from the backlog. `/sparkle:ship` opened them (a threshold crossing or a
  promoted structural observation) and no human has ranked one yet, so they have no
  `complexity` to display; showing them as ordinary backlog would present a machine
  suggestion as an accepted plan.

End the display with:
```
Next likely: /sparkle:plan <feat-slug>   (top planned feature in the active/next version)
             — or /sparkle:roadmap feature create [name] if the backlog is empty
```

**Never name a `proposed` feature in that breadcrumb** — it is the top *planned* feature, and
a proposed item has not been assessed. When the backlog is empty but proposed items exist,
point at them instead: `— or /sparkle:roadmap feature update <feat-slug>` to assess one.

#### View Specific Version
```
/sparkle:roadmap view [version]
```

Examples:
- `/sparkle:roadmap view next` - Show planning backlog
- `/sparkle:roadmap view v1.0.0` - Show specific version

Read `git show <metadata_branch>:.sparkle/roadmap/versions/<version-slug>.md`, then each listed feature's file. Same *(pending merge)* marking and `Next likely:` breadcrumb as the full view.

---

### Feature Operations

#### Create Feature
```
/sparkle:roadmap feature create [name] [description?] [--slug <feat-slug>] [--level 1-4] [--priority high|medium|low] [--yes]
```

**Arguments:**
- `name` - Feature name (required, first 1-4 words)
- `description` - Feature description (optional, remaining text after name)

**Flags (make creation deterministic / scriptable):**
- `--slug <feat-slug>` - override the derived slug (charset `[a-z0-9-]`, length ≤ 60)
- `--level <1-4>` - set complexity explicitly; **skips the interactive complexity confirmation** (records `override reason: --level flag`)
- `--priority <high|medium|low>` - set priority explicitly; skips the priority prompt
- `--yes` - non-interactive: accept all inferred defaults without prompting (evaluated complexity, `priority: medium`, derived slug). Implies that any unset value uses its default rather than prompting.

**Parsing rule:** If more than 4 words provided, first 4 words = name, rest = description. Otherwise, entire input = name. Flags are stripped from the input before name/description parsing.

**Prompting rule (single, predictable):** `feature create` **always** confirms priority and complexity interactively, **unless** the corresponding flag (`--priority` / `--level`) is passed or `--yes` is given. With a flag/`--yes` the value is taken as-is and no form is shown. This rule is independent of whether a slug collision was detected — a collision only ever adds the resume/rename/abort choice (step 1), it never changes whether the priority/complexity form appears.

**Process:**

1. **Derive the feature slug** per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`:
   - `<feat-slug>` = kebab-case of the feature name (≤ 60 chars); `--slug <value>` overrides (validate charset `[a-z0-9-]`, length ≤ 60)
   - **Creation-time collision policy**: check the derived slug against `git ls-tree <metadata_branch> .sparkle/roadmap/`, the `chore/sparkle-admin` tip (pending features), and in-flight branches from discovery — on conflict offer (a) resume/reuse the existing entry, (b) a different slug with suggestions, (c) abort. **Under `--yes`** (non-interactive), do not auto-pick — abort with `slug '<x>' already exists — pass --slug <new> to create under a different identifier` so scripted runs never silently reuse or mutate the wrong entry.
   - No numeric FEAT ID is generated — the slug *is* the identifier

2. **Gather information**:
   - If description not provided inline: prompt for it (under `--yes`, an empty description is allowed — proceed with a placeholder the user can edit later).
   - **Priority**: if `--priority` was passed, use it. Else if `--yes`, default to `medium`. Else prompt (high/medium/low).

3. **Evaluate Complexity** (skip the interactive confirmation if `--level` or `--yes` was passed — see the Prompting rule above):
   - If `--level <n>` passed: use it directly, record `Complexity rationale: set via --level flag`, and **do not** show the assessment/confirmation prompt.
   - Otherwise run the decision tree below. If `--yes` (without `--level`): accept the evaluated level without the confirmation prompt. If neither flag: show the assessment and confirm/adjust interactively.
   ```
   Read: ${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md
   ```

   Apply the complexity decision tree to the feature description:

   - **Q1:** Is this a bug fix, typo, or simple config change?
     - YES → **Level 1** (Note: Consider using `/sparkle:task` instead)
     - NO → Continue

   - **Q2:** Single file / 2-3 files max AND obvious solution?
     - YES → **Level 1**
     - NO → Continue

   - **Q3:** Simple enhancement with clear requirements AND no design decisions?
     - YES → **Level 2**
     - NO → Continue

   - **Q4:** Requires design decisions AND affects multiple components (not system-wide)?
     - YES → **Level 3**
     - NO → Continue

   - **Q5:** System-wide impact OR phased implementation OR multiple creative phases?
     - YES → **Level 4**

   **Display complexity assessment:**
   ```
   COMPLEXITY ASSESSMENT: Level [1-4]

   Reasoning: [Brief explanation based on decision tree questions]

   This feature will require:
   - Level 1: /sparkle:task → /sparkle:build
   - Level 2: /sparkle:plan → /sparkle:build
   - Level 3: /sparkle:plan → /sparkle:design → /sparkle:build
   - Level 4: /sparkle:plan → /sparkle:design → /sparkle:build → /sparkle:ship

   Is this complexity level correct? (yes/adjust)
   ```
   (Skip this confirmation entirely when `--level` or `--yes` was passed.)

   **If user wants to adjust:**
   - Allow override with justification
   - Record the override reason

4. **Write the per-feature file** `.sparkle/roadmap/<feat-slug>.md` and add `<feat-slug>` to the `features:` list in `.sparkle/roadmap/versions/next.md` (create the version file with `status: planning` if missing) — via the **Admin Write Path** (one commit, e.g. `roadmap(feature): create <feat-slug>`, push, rolling PR updated)

**Examples:**
```
/sparkle:roadmap feature create Newsletter Distribution System
```
Creates `newsletter-distribution-system`, prompts for description, evaluates complexity.

```
/sparkle:roadmap feature create Newsletter System Automated email distribution for subscriber lists with scheduling
```
Creates "Newsletter System" (`newsletter-system`) with description "Automated email distribution for subscriber lists with scheduling".

**Creates** `.sparkle/roadmap/newsletter-distribution.md`:
```markdown
---
version: next
status: planned
priority: medium
complexity: 3
linked_tasks: []
created: 2026-01-21
---

# Newsletter Distribution System

[user-provided or generated description]

**Complexity rationale**: [decision-tree reasoning; override reason if adjusted]
```

**Display after completion:**
```
FEATURE CREATED: newsletter-distribution
Version: next | Priority: medium | Complexity: Level 3
Commit: roadmap(feature): create newsletter-distribution (chore/sparkle-admin)
Admin PR: <URL — opened or extended>

Next likely: /sparkle:plan newsletter-distribution
```

**Level 1 Feature Warning:**

If complexity evaluates to Level 1:
```
NOTE: This feature evaluated as Level 1 (Quick Task).

Level 1 tasks typically don't need roadmap tracking. Consider:
1. Use /sparkle:task instead for quick execution
2. Continue creating feature if you want roadmap tracking anyway

What would you like to do? (task/continue)
```

#### Update Feature
```
/sparkle:roadmap feature update [feat-slug] [description?]
```

**Arguments:**
- `feat-slug` - Feature slug (required, e.g., `newsletter-distribution`)
- `description` - New description (optional, all text after the slug)

Read the current feature file from the `chore/sparkle-admin` tip (fall back to `<metadata_branch>`).

**If description provided inline:**
- Update description directly
- Optionally re-evaluate complexity if description significantly changed

**If no description provided:**
- Prompt to update: Description, Priority, Status (manual override), **Complexity** (with re-evaluation option), Notes

**Cannot change**: Version (use `move`), Slug (immutable — see slug-rules.md)

**Complexity Update Option:**
```
Current Complexity: Level [X]

Would you like to:
1. Keep current complexity
2. Re-evaluate based on current understanding
3. Manually set complexity level

[If re-evaluate selected, run decision tree again]
```

Write via the **Admin Write Path** (one commit, e.g. `roadmap(feature): update <feat-slug>`).

**Examples:**
```
/sparkle:roadmap feature update newsletter-distribution
```
Opens interactive prompt to update any field.

```
/sparkle:roadmap feature update newsletter-distribution Revised email system with template support
```
Directly updates description to "Revised email system with template support".

**Display ends with:**
```
Next likely: /sparkle:plan <feat-slug>   (or /sparkle:roadmap view)
```

#### Move Feature to Version
```
/sparkle:roadmap feature move [feat-slug] [version]
```

**Validation** (statuses read from the version files' frontmatter via `git show`):
1. Check source version is not `released` (cannot remove from released)
2. Check target version is not `released` (cannot add to released)
3. If target is `active`, warn that feature list should be frozen

**Edits** (one admin commit, e.g. `roadmap(feature): move <feat-slug> to <version>`):
- Feature file: `version:` frontmatter → target version
- Source version file: remove `<feat-slug>` from `features:` list
- Target version file: add `<feat-slug>` to `features:` list

**Example:**
```
/sparkle:roadmap feature move payment-integration v1.1.0
```

**Error cases:**
- `ERROR: Cannot move feature from released version v1.0.0 [LOCKED]`
- `ERROR: Cannot add feature to released version v1.0.0 [LOCKED]`
- `WARNING: Version v1.1.0 is active. Adding features may impact timeline. Proceed? (y/n)`

**Display ends with:**
```
Next likely: /sparkle:roadmap view <version>
```

#### Link Task to Feature
```
/sparkle:roadmap feature link [feat-slug] [task-slug]
```

**EXCEPTION to the Admin Write Path**: this is a multi-write operation that touches the task file, so it **rides on the active `feature/<task-slug>` branch** — no PR is opened (the edits land on `metadata_branch` via the task's eventual `/sparkle:ship` PR). See branch-routing.md routing table (spec §4.1).

1. Verify feature exists (`chore/sparkle-admin` tip or `<metadata_branch>`) and is not in a released version
2. Verify task exists: in-flight via discovery (`git show feature/<task-slug>:.sparkle/tasks/<task-slug>.md`) or completed on `<metadata_branch>`. Linking requires an active feature branch — if the task has none, STOP and suggest `/sparkle:plan <task-slug>` first.
3. Switch to the active `feature/<task-slug>` branch (or its worktree, per `git worktree list`). From here the files below may be edited directly in this checkout (the invariant-6 exception).
4. Copy `.sparkle/roadmap/<feat-slug>.md` from the metadata branch into the checkout (`git show > file`) if not already present; add `<task-slug>` to its `linked_tasks` frontmatter
5. Update `.sparkle/tasks/<task-slug>.md`: set `feature: <feat-slug>` frontmatter and add header fields:
   ```markdown
   **Roadmap**: <feat-slug>
   **Branch**: feature/<task-slug>
   ```
6. **Copy feature's complexity to task** if the task doesn't have one:
   ```markdown
   **Complexity**: Level [X] (inherited from <feat-slug>)
   ```
7. Update feature status if needed (same commit):
   - If task is in progress: feature becomes `in_progress`
   - If all linked tasks complete: feature becomes `complete`
8. Commit on the feature branch (e.g. `roadmap(link): <feat-slug> ← <task-slug>`), push. **No PR** — n/a, rides along.

**Example:**
```
/sparkle:roadmap feature link newsletter-distribution distribution-system
```

Updates (all on `feature/distribution-system`):
- `.sparkle/roadmap/newsletter-distribution.md`: `linked_tasks` gains `distribution-system`
- `.sparkle/tasks/distribution-system.md`: roadmap link + branch header, inherits complexity

There is no registry file to update — the link is visible to everyone via the feature branch tip (discovery) and, post-archive, the metadata branch.

**Display ends with:**
```
Next likely: /sparkle:build <task-slug>
```

#### Unlink Task from Feature
```
/sparkle:roadmap feature unlink [feat-slug] [task-slug]
```

Mirror of `link`. Routing follows the task's state:
- **Task in-flight**: ride the active `feature/<task-slug>` branch (same mechanics as link, no PR)
- **Task already merged to `<metadata_branch>`**: both edits go through the **Admin Write Path** (one commit on `chore/sparkle-admin`)

1. Remove `<task-slug>` from the feature file's `linked_tasks` frontmatter
2. Remove the `feature:` frontmatter and `**Roadmap**` header from `.sparkle/tasks/<task-slug>.md`
3. Remove `**Branch**` from the task header (reset to task-based branch)
4. Recalculate feature status

**Display ends with:**
```
Next likely: /sparkle:roadmap view
```

---

### Version Operations

#### Create Version
```
/sparkle:roadmap version create [name]
```

**Version naming**: Semantic versioning recommended (v1.0.0, v1.1.0, v2.0.0). The version slug is the version name (e.g., `v1.0.0` → `.sparkle/roadmap/versions/v1.0.0.md`; the planning backlog is `versions/next.md`).

1. Validate version name format
2. Verify no version file with this slug exists (`git ls-tree` on the admin tip / metadata branch)
3. Write `.sparkle/roadmap/versions/<version-slug>.md` with `planning` status — via the **Admin Write Path** (one commit, e.g. `roadmap(version): create <version>`)

**Example:**
```
/sparkle:roadmap version create v1.0.0
```

Creates `.sparkle/roadmap/versions/v1.0.0.md`:
```markdown
---
status: planning
target_date:
release_date:
features: []
---

# v1.0.0

[user-provided description]
```

**Display ends with:**
```
Next likely: /sparkle:roadmap feature move <feat-slug> <version>
```

#### Activate Version
```
/sparkle:roadmap version activate [name]
```

**Transitions version from `planning` to `active`:**

1. Verify the version file exists and frontmatter shows `status: planning` (read via `git show`)
2. Prompt for target date (required)
3. Update frontmatter: `status: active`, `target_date: <date>` — via the **Admin Write Path** (one commit, e.g. `roadmap(version): activate <version>`)
4. Freeze feature list (warn that additions require explicit override)

Summary statistics are computed at `view` time — there is no stored Summary section to maintain.

**What "active" means:**
- Target date is committed
- Feature list is frozen (changes require explicit confirmation)
- Features in this version should be actively worked on

**Example:**
```
/sparkle:roadmap version activate v1.0.0
```

**Display ends with:**
```
Next likely: /sparkle:plan <feat-slug>   (first planned feature in <version>)
```

#### Release Version
```
/sparkle:roadmap version release [name]
```

**Transitions version from `active` to `released`:**

1. Verify the version file exists and frontmatter shows `status: active`
2. Set `release_date:` to today
3. Update `status: released` (display as `released [LOCKED]`)
4. **Lock version permanently** - no feature modifications allowed
5. Write via the **Admin Write Path** (one commit, e.g. `roadmap(version): release <version>`)

**What "released" means:**
- Version is deployed/shipped
- Features cannot be added, removed, or moved
- Historical record preserved

**Example:**
```
/sparkle:roadmap version release v1.0.0
```

Result (`.sparkle/roadmap/versions/v1.0.0.md`):
```markdown
---
status: released
target_date: 2026-01-15
release_date: 2026-01-21
features:
  - newsletter-distribution
---
```

Displayed as:
```
v1.0.0 (Released) [LOCKED]
  - newsletter-distribution (complete) [Level 3]

Next likely: /sparkle:roadmap version create <next-version>
```

---

## Locking Enforcement

### Released Version Rules

When a version file's frontmatter has `status: released`:

**BLOCKED Operations:**
- `feature move [any] [released-version]` - Cannot add features
- `feature move [feat-in-released] [any]` - Cannot remove features
- `feature create` in released version - N/A (features always create in `next`)
- Editing feature metadata within released version

**ALLOWED Operations:**
- `view` - Always allowed
- Update version notes/description
- Add links to release artifacts (release notes, changelog URLs)

### Error Messages

```
ERROR: Version v1.0.0 is released and LOCKED.
       Released versions cannot have features added or removed.

       To ship additional features, create them in a new version.
```

---

## Progress Calculation

Computed at `view` time from the per-entity files — never stored:

### Feature Progress
```
feature_progress = (completed_linked_tasks / total_linked_tasks) * 100
```
Linked-task status: COMPLETE if `git show <metadata_branch>:.sparkle/tasks/<task-slug>.md` shows status COMPLETE; otherwise the in-flight phase from the discovery index (`feature/<task-slug>` branch tip).

### Version Progress
```
version_progress = (complete_features / total_features) * 100
```

### Auto-Status Updates

**Feature status auto-updates based on linked tasks** (written by the operation that observes the change — `link` on the feature branch, `/sparkle:ship` via its PR):
- `planned` → `in_progress`: When first linked task starts
- `in_progress` → `complete`: When all linked tasks are complete

**Version status is manual** (controlled via `activate` and `release` commands)

---

## Integration with Other Commands

### `/sparkle:ignite` Integration
- Creates the `.sparkle/roadmap/` and `.sparkle/roadmap/versions/` directories (no monolithic roadmap file)
- Displays next steps including `/sparkle:roadmap` options
- Does NOT create tasks (that's `/sparkle:task`'s job)

### `/sparkle:task` Integration
- For Level 1 tasks that don't need roadmap tracking
- If complexity evaluates higher, redirects to `/sparkle:roadmap feature create`

### `/sparkle:plan` Integration (Mandatory for Level 2-4)
`/sparkle:plan <feat-slug>` reads the feature file via `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` (falling back to the `chore/sparkle-admin` tip for features pending merge), auto-provisions the task, and performs the link edit on its own `feature/<task-slug>` branch.

Tasks inherit complexity from their linked feature.

### `/sparkle:build` Integration
The task's branch is `feature/<task-slug>` (created at plan time); worktrees live under `worktree_root` from sparkle-config.

Complexity level from the feature informs:
- Number of phases (Level 3-4 typically have multiple)
- Required creative phases (Level 3-4)
- Documentation requirements (Level 4 mandatory archive)

### `/sparkle:ship` Integration
When archiving a task (all on the task's feature branch, landing via its PR):
1. Update feature's linked task status
2. Recalculate feature progress
3. Auto-complete feature if all tasks done

---

## Roadmap File Structure

The roadmap is per-entity files on the metadata branch — listing is `git ls-tree <metadata_branch> .sparkle/roadmap/`:

```
.sparkle/roadmap/
├── <feat-slug>.md              # one file per feature
├── <another-feat-slug>.md
└── versions/
    ├── next.md                 # planning backlog
    └── <version-slug>.md       # one file per version (v1.0.0.md, ...)
```

**Feature file** (`.sparkle/roadmap/<feat-slug>.md`):
```markdown
---
version: next | <version-slug>
status: proposed | planned | in_progress | complete
priority: high | medium | low
complexity: 1 | 2 | 3 | 4      # unset while status is proposed
linked_tasks: [<task-slug>, ...]
created: YYYY-MM-DD
---

# Feature Name

Description...

**Complexity rationale**: ...
```

**`proposed` is what `/sparkle:ship` writes, and no human has read it yet.** Steps 4C.5
(a futures-ledger threshold crossing) and 4C.6 (a structural observation promoted from a
reflection) both open items at this status, so it means *machine-suggested, unassessed* —
distinct from `planned`, which is a human saying yes. Such an item carries no `complexity`
because nothing has evaluated one; `/sparkle:roadmap feature update` evaluates it and moves
the item to `planned` when someone schedules it. Do not treat a `proposed` item as backlog
in `view` output without marking it as unassessed, and never let one satisfy a `feature link`
without that evaluation happening first.

**Version file** (`.sparkle/roadmap/versions/<version-slug>.md`):
```markdown
---
status: planning | active | released
target_date: YYYY-MM-DD    # set at activate
release_date: YYYY-MM-DD   # set at release
features:
  - <feat-slug>
---

# vX.X.X

Description...
```

---

## Quick Reference

| Operation | Command | Notes |
|-----------|---------|-------|
| View all | `/sparkle:roadmap` | Aggregates per-entity files at read time |
| View version | `/sparkle:roadmap view v1.0.0` | Shows specific version |
| Create feature | `/sparkle:roadmap feature create [name] [desc?]` | Derives `<feat-slug>`, evaluates complexity, creates in `next` |
| Update feature | `/sparkle:roadmap feature update newsletter-distribution [desc?]` | Edit metadata, can re-evaluate complexity |
| Move feature | `/sparkle:roadmap feature move payment-integration v1.1.0` | Validates locking |
| Link task | `/sparkle:roadmap feature link newsletter-distribution distribution-system` | Rides the active feature branch (no PR); task inherits feature complexity |
| Unlink task | `/sparkle:roadmap feature unlink newsletter-distribution distribution-system` | Feature branch if in-flight, admin path otherwise |
| Create version | `/sparkle:roadmap version create v1.0.0` | Creates in planning |
| Activate version | `/sparkle:roadmap version activate v1.0.0` | Freezes features |
| Release version | `/sparkle:roadmap version release v1.0.0` | Locks permanently |

All rows except `view` and `feature link`/`unlink`-of-in-flight write one commit on `chore/sparkle-admin` and update the rolling admin PR.

---

## Edge Cases

- **Existing tasks without roadmap**: Continue working normally
- **Level 1 tasks**: Can use `/sparkle:task` without roadmap, or create feature if tracking desired
- **Missing `.sparkle/roadmap/` directory**: Created by the first `feature create` / `version create` (on the admin branch)
- **Features without complexity**: Will prompt for complexity evaluation on first access

---

## Complexity Reference

| Level | Description | Typical Workflow |
|-------|-------------|------------------|
| Level 1 | Quick task, bug fix | `/sparkle:task` → `/sparkle:build` |
| Level 2 | Simple enhancement | `/sparkle:plan` → `/sparkle:build` |
| Level 3 | Intermediate feature | `/sparkle:plan` → `/sparkle:design` → `/sparkle:build` |
| Level 4 | Enterprise/architectural | `/sparkle:plan` → `/sparkle:design` → `/sparkle:build` → `/sparkle:ship` |

For detailed complexity decision tree, see: `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md`