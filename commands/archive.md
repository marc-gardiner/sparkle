---
description: Archive completed task and create pull request
argument-hint: <slug> [--offline]
---

# ARCHIVE Command - Task/Phase Archiving

Creates comprehensive archive documentation, consolidates learnings into `agent-rules/_learned/`, marks the task COMPLETE, and **opens or extends the feature branch's PR to `pr_target`**. Archive is where in-flight work becomes a reviewable PR — nothing is ever merged directly into a protected branch.

**Dual-target routing (taxonomy split).** Archive writes touch both taxonomy buckets (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Memory File Taxonomy):
- **Work-Specific** (`tasks/<slug>.md` COMPLETE marker + the `creative/` / `reflection/` docs already on the branch): rides the active `feature/<slug>` branch → **feature PR to `pr_target`**, alongside the code.
- **Core State** (`archive/<slug>-*`, `_learned/**` consolidation, `roadmap/<feat>` status): flows to **`metadata_branch`**.

When `pr_target == metadata_branch` (collapsed — the default), both land on the single feature PR exactly as before. When they differ (a distinct `dev`), the Core State bookkeeping is routed to the rolling **`chore/sparkle-admin`** PR instead, so global truth reaches `metadata_branch` and the code reaches `dev` — **two PRs**.

---

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (<node-id> X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Discovery (mandatory)

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch). Hold the result for this command; pass it to sub-agents. `--offline` skips fetch with a `WARNING: cached refs only` banner.

**Clean-tree gate (invariant 7)**: After discovery, if `git status --porcelain -- .sparkle/` is non-empty in the current checkout or any worktree: HALT — `Uncommitted memory changes: <files>. Commit or stash before proceeding.`

---

## ⚠️ DATA SAFETY GUARANTEE

**This command includes mandatory safety checks to prevent data loss.**

Before any push, PR, or worktree operation:
1. **Step 5.0**: Comprehensive check for uncommitted changes, untracked files, and stashes
2. **Step 7**: Final verification before any worktree removal (local-merge mode only)

These checks are **BLOCKING GATES** - the archive will NOT proceed until all work is either:
- ✅ Committed to git (preserved forever)
- ✅ Explicitly discarded by user (with confirmation)

**The command will NEVER force-remove a worktree with uncommitted changes, and NEVER merges locally into a protected branch.**

---

**IMPORTANT**: This command supports TWO archiving modes:

## Mode A: Phase Archive (Optional - for complex phases)
Archives a single implementation phase (e.g., Phase 1: Foundation) when that phase is complete but the overall task continues.

**When to use:**
- After completing a major implementation phase
- Recommended for Level 3-4 complex phases
- Task has multiple implementation phases remaining

**Creates:**
- `.sparkle/archive/<slug>-phase[N]-archive.md` (committed to the active feature branch — no PR yet)

**Does NOT:**
- Mark task as COMPLETE
- Open or extend the PR

---

## Mode B: Task Archive (Mandatory for Level 4)
Archives the ENTIRE task after all implementation phases and reflection are complete.

**When to use:**
- After `/sparkle:reflect` completes (reflection document created)
- When ALL implementation phases are complete
- Ready to close out the task completely

**Creates:**
- `.sparkle/archive/<slug>-archive.md`

**Updates — routed by taxonomy bucket:**
- `.sparkle/tasks/<slug>.md` (Work-Specific) — Header status to COMPLETE, Execution State to IDLE → rides the feature branch → feature PR to `pr_target`
- `.sparkle/roadmap/<feat-slug>.md` (Core State) — Feature status update (if linked) → `metadata_branch` (via `chore/sparkle-admin` when split; rides the feature branch when collapsed)
- `.sparkle/agent-rules/_learned/*.md` (Core State) — Learning consolidation → `metadata_branch` (same routing)

**Then:** push the feature branch and **open or extend the PR to `pr_target`**; when split, also commit the Core State bookkeeping onto `chore/sparkle-admin` (Step 4E).

---

