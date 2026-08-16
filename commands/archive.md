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

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
enter `learn.rules-extract` and walk on through `land.archive` and `land.pr`.
Deltas for this command:

- `entry.slug-check` requires a slug: `Usage: /sparkle:archive <slug>`. The
  branch is `feature/<slug>`, or `task/<slug>` for a Level 1 task.
- `entry.sync-check` is live — archive resumes an existing branch.
- `entry.phase-gate` executes the **Phase Gate: /sparkle:archive** section of
  `phase-gates.md` plus any Reference Integrity Checks. For a Task Archive
  (Mode B) that includes verifying the reflection document exists.
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner.

**Mode A does not advance the ledger.** A phase archive is bookkeeping inside
`make.phase-each`; only Mode B enters the `learn` and `land` nodes.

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
- `.sparkle/tasks/<slug>.md` (Work-Specific) — header status to COMPLETE and the `learn`/`land` ledger entries → rides the feature branch → feature PR to `pr_target`
- `.sparkle/roadmap/<feat-slug>.md` (Core State) — Feature status update (if linked) → `metadata_branch` (via `chore/sparkle-admin` when split; rides the feature branch when collapsed)
- `.sparkle/agent-rules/_learned/*.md` (Core State) — Learning consolidation → `metadata_branch` (same routing)

**Then:** push the feature branch and **open or extend the PR to `pr_target`**; when split, also commit the Core State bookkeeping onto `chore/sparkle-admin` (Step 4E).

---

