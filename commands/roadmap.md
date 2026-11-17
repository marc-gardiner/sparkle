---
description: Track what you're building and when — features, versions, releases
argument-hint: [subcommand] [args...] [--slug <feat-slug>] [--yes]
---

# ROADMAP - Product Roadmap Management

Manage the product roadmap: features, the graph of tasks Scout splits each one into, versions, and releases.

This is the **admin-operations hub**: every mutating roadmap operation lands as one commit on the long-lived rolling `sparkle/admin` branch and reaches `metadata_branch` via the single rolling admin PR (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — Rolling `sparkle/admin` PR).

---

## Entry

Flags: --slug <feat-slug>, --priority high|medium|low, --yes

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** Roadmap
manages features and versions rather than work items, so slug resolution, the
branch sync and the checkout do not apply. Deltas:

- **Classify the subcommand first.** If `$ARGUMENTS` is empty, skip the preflight
  entirely — Check Arguments displays usage and stops.
- `view` is read-only: discovery fetches in the background behind a
  "syncing…" indicator, and the clean-tree check does not apply (it writes
  nothing). Every mutating subcommand
  (`feature create/scout/update/move`, `version create/activate/release`)
  runs both for real.

---

## Check Arguments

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
                                   Create new feature in 'next' backlog; Scout
                                   splits it into a graph of tasks for approval
                                   (--slug <feat-slug> overrides the derived slug)
  /sparkle:roadmap feature scout [feat-slug]
                                   Re-run Scout on an existing feature
  /sparkle:roadmap feature update [feat-slug] [description?]
                                   Update feature metadata
  /sparkle:roadmap feature move [feat-slug] [ver]  Move feature to different version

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

All mutating operations land on the rolling sparkle/admin branch and
its single admin PR.
```

### If Arguments Provided

Continue to the appropriate operation section below based on the command structure.

---

## When to Use

Use `/sparkle:roadmap` to:
- View the roadmap or specific versions
- Create, update, and move features — creating one runs Scout, which splits it into tasks
- Re-scout a feature whose graph is out of date
- Create versions and manage version lifecycle (activate, release)

## Sparkle Integration

There is no monolithic roadmap file and no task registry file. The roadmap is **per-entity files** read from the metadata branch; the task registry **is** `git ls-tree <metadata_branch> .sparkle/tasks/` plus in-flight branch tips from discovery.

**Reads (via `git show` / `git ls-tree` — never the local working tree: reads come from branches):**
- `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/` - Feature listing (the `versions/` subdirectory holds version files)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` - Feature details (frontmatter: `version`, `status`, `priority`, and Scout's `tasks:` graph)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/versions/<version-slug>.md` - Version status + feature slug list
- `scripts/scout-ready.sh --ref <metadata_branch>` - which of a feature's tasks are done, in progress (by whom, at which step), ready or blocked
- `.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, plugin version (config bootstrap)
- `${CLAUDE_PLUGIN_ROOT}/context/scout.md` - Scout: splitting a feature into a graph of tasks

**Read order for roadmap entities (mutating ops):** read from the `sparkle/admin` tip when that branch exists — it is `metadata_branch` plus any not-yet-merged admin commits — otherwise from `<metadata_branch>`. `view` reads both and marks admin-only entries *(pending merge)*.

**Updates (one commit per operation on `sparkle/admin`, pushed; the rolling admin PR to `metadata_branch` is opened or extended — see Admin Write Path below):**
- `.sparkle/roadmap/<feat-slug>.md` - Created/updated feature files
- `.sparkle/roadmap/versions/<version-slug>.md` - Created/updated version files (feature slug lists, status transitions)

There is no link operation. A feature's tasks are the entries in its `tasks:` graph, which Scout
writes and a human approves; a task's file names its feature in `feature:` when it starts.

---

## Identifier Resolution

Features are identified by `<feat-slug>` (kebab-case, derived from the feature name per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`). Tasks are identified by `<task-slug>`. **There are no numeric IDs** — the slug is the identifier everywhere.

---

## Admin Write Path (rolling `sparkle/admin` PR)