## Memory Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - Task details, Implementation Roadmap, git workspace info (post-rebase tip)
- `git show feature/<slug>:.sparkle/reflection/<slug>-reflection.md` - Reflection incl. Extractable Learnings (for task archive)
- `git show feature/<slug>:.sparkle/reflection/<slug>-phase[N]-reflection.md` - Phase reflection (for phase archive, if it exists)
- `git show feature/<slug>:.sparkle/creative/<slug>-*.md` - Creative phase documents (list via `git ls-tree feature/<slug> .sparkle/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline (the feature's base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, this equals `<metadata_branch>..feature/<slug>`)
- `git show <metadata_branch>:.sparkle/agent-rules/_learned/<file>.md` - Baseline learned rules for consolidation (list via `git ls-tree <metadata_branch> .sparkle/agent-rules/_learned/`) — plus any `_learned/` edits already on the feature branch tip
- `git show <metadata_branch>:.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`, `worktree_root`

**Creates (`archive/**` is Core State — written in the Core State target checkout per Step 4E: the feature branch when collapsed, else `chore/sparkle-admin`):**
- **Phase Archive**: `.sparkle/archive/<slug>-phase[N]-archive.md`
- **Task Archive**: `.sparkle/archive/<slug>-archive.md`

**Updates (Task Archive only — routed by taxonomy bucket, see Step 4E):**
- `.sparkle/tasks/<slug>.md` (Work-Specific) - Header status to COMPLETE, Execution State to IDLE → feature branch
- `.sparkle/roadmap/<feat-slug>.md` (Core State) - Feature status (if linked) → Core State target
- `.sparkle/agent-rules/_learned/*.md` (Core State) - Merged, retired, or promoted rules with enriched frontmatter (consolidation) → Core State target

**Branch routing (R5)**: Work-Specific writes ride the active `feature/<slug>` branch (`task/<slug>` for Level 1) → feature PR to `pr_target`; Core State writes route to `metadata_branch` (via `chore/sparkle-admin` when `pr_target != metadata_branch`, else they ride the feature branch). Follow the auto-branching sequence and § Memory File Taxonomy in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (invariant 5). No auto-merge under any condition.

**Removed in v2** (spec §2): the v1 task registry, narrative progress log, and learning log/metrics files no longer exist — there is nothing to write to them. Git history (`git log -- .sparkle/agent-rules/_learned/`) is the learning audit trail; rule effectiveness lives in each rule file's frontmatter; the task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`.

## Prerequisites

**For Phase Archive:**
- Implementation phase complete
- Optional: Phase reflection document

**For Task Archive:**
- ALL implementation phases complete
- `/sparkle:reflect` completed (reflection document created)
- Task-level reflection document exists at `.sparkle/reflection/<slug>-reflection.md` on the feature branch tip

## Progressive Context Loading

### Step A: Determine Complexity Level
Read the complexity level from `git show <task_branch>:.sparkle/tasks/<slug>.md`.

### Step B: Load Complexity-Specific Archive Rules

**Level 1-2 (Optional):**
```
Read: ${CLAUDE_PLUGIN_ROOT}/context/levels/level12-archive.md
```

**Level 3 (Recommended):**
```
Read: ${CLAUDE_PLUGIN_ROOT}/context/levels/level3-archive.md
```

**Level 4 (Mandatory):**
```
Read: ${CLAUDE_PLUGIN_ROOT}/context/levels/level4-archive.md
```

## Workflow

### Step 0: Resolve Task Reference (REQUIRED)

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty:
    STOP with: "Usage: /sparkle:archive <slug>

    Example: /sparkle:archive fix-auth-null-pointer

    In-flight tasks: see the discovery index above, or
    git ls-tree <metadata_branch> .sparkle/tasks/"

ELSE:
    SET slug = first word of $ARGUMENTS
    SET task_file = ".sparkle/tasks/<slug>.md"
    SET task_branch = the in-flight branch for <slug> from discovery
        (the active feature/<slug> branch; task/<slug> for Level 1 tasks)
    VERIFY the task file exists on the branch tip:
        git show <task_branch>:.sparkle/tasks/<slug>.md
        IF missing: STOP with "Task file not found on <task_branch>: [task_file].
        Create the task first with /sparkle:plan or /sparkle:task."
```

---

### Step 0.1: Sync-Before-Resume

Per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (Sync-Before-Resume):

```
1. Compare HEAD of <task_branch> to origin/<pr_target>
   (the feature branch's base ref — branch-routing.md § Base Ref by Bucket;
    collapsed, pr_target == metadata_branch)
2. If behind:
     - .sparkle/ has no conflicts → auto-rebase the feature branch, log it, continue
     - .sparkle/ has conflicts → HALT with rebase instructions
3. Re-read task state from the branch tip (post-rebase):
   git show <task_branch>:.sparkle/tasks/<slug>.md
```

Auto-rebase is local to the feature branch — it never writes to a protected branch. (Distinct from auto-merge, which is forbidden under all conditions.)

---

### Step 0.2: Determine Archive Mode

From the task state read in Step 0.1 (`git show <task_branch>:.sparkle/tasks/<slug>.md`):

1. **Check Implementation Roadmap** in `tasks/<slug>.md`
   - Are there multiple implementation phases?
   - How many phases are complete vs. remaining?

2. **Determine Mode:**

**IF** there are unchecked implementation phases remaining:
   ```
   → This is a PHASE ARCHIVE (Mode A)
   → Archive the recently completed phase
   → DO NOT mark task as complete; DO NOT open the PR
   ```

**ELSE IF** all implementation phases are complete AND reflection exists:
   ```
   → This is a TASK ARCHIVE (Mode B)
   → Archive the entire task
   → Mark task COMPLETE in tasks/<slug>.md (on the feature branch)
   → Open or extend the PR to pr_target
   ```

**ELSE**:
   ```
   -> ERROR: Cannot archive yet
   -> Either implementation incomplete or reflection missing
   -> Guidance: Run /sparkle:build for remaining phases, then /sparkle:reflect when all phases complete
   ```

---

### Step 0.3: Phase Gate (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:archive** section.

This is a **hard block**. For Task Archive (Mode B), verify the reflection document exists. If the check fails, STOP and display the error. Do not proceed.

Also execute any **Reference Integrity Checks** that apply when reading the task file.

---

### Mode A: Phase Archive Workflow

1. **Identify Phase**
   - Determine which phase number was just completed
   - Get phase name and scope from the task state read in Step 0.1

2. **Load Archive Context**
   - Get complexity level
   - Load `${CLAUDE_PLUGIN_ROOT}/context/levels/level3-archive.md` or `level4-archive.md`

3. **Create Phase Archive**
   - Follow archive template for the specific phase
   - Save as `.sparkle/archive/<slug>-phase[N]-archive.md` in the active feature-branch checkout
   - Document: phase goals, implementation, tests, lessons learned

4. **Commit to the Feature Branch**
   - Phase archives ride the active `feature/<slug>` branch like `/sparkle:build` commits — no PR yet
   - **DO NOT** mark task complete; **DO NOT** update task status to COMPLETE
   - (Phase-completion narrative lives in git history — there is no progress log to update)

5. **Report**
   ```
   Phase [N] Archived Successfully
   Archive: .sparkle/archive/<slug>-phase[N]-archive.md

   Next likely: /sparkle:build <slug> (continue with Phase [N+1])
   ```

---

### Mode B: Task Archive Workflow

1. **Verify Prerequisites**
   - Check all implementation phases complete
   - Check reflection document exists on the branch tip
   - If not complete, return error with guidance

2. **Load Archive Context**
   - Get complexity level
   - Load `${CLAUDE_PLUGIN_ROOT}/context/levels/level4-archive.md` (or level3)

3. **Create Task Archive**
   - Follow the level-specific archive template
   - Include ALL phases from Implementation Roadmap
   - Save as `.sparkle/archive/<slug>-archive.md` — **Core State**, written in the Core State target checkout (Step 4E): the feature branch when collapsed, else `chore/sparkle-admin`

4. **Consolidate Learned Rules** (Continuous Learning) - See Step 4B below
   - Extract learnings from the reflection document into `agent-rules/_learned/`
   - Merge overlapping rules, retire superseded ones, promote validated ones — tracked via enriched frontmatter

5. **Mark Task Complete + Update Roadmap** - See Step 4D below
   - **Mark `tasks/<slug>.md` as COMPLETE** (Work-Specific) in header and Execution State **on the feature branch** → feature PR to `pr_target`
   - Update `.sparkle/roadmap/<feat-slug>.md` status (Core State, if linked) → Core State target (Step 4E)
   - **Important**: Do this BEFORE git operations so the updated files are in the commits each PR carries

5b. **Route Core State bookkeeping** - See Step 4E below (the dual-target split; a no-op when collapsed)

6. **Git Operations** (if git repository) - See Step 5 below
   - **⚠️ Step 5.0: MANDATORY safety check for uncommitted/untracked files**
   - Reads `archive_strategy` from `sparkle-config.md` (asks user if not set)
   - **`push-and-pr`** (or target branch in `protected_branches`): pushes the feature branch + **opens or extends the PR** to `pr_target`. Push + PR ONLY — never a local merge.
   - **`local-merge`**: valid ONLY for non-protected targets (solo projects). Merges the feature branch locally. No push, no PR.

7. **Worktree** - See Step 7 below
   - In `push-and-pr` mode, the worktree and branch stay in place for the PR; the worktree is auto-removed at the first discovery after the PR merges (spec §10)
   - In `local-merge` mode, the worktree is cleaned up now (with final safety verification)

8. **Report** - See Step 8 below; ends with `Next likely:`

---

### Step 4B: Consolidate Learned Rules (TASK ARCHIVE ONLY - Continuous Learning)

**Purpose**: Fold this task's learnings into `.sparkle/agent-rules/_learned/` and prevent rule bloat by merging, retiring, and promoting rules. This is a lightweight inline operation — no sub-agent needed. **`/sparkle:archive` is the only command that mutates `_learned/`.**

`_learned/**` is **Core State**, so consolidation edits are written in the Core State target checkout (Step 4E): the active feature-branch checkout when collapsed (they ride the feature PR, as in spec §17 — no separate learning PR), or `chore/sparkle-admin` when `pr_target != metadata_branch` (they reach `metadata_branch` on the admin PR). Either way it remains per-archive consolidation in a single commit — `/sparkle:archive` is still the only command that mutates `_learned/`.

**Baseline reads**: list rules via `git ls-tree <metadata_branch> .sparkle/agent-rules/_learned/` and read each via `git show <metadata_branch>:.sparkle/agent-rules/_learned/<file>.md`. If the feature branch tip already carries `_learned/` edits (e.g., a rebase brought them in), prefer the branch-tip version.

**Skip if**: `_learned/` is empty on both `metadata_branch` and the branch tip AND the reflection document has no Extractable Learnings.

#### Enriched frontmatter (spec §2)

Each `_learned/*.md` rule file carries the metadata that previously lived in the v1 learning log/metrics files:

```yaml
---
derived_from: [task-slug-a, task-slug-b]   # which tasks contributed evidence
evidence_count: 5                          # total times this pattern has been confirmed
last_validated: 2026-04-15                 # most recent confirmation date
superseded_by: <slug>                      # set when this rule was merged into another (rule retired, not deleted)
---
```

(plus the existing fields: topics, globs, priority, auto_generated). Read these fields when deciding whether to merge, retire, or promote a rule. `git log -- .sparkle/agent-rules/_learned/` provides the full audit trail — there is no separate learning log to write.

#### 4B.1: Extract Learnings from the Reflection Document

Read the **Extractable Learnings** section from `git show <task_branch>:.sparkle/reflection/<slug>-reflection.md`. For each learning:

```
IF it confirms an existing rule (same pattern, same topic):
    → Append a bullet/evidence to that rule file (if it adds nuance)
    → APPEND <slug> to derived_from
    → INCREMENT evidence_count
    → SET last_validated to today
ELSE (new pattern):
    → Create a new rule file with frontmatter:
      derived_from: [<slug>], evidence_count: 1, last_validated: <today>,
      priority: low, auto_generated: true
```

Skip rule files whose `superseded_by` is set — they are retired; route new evidence to the superseding rule instead.

#### 4B.2: Merge Overlapping Files

```
FOR each pair of active (not superseded) learned rule files:
    IF >50% topic/glob overlap:
        → MERGE into the file with higher evidence_count
        → Union all bullets, globs, paths, topics; union derived_from
        → Sum evidence_counts; last_validated = max of the two
        → On the absorbed file: SET superseded_by: <surviving-rule-slug>
          (the merged-away rule is retired, NOT deleted — git history + the
          frontmatter pointer preserve the trail)
```

#### 4B.3: Expire Stale Bullets

```
FOR each active learned rule file:
    FOR each bullet in the rule body:
        IF the bullet's source task (derived_from) was archived >90 days ago
        AND that specific bullet was never reinforced (single evidence):
            → Remove the bullet
            (archive dates: git log on metadata_branch for the task file / archive doc)

    IF all bullets in a file have been expired:
        → Retire the file: set superseded_by to "expired" — or delete it if it
          never accumulated evidence (evidence_count == 1); git history retains it
```

#### 4B.4: Promote Validated Rules

```
FOR each active learned rule file:
    IF evidence_count >= promotion threshold (default: 3)
    AND priority is still "low":
        → Update priority to "medium" in frontmatter
```

#### 4B.5: Prune Long Files

```
FOR each active learned rule file:
    IF bullet count > max bullets per file (default: 15):
        → Keep the 10 bullets with the most evidence
        → Remove the rest
```

#### 4B.6: Reindex

If any files were changed, run `/sparkle:rules-index` to update the agent-rules index. `agent-rules-index.md` is Core State, so the index update lands wherever the `_learned/` edits did (the feature branch when collapsed; `chore/sparkle-admin` when split — see Step 4E).

**Note for Step 5**: if consolidation merged, retired, expired, or pruned anything (a **mutating** change, vs. purely additive new evidence), the PR body must carry a `REVIEW: mutating change` callout and the `sparkle:learning-consolidation` label.

---

### Step 4C: ux-patterns.md Freshness Check (TASK ARCHIVE ONLY — soft warning)

**Purpose**: Surface a recommendation to refresh `.sparkle/ux-patterns.md` when this task touched UI files. The patterns file drifts as the UI evolves; without a nudge, teams silently lose UX-conformance signal in `/sparkle:uat`.

**Soft check only — does NOT block archiving.**

**Skip if**:
- `.sparkle/ux-patterns.md` does not exist on `metadata_branch` (project hasn't opted in to UAT yet)
- The task's changes do not appear to touch UI files (heuristic below)

#### 4C.1: Detect UI-Touching Changes

Run from the worktree root:

```bash
git diff --name-only origin/<pr_target>...HEAD 2>/dev/null
# the feature's base ref (branch-routing.md § Base Ref by Bucket); collapsed, == origin/<metadata_branch>
```

Treat the change set as **UI-touching** if any line matches:
- A directory prefix: `components/`, `pages/`, `app/`, `apps/*/components/`, `apps/*/pages/`, `apps/*/app/`
- A filename pattern: `*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.scss`, `*.sass`, `*.less`, `*.css`
- A config file: `tailwind.config.*`, `postcss.config.*`

If none match, skip to Step 4D.

#### 4C.2: Read Patterns File Last-Updated Date

Read the `**Last Updated**` field from `git show <metadata_branch>:.sparkle/ux-patterns.md`. If absent or unparseable, treat as `unknown`.

#### 4C.3: Emit Soft Warning

Display (do NOT block):

```
─────────────────────────────────────────────────────────────────────────
ℹ️  ux-patterns.md freshness check (advisory)

This task touched UI files. .sparkle/ux-patterns.md was last updated
on <date | unknown>.

If this task introduced or shifted any of the following:
  - new component patterns (e.g., a new dialog kind, a new inspector layout)
  - changed primary-action placement / form-validation timing / loading states
  - new mobile breakpoints or responsive behavior
  - new toast or banner styles

…consider refreshing ux-patterns.md so future /sparkle:uat runs catch
regressions accurately:

  /sparkle:ux-ingest --live-walk <dev-base-url>      # v1.8 stub
  (or hand-edit .sparkle/ux-patterns.md directly)

This is advisory — archive proceeds either way.
─────────────────────────────────────────────────────────────────────────
```

#### 4C.4: Hard-Block (Opt-In)

If `sparkle-config.md` `## UAT` `uat_required_for_archive: true` is set, AND no PASS UAT report exists for this task (check `.sparkle/uat/uat-<slug>.md` on the branch tip via `git show <task_branch>:.sparkle/uat/uat-<slug>.md` and read its `**Result**` field):

Display:
```
⚠️  uat_required_for_archive is set to true in sparkle-config.md.

No PASS UAT report found for <slug> at .sparkle/uat/uat-<slug>.md.

Run /sparkle:uat <slug> before archiving, OR set uat_required_for_archive
to false in sparkle-config.md if you want to archive without UAT.
```

**STOP** — do not proceed to git operations.

---

### Step 4C.5: Futures Ledger (TASK ARCHIVE ONLY — measurement, never a gate)

**Purpose**: append one structural reading for this task to `.sparkle/futures-ledger.md`,
and report any accumulated trend that has crossed a leverage threshold.

Every other gate in this workflow asks *does it work?* — TDD RED→GREEN, the test suite,
build and lint, the commit guard, code review, the phase gates, UAT. None asks **what did
shipping this cost the structure?** This step is that question. It is Kent Beck's
features-vs-futures split, and until now sparkle implemented only the left half.

**This step CANNOT fail the archive.** Both scripts exit 0 or 2 and never 1; a threshold
crossing is a finding, not a failure. That is deliberate: structural drift is not a defect
in the commit that carries it, and the first time a false positive blocked an archive is
the day the whole mechanism gets switched off — taking with it the only record that spans
months.

**Skip if**: the repo has no tracked source files the scanner recognises (the scan reports
`SOURCE_FILES=0`), or `git` is unavailable. Never skip because the reading looks bad.

```bash
# 1. Measure. --touched makes this task's production files the row's Hotspots, which is
#    what later makes "the same file, K archives running" answerable.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/structure-scan.sh <repoPath> \
     --touched "origin/<pr_target>...HEAD" > /tmp/sparkle-scan-<slug>.txt

# 2. Append + evaluate. Creates the ledger with its header on first use.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/futures-ledger.sh \
     <coreStateCheckout>/.sparkle/futures-ledger.md append <slug> /tmp/sparkle-scan-<slug>.txt
```

**Routing**: `futures-ledger.md` is **Core State** → it is written in the Core State target
checkout chosen in Step 4E, exactly like `archive/<slug>-archive.md`. Baseline it from
`git show <metadata_branch>:.sparkle/futures-ledger.md` when it already exists.

**Append-only — never edit or delete a row**, including one you believe is wrong. The
series *is* the signal; a corrected row destroys the trend it was correcting. If a reading
is wrong, the fix is to fix the scanner and let the next reading show it.

#### On a threshold crossing → open a ROADMAP ITEM, not a task

Each crossing prints as `THRESHOLD <id> | <suggested-feat-slug> | <what and why>`. For each
one, create or update `.sparkle/roadmap/<feat-slug>.md` (Core State, same routing as above)
with `status: proposed`, the threshold id, and the printed rationale verbatim.

**Do not open a task, and do not fix it now.** The entire point of a threshold is that it
fires when the fix has *become* worth doing — splitting a file at 340 lines is churn,
splitting it at 900 when four people are colliding in it is leverage. Routing it to
`roadmap/` puts it in front of a human at planning time instead of interrupting a build.
If a crossing repeats across several archives without being scheduled, that is information
about priorities, not a reason to escalate it into the current task.

Report the crossings in Step 8 so the human sees them at the end of the archive.

---

### Step 4D: Mark Task Complete + Update Roadmap (TASK ARCHIVE ONLY)

These edits span both taxonomy buckets (routing applied in Step 4E): 4D.1 (the task file COMPLETE marker) is **Work-Specific** → feature branch; 4D.2 (the roadmap feature status) is **Core State** → Core State target. There is no registry file or progress log to update.

#### 4D.1: Update Task File

Update `tasks/<slug>.md` header:
```markdown
**Status**: COMPLETE
**Archived**: .sparkle/archive/<slug>-archive.md
**Completed**: [current date]
```

Update `tasks/<slug>.md` Execution State:
```markdown
**Build Status**: IDLE
**Current Phase**: COMPLETE
**Can Resume**: NO
```

#### 4D.2: Update Roadmap Feature (if linked)

If the task file's frontmatter links a roadmap feature (`feature: <feat-slug>`):

- `roadmap/<feat-slug>.md` is **Core State** → it is written in the Core State target checkout (Step 4E). Baseline content from `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md`.
- Mark this task complete in `linked_tasks`; if all linked tasks are now COMPLETE, set the feature's frontmatter `status` to `completed`
- **Routing**: when collapsed (`pr_target == metadata_branch`) this rides the feature branch + PR exactly as before. When split, it routes to `chore/sparkle-admin` so the status reaches `metadata_branch` — discovery reads roadmap completion from `metadata_branch`, so a feature-branch edit (which would land on `pr_target`/dev) would be invisible to it.

---

### Step 4E: Route Bookkeeping by Taxonomy Bucket (TASK ARCHIVE ONLY)

This step decides **where** the artifacts produced in Steps 3, 4B, and 4D are committed. Read `metadata_branch` and `pr_target` from `git show <metadata_branch>:.sparkle/sparkle-config.md`.

**Classify the writes (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Memory File Taxonomy):**
- **Work-Specific** → the feature branch (feature PR to `pr_target`): `tasks/<slug>.md` COMPLETE marker (Step 4D.1). The `creative/` and `reflection/` docs are already on the branch from earlier commands.
- **Core State** → `metadata_branch`: `archive/<slug>-archive.md` (Step 3), `_learned/**` consolidation (Step 4B), `futures-ledger.md` row (Step 4C.5) plus any `roadmap/<feat>.md` a threshold crossing opened, `roadmap/<feat>.md` status (Step 4D.2).

```
IF pr_target == metadata_branch  (COLLAPSED — single-branch default):
    → Write ALL of the above in the active feature-branch checkout.
      Everything rides the one feature PR to pr_target (== metadata_branch).
      This is the legacy behavior — proceed to Step 5 unchanged.

ELSE  (SPLIT — distinct pr_target such as dev):
    1. Work-Specific: ensure the tasks/<slug>.md COMPLETE marker is committed on
       the feature branch (it is pushed + PR'd in Step 5).
    2. Core State: write archive/<slug>-archive.md, the _learned/** consolidation,
       the futures-ledger.md row (and any roadmap item a threshold crossing opened),
       and the roadmap/<feat>.md status change onto chore/sparkle-admin using the
       Chore Branches and Worktrees flow (stash-around-checkout) in
       branch-routing.md. Baseline each Core State file from
       git show <metadata_branch>:.sparkle/... ; commit as one admin commit
       (e.g. "<slug>: archive bookkeeping (status COMPLETE, learning consolidation)");
       push and open-or-extend the chore/sparkle-admin PR per the rolling-PR rules.
    3. If consolidation was mutating (merged/retired/expired/pruned _learned rules),
       carry the REVIEW callout + sparkle:learning-consolidation label on the ADMIN PR
       (that is the PR touching _learned/), not the feature PR.
```

**Reindex routing**: when Step 4B.6 runs `/sparkle:rules-index`, the index (`agent-rules-index.md`) is Core State — it lands wherever the `_learned/` edits did (feature branch when collapsed, `chore/sparkle-admin` when split).

---

### Step 5: Git Operations (TASK ARCHIVE ONLY - If Git Repository)

**ONLY for Mode B (Task Archive)** - Skip for Phase Archives (Mode A commits in its own step). Step 5 handles the **feature PR to `pr_target`** (code + Work-Specific docs). The Core State admin PR, when split, was already pushed in Step 4E.

If not a git repository, skip to Step 8 (Report).

Read git config from `git show <metadata_branch>:.sparkle/sparkle-config.md`: `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`. Read the task header (Step 0.1 state) for **Latest Commit** SHA, **Branch**, and **Worktree** path. If no commit SHA exists, display error and STOP:
```
⚠️  ERROR: No git commit found

Expected to find commit SHA in tasks/<slug>.md header Latest Commit field.
Cannot archive without a commit.

Please ensure /sparkle:build <slug> and /sparkle:reflect <slug> completed successfully.
```

**If git repository with commit:**

#### Step 5.0: Check for Orphaned Files (MANDATORY GATE)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/archive/orphaned-files-cleanup.md`

This file contains the mandatory safety gate: comprehensive checking for uncommitted changes (Case B), untracked files (Case C), stashed changes (Case D), and the worktree status display template. The archive will NOT proceed until all work is either committed or explicitly discarded.

After the gate passes, **commit the Work-Specific edits to the feature branch** with a conventional message:
- **Collapsed** (`pr_target == metadata_branch`): commit the full Step 3/4B/4D set (archive doc, `_learned/` consolidation, task COMPLETE, roadmap feature update) to the feature branch, e.g. `<slug>: archive task (status COMPLETE, learning consolidation)`.
- **Split**: the Core State edits (archive doc, `_learned/`, roadmap status) were already committed + pushed to `chore/sparkle-admin` in Step 4E; here commit only the Work-Specific `tasks/<slug>.md` COMPLETE marker to the feature branch, e.g. `<slug>: mark task COMPLETE`.

#### Steps 5.1+: Strategy Selection, then Push & PR OR Local Merge

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/archive/merge-and-pr.md`

This file determines the archive strategy from `sparkle-config.md` (or asks the user if not configured), then follows one of two **mutually exclusive** paths per the routing rules in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`:

- **Strategy A (`push-and-pr`)**: Pushes the feature branch to remote and **opens the PR to `pr_target` — or extends the already-open PR** (the push auto-updates it; refresh the PR body). Push + PR ONLY — does NOT merge anything locally.
- **Strategy B (`local-merge`)**: Valid **only when the target branch is NOT in `protected_branches`** (solo projects). Merges the feature branch locally. Does NOT push or create a PR.

**Protected-branch override (invariant 5)**: if `archive_strategy` is `push-and-pr` **or the target branch is in `protected_branches`**, push + PR is the ONLY path — enforced by `hooks/protected-branch-guard.sh`. Never auto-merge the PR under any condition — the same hook also blocks `gh pr merge` unconditionally, no config lookup needed.

**PR CLI missing/unauthed (`gh`)**: HALT before PR creation, leave the branch pushed, print the branch URL so the user can open the PR manually. **No silent direct-commit fallback.**

#### PR Conventions

Title, body, labels, and callouts follow `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`. For this command specifically:

- **Title prefix**: `[sparkle:feature]` — e.g., `[sparkle:feature] fix-auth-null-pointer: <task description>`
- **Labels**: `sparkle:feature`; add `sparkle:learning-consolidation` if Step 4B changed `_learned/` files
- **Risk class / callout**: `mutating` (+ `REVIEW: mutating change` callout) if Step 4B merged/retired/expired/pruned rules; otherwise `additive`

---

### Step 7: Worktree (TASK ARCHIVE ONLY)

**If Strategy A (`push-and-pr`)**: the worktree and feature branch **stay in place** — the PR is open and review may require follow-up commits. Cleanup is automatic: **when the PR merges, sparkle removes the worktree and prunes at the next discovery** (spec §10). Display:

```
ℹ️  Worktree and branch preserved for the open PR.
   They are auto-removed at the first sparkle discovery after the PR merges.

   Manual cleanup (if needed sooner): /sparkle:go cleanup
   or: git worktree remove <worktree-path> && git worktree prune
```

**If Strategy B (`local-merge`, non-protected target only)**: clean up now.

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/archive/worktree-cleanup.md`

This file contains: final safety verification before worktree removal, worktree removal, feature branch deletion (merged branches only), and worktree pruning.

---

### Step 8: Report

**Mode B output (push-and-pr):**
```
╔═══════════════════════════════════════════════════════════════════╗
║                      TASK ARCHIVED                                 ║
╠═══════════════════════════════════════════════════════════════════╣
║ Task: <slug>                            Status: COMPLETE (on PR)   ║
║ Archive: .sparkle/archive/<slug>-archive.md                     ║
║ Learning consolidation: [N] rules updated / [M] merged or retired  ║
║ Futures ledger: health [N] ([+/-N] since last archive)             ║
║ Feature PR: [PR URL]  →  [pr_target]   (code + work-specific docs)  ║
║ [SPLIT ONLY] Admin PR: [URL] → [metadata_branch] (bookkeeping)      ║
║ Worktree: preserved; auto-removed at next discovery after merge    ║
╚═══════════════════════════════════════════════════════════════════╝

(Omit the Admin PR line when collapsed — everything rode the feature PR.)

[When Step 4C.5 reported one or more crossings, list them here — verbatim, one per
line, followed by the roadmap item each was written to. They are findings for planning
time, not blockers; the archive has already succeeded by the time this prints.]

  ⚑ THRESHOLD <id> — <what and why>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)

Next likely: merge the PR(s), then /sparkle:task or /sparkle:plan for the next item
```

**Mode B output (local-merge):**
```
Task <slug> Archived Successfully
Archive: .sparkle/archive/<slug>-archive.md
Merged into [target branch] locally; worktree cleaned up.

Next likely: /sparkle:task or /sparkle:plan for the next item
```

---

## Usage

```
/sparkle:archive <slug>           # Auto-detect mode based on task status
```

The command will automatically determine whether to do a phase archive or task archive based on the Implementation Roadmap in the task file (read from the feature branch tip).