## Memory Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - Task details, Implementation Roadmap, git workspace info (post-rebase tip)
- `git show feature/<slug>:.sparkle/reflection/<slug>-reflection.md` - Reflection incl. Extractable Learnings (Step 4B.1) and Technical Debt & Future Work (Step 4C.6) — one read serves both (for task archive)
- `git show feature/<slug>:.sparkle/reflection/<slug>-phase[N]-reflection.md` - Phase reflection (for phase archive, if it exists)
- `git show feature/<slug>:.sparkle/creative/<slug>-*.md` - Creative phase documents (list via `git ls-tree feature/<slug> .sparkle/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline (the feature's base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, this equals `<metadata_branch>..feature/<slug>`)
- `git show <metadata_branch>:.sparkle/agent-rules/_learned/<file>.md` - Baseline learned rules for consolidation (list via `git ls-tree <metadata_branch> .sparkle/agent-rules/_learned/`) — plus any `_learned/` edits already on the feature branch tip
- `git show <metadata_branch>:.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`, `worktree_root`

**Creates (`archive/**` is Core State — written in the Core State target checkout per Step 4E: the feature branch when collapsed, else `chore/sparkle-admin`):**
- **Phase Archive**: `.sparkle/archive/<slug>-phase[N]-archive.md`
- **Task Archive**: `.sparkle/archive/<slug>-archive.md`

**Updates (Task Archive only — routed by taxonomy bucket, see Step 4E):**
- `.sparkle/tasks/<slug>.md` (Work-Specific) - header status to COMPLETE and the `learn`/`land` ledger entries → feature branch
- `.sparkle/roadmap/<feat-slug>.md` (Core State) - Feature status (if linked); plus items opened or appended to by a threshold crossing (Step 4C.5) or a promoted structural observation (Step 4C.6) → Core State target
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

### Step 0: Determine Archive Mode

From the task state read at `entry.branch-check`:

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

### Mode A: Phase Archive Workflow

1. **Identify Phase**
   - Determine which phase number was just completed
   - Get phase name and scope from the task state read at `entry.branch-check`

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
   - **Mark `tasks/<slug>.md` as COMPLETE** (Work-Specific) in the header, and close the `land` nodes on its ledger, **on the feature branch** → feature PR to `pr_target`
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

### Step 4C.6: Promote Structural Observations (TASK ARCHIVE ONLY — advisory, never a gate)

**Purpose**: give the reflection document's `### Technical Debt & Future Work` section the
same promotion path `### Extractable Learnings` has had since v2 — read it, judge it, and
route what survives to `.sparkle/roadmap/` as `status: proposed`.

4C.5 records the measurable half of what shipping cost the structure and fires a threshold
when a *trend* crosses a leverage point. It cannot see **why** a seam is missing, and no
scanner can. That half is written by the Reflection Agent and, until now, was read by
nothing — one file wrote the section and no file consumed it. This step consumes it.

**Runs after 4C.5, and depends on it having run.** That order is what lets the ledger's
numbers and the reflection's reasons land in one roadmap item instead of two.

**This step CANNOT fail the archive.** Same posture as 4C.5, and for a stronger reason:
these items are taste. A blocking structure gate at the branch altitude would stall shipping
on an opinion, which is the one thing the no-override doctrine is *not* for. Gate the
guardrails; advise the plan.

**Skip if**: the reflection document has no `### Technical Debt & Future Work` section, or it
reads "None — no structural observations this task."

#### 4C.6.1: Read and judge

Read the section from `git show <task_branch>:.sparkle/reflection/<slug>-reflection.md` — the
same read Step 4B.1 makes for Extractable Learnings, so no second fetch.

For each item, apply the one judgment this step makes (**Tier 3 — it stays a judgment**; see
`${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md`):

```
Does the item name a FUTURE COST — something a named change will make
expensive, slow, or risky, and for whom?

NO  (it restates the code: "low cohesion", "tightly coupled", "duplication")
    → DO NOT PROMOTE. Leave it in the reflection document.
      Report it in Step 8 as not-promoted with the reason, so the gap is
      visible rather than silent.

YES → continue to 4C.6.2.
```

Two competent reviewers can disagree about whether a cost is worth paying, which is why this
is not a check. They cannot disagree about whether a sentence names one at all — so if you
find yourself arguing the item's merits, you have already passed the test and should promote.

#### 4C.6.2: Reuse the scan — do not re-derive it

The facts are already measured. **Read `/tmp/sparkle-scan-<slug>.txt` from 4C.5**; never
re-run `structure-scan.sh`, and never count lines, imports, or files by hand.

If the item names a production file that appears in the scan's `HOTSPOTS`, `LARGE_LIST`, or
`MAX_LINES_FILE`, quote that file's reading in the roadmap item verbatim (`MAX_LINES`,
`MAX_IMPORTS`, or the hotspot streak). If it names no file the scan knows, promote it with no
numbers — an unmeasurable observation is exactly what this section exists to carry, and
inventing a metric for it is worse than having none.

#### 4C.6.3: Merge with this run's crossings, then route

```
FOR each promotable item:
    IF a crossing from 4C.5 in THIS run covers the same file or seam:
        → DO NOT open a second item. Append the observation to that
          crossing's roadmap file under "## Why it matters", and report
          it in Step 8 as merged into <feat-slug>.
          (The ledger contributed the what; the reflection the why.
          Two items for one problem is how a roadmap stops being read.)

    ELSE IF .sparkle/roadmap/<feat-slug>.md already exists with
            status: proposed for the same concern:
        → Append under "## Why it matters" and add <slug> to the
          "Observed in" list. Do not restate an existing bullet.

    ELSE:
        → Create .sparkle/roadmap/<feat-slug>.md (slug per
          ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md):

          ---
          version: next
          status: proposed
          priority: low
          linked_tasks: []
          created: <today>
          ---

          # <Title>

          ## Why it matters
          <the item verbatim — the cost it names is the content>

          ## Measurement
          <the scan reading from 4C.6.2, or "not measurable — structural
           observation from <slug>'s reflection">

          **Observed in**: <slug>
```

Leave `complexity` unset. It is evaluated by `/sparkle:roadmap feature update` when a human
schedules the item — guessing it here would put a number a nobody-reviewed judgment produced
in front of planning as though it were assessed.

**Do not open a task, and do not fix it now** — the same rule as a threshold crossing, for the
same reason. An observation promoted at archive time is an input to planning, not an
interruption of the archive that surfaced it.

**Routing**: `roadmap/<feat-slug>.md` is **Core State** → written in the Core State target
checkout chosen in Step 4E, exactly like a 4C.5 crossing. Report the promotions in Step 8.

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

Close the ledger's `learn.rules-extract` and `land.archive` entries as they are
done, each with the `next` it hands to. `land.pr` closes in Step 5 once the PR
exists, and `land.worktree-clean` is `/sparkle:go cleanup`'s node, not this
command's.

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
- **Core State** → `metadata_branch`: `archive/<slug>-archive.md` (Step 3), `_learned/**` consolidation (Step 4B), `futures-ledger.md` row (Step 4C.5) plus any `roadmap/<feat>.md` a threshold crossing opened, any `roadmap/<feat>.md` a structural observation opened or appended to (Step 4C.6), `roadmap/<feat>.md` status (Step 4D.2).

```
IF pr_target == metadata_branch  (COLLAPSED — single-branch default):
    → Write ALL of the above in the active feature-branch checkout.
      Everything rides the one feature PR to pr_target (== metadata_branch).
      This is the legacy behavior — proceed to Step 5 unchanged.

ELSE  (SPLIT — distinct pr_target such as dev):
    1. Work-Specific: ensure the tasks/<slug>.md COMPLETE marker is committed on
       the feature branch (it is pushed + PR'd in Step 5).
    2. Core State: write archive/<slug>-archive.md, the _learned/** consolidation,
       the futures-ledger.md row (and any roadmap item a threshold crossing or a
       promoted structural observation opened or appended to),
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

Read git config from `git show <metadata_branch>:.sparkle/sparkle-config.md`: `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`. Read the task header (the branch-tip state from `entry.branch-check`) for **Latest Commit** SHA, **Branch**, and **Worktree** path. If no commit SHA exists, display error and STOP:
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
- **Body**: § 1.2's three sections (`Intent` → `Story` → `Verification`) plus § 2.1's `Where it deviated`, which is mandatory here because Sparkle's artifacts make it derivable
- **Mutating callout**: add the `REVIEW: mutating change` line if Step 4B merged/retired/expired/pruned rules. The callout is a line in the body, not a `## Risk Class` section — § 1.3 bans header-line risk declarations
- **The body is gated, not trusted**: Step 5A.3b runs `scripts/pr-body-guard.sh` over the composed body and `gh` publishes that same file via `--body-file`. A failing body is fixed and re-checked; there is no `--skip-body-check` and no unchecked-publish path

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

[When Step 4C.6 promoted or declined anything, list it here. Promotions are findings for
planning time, same as a crossing. A declined item is printed too — the reflection wrote it
and nobody would otherwise learn it went nowhere.]

  ⚑ PROMOTED — <the observation's future cost, one line>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)
      [or: → merged into .sparkle/roadmap/<feat-slug>.md (THRESHOLD <id> this run)]
  ⚑ NOT PROMOTED — <the observation, one line>
      names a code smell, not a future cost — left in the reflection document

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