Every mutating operation in this command writes through this sequence, per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` §Rolling `sparkle/admin` PR and §Sparkle's Own Branches and Worktrees:

```
1. Freshness check (from discovery): if the previous sparkle/admin PR
   was merged or closed, reset sparkle/admin to the new
   origin/<metadata_branch> HEAD and open a fresh PR before writing.
2. Sparkle-branch ops skip worktrees — stash-around-checkout in the primary checkout:
   stash (only if dirty with NON-Sparkle changes; dirty Sparkle state
   already halted at the Clean-Tree Gate), checkout sparkle/admin
   (create off origin/<metadata_branch> if missing).
3. Make this operation's edits.
4. ONE commit per admin operation, clear conventional message — e.g.
   roadmap(feature): create newsletter-distribution
   roadmap(feature): move payment-integration to v1.1.0
   roadmap(version): release v1.0.0
5. Append-only: do not rebase or force-push sparkle/admin, so commits already on the open PR are not dropped.
6. Push to origin with `git push -u origin sparkle/admin`, so the branch tracks its own origin copy.
7. If no PR from sparkle/admin to <metadata_branch> is open: create it
   via gh. If one is open: the push extends it.
   (PR CLI missing/unauthed: halt here and leave the branch pushed. Show `The PR was not
   opened because gh is missing or not signed in. [gh unavailable]`, the branch URL, and
   `Fix: gh auth login, then run the same /sparkle:roadmap command again` — never fall back
   to a direct commit.)
8. Update the PR's body and title: add this operation to the running "## Changes" list
   (e.g., "- Created roadmap feature: newsletter-distribution"), and say in Intent and in the
   title when the PR now carries a feature's design or success criteria.
9. Return to the previous branch (pop the stash if one was made).
```

The rolling PR is *expected* to stay open and accumulate commits; review-and-merge happens on the team's rhythm.

PR title, body, labels, and the mutating-change callout follow `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` — title per `context/pr-conventions.md § Titles` (the project's own commit style, with a scope from `scripts/pr-title-scopes.sh` or none), body per `context/pr-conventions.md § The rolling admin PR` (`Intent`, `Story`, `## Changes`, `Verification`, checked by `scripts/pr-body-guard.sh <body-file> origin/<metadata_branch>` before it is published), label `sparkle:admin`; feature moves and other mutating operations get the `REVIEW: mutating change` callout, feature/version creation is `additive`.

---

## Glossary Loader (skippable when there is no glossary)

Run `${CLAUDE_PLUGIN_ROOT}/context/glossary-loader.md` before any roadmap edit, so feature names, persona references and action verbs use the
canonical terms. For this command:

- **Scope**: system-wide (roadmap entries touch global vocabulary).
- **Inject into**: every roadmap-edit prompt or, when the command edits the roadmap without a
  subagent, your own working context.
- **New terms**: the text the edit produced.

---

## Operations

### View Operations

#### View Full Roadmap
```
/sparkle:roadmap view
```

A bare `/sparkle:roadmap` prints the usage summary and stops (Check Arguments).

`view` aggregates the per-entity files at read time — there is no stored summary to keep in sync:

1. **List entities**: `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/` (feature files) and `git ls-tree --name-only <metadata_branch> .sparkle/roadmap/versions/` (version files)
2. **Read frontmatter** of each version file and each feature file via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/...`
3. **Pending admin changes**: run the same listing against the `sparkle/admin` tip; entries present there but not on `<metadata_branch>` display with *(pending merge — sparkle/admin)*
4. **Task status**: `scripts/scout-ready.sh --ref <metadata_branch>` on each feature file (done / in-progress / ready / blocked; an in-progress row also carries its branch, owner and step, a done row its models and tokens used)
5. **Compute summary statistics** (total features, versions by status, progress percentages) from what was read

Displays:
- Summary statistics (total features, versions by status)
- All versions with their features
- All features with their status and their tasks (done / ready / blocked, the command that starts it)
- Features at `status: proposed` marked *(proposed — unassessed)* and counted
  separately from the backlog. `/sparkle:close` opened them (a threshold crossing or a
  promoted structural observation) and no one has scouted one yet, so they have no
  tasks to display; showing them as ordinary backlog would present a machine
  suggestion as an accepted plan.

End the display with:
```
Next likely: the first ready task of the top planned feature in the active/next version —
             /sparkle:build <task-slug> (it drops spec) or /sparkle:spec <task-slug> (it keeps spec)
             — or /sparkle:roadmap feature create [name] if the backlog is empty
```

**Never name a `proposed` feature in that breadcrumb** — it is the top *planned* feature, and
a proposed item has not been assessed. When the backlog is empty but proposed items exist,
point at them instead: `— or /sparkle:roadmap feature scout <feat-slug>` to split one.

#### View Specific Version
```
/sparkle:roadmap view [version]
```

Examples:
- `/sparkle:roadmap view next` - Show planning backlog
- `/sparkle:roadmap view v1.0.0` - Show specific version

Read `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/versions/<version-slug>.md`, then each listed feature's file. Same *(pending merge)* marking and `Next likely:` breadcrumb as the full view.

Then print the version's release rollup beneath it — one table of how its closed tasks fared on each quality dimension, read from the metadata branch, nothing stored:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/release-rollup.sh --ref <metadata_branch> <version-slug>
```

Show its output as it is printed. Exit 1 is a task file whose evidence lines fail their check: print the `FAIL` lines and skip the table. `version release` ends with the same table (its last display line), so the human sees what the version shipped with; it is a report and never blocks the release.

---

### Feature Operations

#### Create Feature
```
/sparkle:roadmap feature create [name] [description?] [--slug <feat-slug>] [--priority high|medium|low] [--yes]
```

**Arguments:**
- `name` - Feature name (required, first 1-4 words)
- `description` - Feature description (optional, remaining text after name)

**Flags (make creation deterministic / scriptable):**
- `--slug <feat-slug>` - override the derived slug (charset `[a-z0-9-]`, length ≤ 60)
- `--priority <high|medium|low>` - set priority explicitly; skips the priority prompt
- `--yes` - non-interactive: accept the inferred defaults (`priority: medium`, derived slug) without prompting. It does **not** skip Scout's approval: a graph is never approved by a flag.

**Parsing rule:** If more than 4 words provided, first 4 words = name, rest = description. Otherwise, entire input = name. Flags are stripped from the input before name/description parsing.

**Process:**

1. **Derive the feature slug** per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`:
   - `<feat-slug>` = kebab-case of the feature name (≤ 60 chars); `--slug <value>` overrides (validate charset `[a-z0-9-]`, length ≤ 60)
   - **Creation-time collision policy**: check the derived slug against `git ls-tree <metadata_branch> .sparkle/roadmap/`, the `sparkle/admin` tip (pending features), and in-flight branches from discovery — on conflict offer (a) resume/reuse the existing entry, (b) a different slug with suggestions, (c) abort. **Under `--yes`** (non-interactive), do not auto-pick — abort with `slug '<x>' already exists — pass --slug <new> to create under a different identifier` so scripted runs never silently reuse or mutate the wrong entry.
   - No numeric FEAT ID is generated — the slug *is* the identifier

2. **Gather information**:
   - If description not provided inline: prompt for it (under `--yes`, an empty description is allowed — proceed with a placeholder the user can edit later).
   - **Priority**: if `--priority` was passed, use it. Else if `--yes`, default to `medium`. Else prompt (high/medium/low).

3. **Run Scout** per `context/scout.md § The steps`, with the description as its input. A feature made here has no `success_criteria:` list, so every task carries `covers: []`; if the file already has a list (a re-scout of a specced feature), Scout covers it. Scout writes the `tasks:` graph into the feature file, gates it, shows it for approval (a one-task graph that drops no quality step is saved without a question, scout.md S5), and commits the feature file and its line in `.sparkle/roadmap/versions/next.md` (created with `status: planning` if missing) through the **Admin Write Path** — one commit, `roadmap(<feat-slug>): Scout graph — <n> task(s)`.

**Examples:**
```
/sparkle:roadmap feature create Newsletter Distribution System
```
Creates `newsletter-distribution-system`, prompts for description, runs Scout.

```
/sparkle:roadmap feature create Newsletter System Automated email distribution for subscriber lists with scheduling
```
Creates "Newsletter System" (`newsletter-system`) with description "Automated email distribution for subscriber lists with scheduling".

**Creates** `.sparkle/roadmap/newsletter-distribution.md` — the graph shape is in `context/scout.md` § The graph file:
```markdown
---
version: next
status: planned
priority: medium
created: 2026-01-21
tasks:
  - slug: subscriber-list-import
    goal: An editor can import a subscriber list from CSV
    covers: []
    blocked_by: []
    steps: [...]
    dropped: []
    ...
---

# Newsletter Distribution System

[user-provided or generated description]
```

**Display after completion:**
```
FEATURE CREATED: newsletter-distribution
Version: next | Priority: medium | Tasks: 3 (next: subscriber-list-import)
Commit: roadmap(newsletter-distribution): Scout graph — 3 task(s) (sparkle/admin)
Admin PR: <URL — opened or extended>

Next likely: /sparkle:spec subscriber-list-import
```

A one-task graph is fine — Scout does not refuse small work, and a one-file fix tracked on the
roadmap is still one task.

#### Re-scout a Feature
```
/sparkle:roadmap feature scout [feat-slug]
```

Runs Scout again on an existing feature: its description changed, a task turned out bigger than
measured, or it is a `proposed` item nobody has split yet. Tasks that are already `done`
(`scripts/scout-ready.sh`) stay exactly as they are; everything else may be re-split. The new
graph goes through the same gate and the same human approval, then one Admin Write Path commit.

#### Update Feature
```
/sparkle:roadmap feature update [feat-slug] [description?]
```

**Arguments:**
- `feat-slug` - Feature slug (required, e.g., `newsletter-distribution`)
- `description` - New description (optional, all text after the slug)

Read the current feature file from the `sparkle/admin` tip (fall back to `<metadata_branch>`).

**If description provided inline:**
- Update description directly
- If the change is more than wording, offer `feature scout` — the graph was split from the old description

**If no description provided:**
- Prompt to update: Description, Priority, Status (manual override), Notes

**Cannot change**: Version (use `move`), Slug (immutable — see slug-rules.md), the `tasks:` graph (use `feature scout`, which re-gates it)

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
Next likely: /sparkle:roadmap feature scout <feat-slug>   (or /sparkle:roadmap view)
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
- Source released: `v1.0.0 is released, so a feature cannot leave it. [LOCKED]`, then `Fix: /sparkle:roadmap feature create <name>` (new work starts in the next version)
- Target released: `v1.0.0 is released, so a feature cannot join it. [LOCKED]`, then `Fix: /sparkle:roadmap feature move <feat-slug> <an unreleased version>`
- `WARNING: Version v1.1.0 is active. Adding features may impact timeline. Proceed? (y/n)`

**Display ends with:**
```
Next likely: /sparkle:roadmap view <version>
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
Next likely: the first ready task of the first planned feature in <version> —
             /sparkle:build <task-slug> (it drops spec) or /sparkle:spec <task-slug> (it keeps spec)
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
  - newsletter-distribution (complete) [3 tasks]

Next likely: /sparkle:roadmap version create <next-version>
```

After the display, run the version's rollup as `view` does (`scripts/release-rollup.sh --ref <metadata_branch> <version-slug>`) and print it. It is a report: whatever it shows, the release stands.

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
Version v1.0.0 is released, and a released version cannot have features added or removed. [LOCKED]
Fix: /sparkle:roadmap version create <name>, then add the feature there
```

---

## Progress Calculation

Computed at `view` time from the per-entity files — never stored:

### Feature Progress
```
feature_progress = (done_tasks / total_tasks) * 100
```
Task states come from `scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md`:
`done` when the task's close-out document is on the metadata branch; `in-progress` when its
`<type>/<slug>` branch exists, with that branch's owner and the step it is at;
otherwise `ready` or `blocked`. A `done` row also carries the models and tokens its close-out
recorded (`scripts/closeout-usage.sh`), which is how a feature's cost is read back.

### Version Progress
```
version_progress = (complete_features / total_features) * 100
```

### Auto-Status Updates

**Feature status auto-updates based on its tasks** (written by `/sparkle:close` via its PR, the operation that observes the change):
- `planned` → `in_progress`: When the first task lands
- `in_progress` → `complete`: When every task in the graph is done

**Version status is manual** (controlled via `activate` and `release` commands)

---

## Integration with Other Commands

### `/sparkle:ignite` Integration
- Creates the `.sparkle/roadmap/` and `.sparkle/roadmap/versions/` directories (no monolithic roadmap file)
- Displays next steps including `/sparkle:roadmap` options
- Does NOT create tasks (that's `/sparkle:build`'s job)

### `/sparkle:build` Integration
- `/sparkle:build "<request>"` runs Scout too, and writes its graph to a feature file the same way
- `/sparkle:build <task-slug>` starts a task that drops `spec` from a graph

### `/sparkle:spec` Integration
`/sparkle:spec` with an idea writes the feature spec, whose `success_criteria:` list sits in the feature file's frontmatter, then runs Scout. `/sparkle:spec <task-slug>` starts a task that keeps `spec` from a graph: it reads the task's entry from the feature file via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (falling back to the `sparkle/admin` tip for graphs pending merge) and writes the task file on the task's own `<type>/<task-slug>` branch.

### `/sparkle:build` Integration
The task's branch is `<type>/<task-slug>` (created at plan time); worktrees live under the root `scripts/worktree-root.sh` gives. Each task is one phase, sized by Scout to fit one session.

### `/sparkle:close` Integration
When a task lands, its close-out document is what marks it `done` in the graph. Close sets the feature's `status` from `scripts/scout-ready.sh`: `complete` when every task is done.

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
created: YYYY-MM-DD
success_criteria:               # optional; written by the feature spec (SC-1, SC-2, ...)
  - SC-1: <text>
tasks:                          # Scout's graph; absent while status is proposed
  - slug: <task-slug>
    ...                         # every field in taxonomy://SCOUT_TASK_FIELDS
---

# Feature Name

Description...
```

**`proposed` is what `/sparkle:close` writes, and no human has read it yet.** Two of its writes
(a futures-ledger threshold crossing and a structural observation promoted from a
reflection) both open items at this status, so it means *machine-suggested, unassessed* —
distinct from `planned`, which is a human saying yes. Such an item carries no `tasks:` graph
because nobody has scouted it; `/sparkle:roadmap feature scout` splits it and, once the human
approves the graph, moves the item to `planned`. Do not treat a `proposed` item as backlog in
`view` output without marking it as unassessed, and never start one of its tasks before it has
been scouted.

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

## Usage

```
/sparkle:roadmap view                                    # the whole roadmap
/sparkle:roadmap feature create Password Reset via Email # add a feature; Scout splits it into tasks
/sparkle:roadmap version release v1.0.0                  # lock a version once its features ship
```

## Quick Reference

| Operation | Command | Notes |
|-----------|---------|-------|
| View all | `/sparkle:roadmap view` | Aggregates per-entity files at read time |
| View version | `/sparkle:roadmap view v1.0.0` | Shows specific version |
| Create feature | `/sparkle:roadmap feature create [name] [desc?]` | Derives `<feat-slug>`, runs Scout, creates in `next` |
| Re-scout feature | `/sparkle:roadmap feature scout newsletter-distribution` | Re-splits the tasks that are not done; same gate and approval |
| Update feature | `/sparkle:roadmap feature update newsletter-distribution [desc?]` | Edit metadata; offers a re-scout for a real change |
| Move feature | `/sparkle:roadmap feature move payment-integration v1.1.0` | Validates locking |
| Create version | `/sparkle:roadmap version create v1.0.0` | Creates in planning |
| Activate version | `/sparkle:roadmap version activate v1.0.0` | Freezes features |
| Release version | `/sparkle:roadmap version release v1.0.0` | Locks permanently |

All rows except `view` write one commit on `sparkle/admin` and update the rolling admin PR.

---

## Edge Cases

- **Existing tasks without roadmap**: Continue working normally
- **A one-file fix**: `/sparkle:build "<request>"` scouts it into a one-task graph and does it in the same command
- **Missing `.sparkle/roadmap/` directory**: Created by the first `feature create` / `version create` (on the admin branch)
- **A feature with no `tasks:` graph** (created before Scout, or `proposed`): run `/sparkle:roadmap feature scout <feat-slug>`
