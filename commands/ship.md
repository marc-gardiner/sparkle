---
description: Close out the finished task, promote what it taught, and open the PR
argument-hint: <slug> [--offline]
---

# SHIP Command - Ship a Task (Close-Out + PR)

Creates comprehensive close-out documentation, consolidates learnings into `agent-rules/_learned/`, marks the task COMPLETE, and **opens or extends the feature branch's PR to `pr_target`**. Ship is where in-flight work becomes a reviewable PR — nothing is ever merged directly into a protected branch.

> **Naming note**: this command was `/sparkle:archive` through ROADMAP Phase 23. Renamed to `/sparkle:ship` at Phase 24 (workflow graph Stage 4) — the command has always done six things (write close-out docs, consolidate learned rules, mark the task COMPLETE, route bookkeeping, open/extend the PR, clean up the worktree), and its old name described only the Sparkle bookkeeping side-effect. The reason a human invokes it is "ship this." The `learn`/`land` lane split (below) makes that structurally explicit. The `.sparkle/` vocabulary is unaffected by the rename: `.sparkle/completed/`, "close-out doc", and "Phase Close-Out"/"Task Close-Out" mode names all stay — they correctly describe the artifact being written, not the reason the command is run.

**Dual-target routing (taxonomy split).** Ship writes touch both taxonomy buckets (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Sparkle File Taxonomy):
- **Work-Specific** (`tasks/<slug>.md` COMPLETE marker + the `creative/` / `reflection/` docs already on the branch): rides the active `feature/<slug>` branch → **feature PR to `pr_target`**, alongside the code.
- **Core State** (`completed/<slug>-*`, `_learned/**` consolidation, `roadmap/<feat>` status): flows to **`metadata_branch`**.

When `pr_target == metadata_branch` (collapsed — the default), both land on the single feature PR exactly as before. When they differ (a distinct `dev`), the Core State bookkeeping is routed to the rolling **`chore/sparkle-admin`** PR instead, so global truth reaches `metadata_branch` and the code reaches `dev` — **two PRs**.

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
enter `learn.rules-extract` and walk on through `land.archive` and `land.pr`.
Deltas for this command:

- `entry.slug-check` requires a slug: `Usage: /sparkle:ship <slug>`. The
  branch is `feature/<slug>`, or `task/<slug>` for a fast task.
- `entry.sync-check` is live — ship resumes an existing branch.
- `entry.phase-gate` executes the **Phase Gate: /sparkle:ship** section of
  `phase-gates.md` plus any Reference Integrity Checks
  (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`). For a
  Task Ship (Mode B) that includes verifying the reflection document exists.
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner.

**Mode A does not advance the ledger.** A phase close-out is bookkeeping inside
`build.phase-each`; only Mode B enters the `learn` and `land` nodes.

---

## ⚠️ DATA SAFETY GUARANTEE

**This command includes mandatory safety checks to prevent data loss.**

Before any push, PR, or worktree operation:
1. **`land.pr` § Orphaned Files Gate**: Comprehensive check for uncommitted changes, untracked files, and stashes
2. **`land.worktree-clean`**: Final verification before any worktree removal (local-merge mode only)

These checks are **BLOCKING GATES** - shipping will NOT proceed until all work is either:
- ✅ Committed to git (preserved forever)
- ✅ Explicitly discarded by user (with confirmation)

**The command will NEVER force-remove a worktree with uncommitted changes, and NEVER merges locally into a protected branch.**

---

**IMPORTANT**: This command supports TWO modes:

## Mode A: Phase Close-Out (Optional - for complex phases)
Closes out a single implementation phase (e.g., Phase 1: Foundation) when that phase is complete but the overall task continues.

**When to use:**
- After completing a major implementation phase
- Task has multiple implementation phases remaining (rare: Scout sizes a task to one session)

**Creates:**
- `.sparkle/completed/<slug>-phase[N]-closeout.md` (committed to the active feature branch — no PR yet)

**Does NOT:**
- Mark task as COMPLETE
- Open or extend the PR

---

## Mode B: Task Close-Out & Ship (every task)
Closes out the ENTIRE task after all implementation phases and reflection are complete, then ships it as a PR.

**When to use:**
- After `/sparkle:reflect` completes (reflection document created)
- When ALL implementation phases are complete
- Ready to close out the task completely

**Creates:**
- `.sparkle/completed/<slug>-closeout.md`

**Updates — routed by taxonomy bucket:**
- `.sparkle/tasks/<slug>.md` (Work-Specific) — header status to COMPLETE and the `learn`/`land` ledger entries → rides the feature branch → feature PR to `pr_target`
- `.sparkle/roadmap/<feat-slug>.md` (Core State) — Feature status update (if linked) → `metadata_branch` (via `chore/sparkle-admin` when split; rides the feature branch when collapsed)
- `.sparkle/agent-rules/_learned/*.md` (Core State) — Learning consolidation → `metadata_branch` (same routing)

**Then:** push the feature branch and **open or extend the PR to `pr_target`**; when split, also commit the Core State bookkeeping onto `chore/sparkle-admin` (`land.archive` § Route Bookkeeping by Taxonomy Bucket).

---

## Sparkle Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - Task details, Implementation Roadmap, git workspace info (post-rebase tip), and the `## Trust Ledger` blocks the trust package (§ 2.7) is assembled from
- `git show feature/<slug>:.sparkle/reflection/<slug>-reflection.md` - Reflection incl. Extractable Learnings (`learn.rules-extract`) and Technical Debt & Future Work (`land.archive` § Promote Structural Observations) — one read serves both (for task close-out)
- `git show feature/<slug>:.sparkle/reflection/<slug>-phase[N]-reflection.md` - Phase reflection (for phase close-out, if it exists)
- `git show feature/<slug>:.sparkle/creative/<slug>-*.md` - Creative phase documents (list via `git ls-tree feature/<slug> .sparkle/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline (the feature's base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, this equals `<metadata_branch>..feature/<slug>`)
- `git show <metadata_branch>:.sparkle/agent-rules/_learned/<file>.md` - Baseline learned rules for consolidation (list via `git ls-tree <metadata_branch> .sparkle/agent-rules/_learned/`) — plus any `_learned/` edits already on the feature branch tip
- `git show <metadata_branch>:.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`, `worktree_root`

**Creates (`archive/**` is Core State — written in the Core State target checkout per `land.archive` § Route Bookkeeping by Taxonomy Bucket: the feature branch when collapsed, else `chore/sparkle-admin`):**
- **Phase Close-Out**: `.sparkle/completed/<slug>-phase[N]-closeout.md`
- **Task Close-Out**: `.sparkle/completed/<slug>-closeout.md`

**Updates (Task Close-Out only — routed by taxonomy bucket, see `land.archive` § Route Bookkeeping by Taxonomy Bucket):**
- `.sparkle/tasks/<slug>.md` (Work-Specific) - header status to COMPLETE and the `learn`/`land` ledger entries → feature branch
- `.sparkle/roadmap/<feat-slug>.md` (Core State) - Feature status (if linked); plus items opened or appended to by a threshold crossing (`land.archive` § Futures Ledger) or a promoted structural observation (`land.archive` § Promote Structural Observations) → Core State target
- `.sparkle/agent-rules/_learned/*.md` (Core State) - Merged, retired, or promoted rules with enriched frontmatter (consolidation) → Core State target

**Branch routing (R5)**: Work-Specific writes ride the active `feature/<slug>` branch (`task/<slug>` for a fast task) → feature PR to `pr_target`; Core State writes route to `metadata_branch` (via `chore/sparkle-admin` when `pr_target != metadata_branch`, else they ride the feature branch). Follow the auto-branching sequence and § Sparkle File Taxonomy in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (invariant 5). No auto-merge under any condition.

**Removed in v2** (spec §2): the v1 task registry, narrative progress log, and learning log/metrics files no longer exist — there is nothing to write to them. Git history (`git log -- .sparkle/agent-rules/_learned/`) is the learning audit trail; rule effectiveness lives in each rule file's frontmatter; the task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`.

## Prerequisites

**For Phase Close-Out:**
- Implementation phase complete
- Optional: Phase reflection document

**For Task Close-Out & Ship:**
- ALL implementation phases complete
- `/sparkle:reflect` completed (reflection document created)
- Task-level reflection document exists at `.sparkle/reflection/<slug>-reflection.md` on the feature branch tip

## Load Close-Out Context

Read `${CLAUDE_PLUGIN_ROOT}/context/stages/closeout.md` — the close-out steps and template, the
same for every task. Every task is closed out: the close-out document reaching the metadata branch
is what marks the task `done` in its feature's graph.

## Determine Close-Out Mode

From the task state read at `entry.branch-check`:

1. **Check Implementation Roadmap** in `tasks/<slug>.md`
   - Are there multiple implementation phases?
   - How many phases are complete vs. remaining?

2. **Determine Mode:**

**IF** there are unchecked implementation phases remaining:
   ```
   → This is a PHASE CLOSE-OUT (Mode A)
   → Close out the recently completed phase
   → DO NOT mark task as complete; DO NOT open the PR
   ```

**ELSE IF** all implementation phases are complete AND reflection exists:
   ```
   → This is a TASK CLOSE-OUT & SHIP (Mode B)
   → Close out the entire task
   → Mark task COMPLETE in tasks/<slug>.md (on the feature branch)
   → Open or extend the PR to pr_target
   ```

**ELSE**:
   ```
   -> ERROR: Cannot ship yet
   -> Either implementation incomplete or reflection missing
   -> Guidance: Run /sparkle:build for remaining phases, then /sparkle:reflect when all phases complete
   ```

---

## Mode A: Phase Close-Out

Does not advance the ledger — bookkeeping inside `build.phase-each`, not a lifecycle transition.

1. **Identify Phase**
   - Determine which phase number was just completed
   - Get phase name and scope from the task state read at `entry.branch-check`

2. **Load Close-Out Context**
   - Load `${CLAUDE_PLUGIN_ROOT}/context/stages/closeout.md`

3. **Create Phase Close-Out**
   - Follow close-out template for the specific phase
   - Save as `.sparkle/completed/<slug>-phase[N]-closeout.md` in the active feature-branch checkout
   - Document: phase goals, implementation, tests, lessons learned

4. **Commit to the Feature Branch**
   - Phase close-outs ride the active `feature/<slug>` branch like `/sparkle:build` commits — no PR yet
   - **DO NOT** mark task complete; **DO NOT** update task status to COMPLETE
   - (Phase-completion narrative lives in git history — there is no progress log to update)

5. **Report**
   ```
   Phase [N] Closed Out Successfully
   Close-out: .sparkle/completed/<slug>-phase[N]-closeout.md

   Next likely: /sparkle:build <slug> (continue with Phase [N+1])
   ```

---

## Mode B: Task Close-Out & Ship

1. **Verify Prerequisites** — all implementation phases complete, reflection document exists on the branch tip. If not, return an error with guidance.
2. **Load Close-Out Context** — `context/stages/closeout.md`.
3. **`learn.rules-extract`** — consolidate this task's learnings into `agent-rules/_learned/`. See below.
4. **`land.archive`** — write the close-out doc, run the freshness/ledger/structural-observation checks, mark the task COMPLETE, update the roadmap, and route Core State bookkeeping by taxonomy bucket. See below.
5. **`land.pr`** — the mandatory safety gate, then push and open/extend the PR (or local-merge, for non-protected solo targets). See below.
6. **`land.worktree-clean`** — preserve the worktree for the open PR, or clean it up now in local-merge mode. See below.
7. **Report** — see below; ends with `Next likely:`.

---

### `learn.rules-extract` — Consolidate Learned Rules (TASK CLOSE-OUT ONLY - Continuous Learning)

**Purpose**: Fold this task's learnings into `.sparkle/agent-rules/_learned/` and prevent rule bloat by merging, retiring, and promoting rules. This is a lightweight inline operation — no subagent needed. **`/sparkle:ship` is the only command that mutates `_learned/`.**

`_learned/**` is **Core State**, so consolidation edits are written in the Core State target checkout (`land.archive` § Route Bookkeeping by Taxonomy Bucket). When collapsed, that's the active feature-branch checkout — they ride the feature PR, as in spec §17, with no separate learning PR. When `pr_target != metadata_branch`, that's `chore/sparkle-admin` instead — they reach `metadata_branch` on the admin PR. Either way it remains per-ship consolidation in a single commit; `/sparkle:ship` is still the only command that mutates `_learned/`.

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

#### Extract Learnings from the Reflection Document

Read the **Extractable Learnings** section from `git show <task_branch>:.sparkle/reflection/<slug>-reflection.md`. For each learning:

```
IF it confirms an existing rule (same pattern, same topic):
    → Append a bullet/evidence to that rule file (if it adds nuance),
      carrying the bullet's own `high-stakes` marker forward verbatim if the
      reflection agent set one
    → APPEND <slug> to derived_from
    → INCREMENT evidence_count
    → SET last_validated to today
    → IF the new evidence is marked high-stakes and the file's priority isn't
      already high/critical: RAISE priority to high (never lower it)
ELSE (new pattern):
    → Create a new rule file with frontmatter:
      derived_from: [<slug>], evidence_count: 1, last_validated: <today>,
      priority: <high if the reflection marked this learning high-stakes, else low>,
      auto_generated: true
```

A learning's `high-stakes` marker (`agents/reflection-agent.md` § Extractable Learnings) travels
with its bullet into the rule file, and is what § Expire Stale Bullets and § Prune Long Files
check — not the frontmatter `priority` alone, since a merged file (§ Merge Overlapping Files) can
hold both high-stakes and routine bullets under one `priority` value.

Skip rule files whose `superseded_by` is set — they are retired; route new evidence to the superseding rule instead.

#### Merge Overlapping Files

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

#### Expire Stale Bullets

**Recurrence is not importance.** A bullet marked `high-stakes` at extraction is exempt from this
step entirely, no matter how long it goes unreinforced — a lesson from a real incident doesn't
stop mattering because nobody hit that exact path again, and expiring it on a schedule would
silently delete the one thing most worth keeping. A high-stakes bullet is removed only by the
merge step above (genuinely absorbed into a surviving rule) or by an explicit human edit — never
by elapsed time or an evidence count.

```
FOR each active learned rule file:
    FOR each bullet in the rule body:
        IF the bullet is marked high-stakes:
            → SKIP — never expire on time/reinforcement grounds
        IF the bullet's source task (derived_from) was closed out >90 days ago
        AND that specific bullet was never reinforced (single evidence):
            → Remove the bullet
            (close-out dates: git log on metadata_branch for the task file / close-out doc)

    IF every remaining bullet in a file has been expired (none were high-stakes,
       and none survived the check above):
        → Retire the file: set superseded_by to "expired" — or delete it if it
          never accumulated evidence (evidence_count == 1); git history retains it
```

#### Promote Validated Rules

```
FOR each active learned rule file:
    IF evidence_count >= promotion threshold (default: 3)
    AND priority is still "low":
        → Update priority to "medium" in frontmatter
```

#### Prune Long Files

**Same principle as expiry: evidence count ranks recurrence, not importance.** Protect
`high-stakes` bullets from this ranking the same way § Expire Stale Bullets does, or a
frequently-reinforced routine bullet crowds out a rare-but-critical one on count alone.

```
FOR each active learned rule file:
    IF bullet count > max bullets per file (default: 15):
        → Keep every high-stakes bullet, regardless of evidence count
        → Fill the remaining slots (up to 10 total) with the non-high-stakes
          bullets with the most evidence
        → Remove the rest
```

#### Reindex

If any files were changed, run `/sparkle:rules-index` to update the agent-rules index. `agent-rules-index.md` is Core State, so the index update lands wherever the `_learned/` edits did (the feature branch when collapsed; `chore/sparkle-admin` when split — see `land.archive` § Route Bookkeeping by Taxonomy Bucket).

**Note for `land.pr`**: if consolidation merged, retired, expired, or pruned anything (a **mutating** change, vs. purely additive new evidence), the PR body must carry a `REVIEW: mutating change` callout and the `sparkle:learning-consolidation` label.

---

### `land.archive` — Archive Docs, Freshness Checks, Ledger, Mark Complete, Route Bookkeeping (TASK CLOSE-OUT ONLY)

#### Create Task Close-Out

- Follow the close-out template in `context/stages/closeout.md`
- Include ALL phases from Implementation Roadmap
- Run `scripts/closeout-usage.sh` as `context/stages/closeout.md` § 2 shows and paste its six lines into `## Metadata` unchanged (models, tokens used, peak context, Scout's estimate and measurement, and which sessions were counted)
- Save as `.sparkle/completed/<slug>-closeout.md` — **Core State**, written in the Core State target checkout (§ Route Bookkeeping by Taxonomy Bucket below): the feature branch when collapsed, else `chore/sparkle-admin`

#### ux-patterns.md Freshness Check (soft warning)

**Purpose**: Surface a recommendation to refresh `.sparkle/ux-patterns.md` when this task touched UI files. The patterns file drifts as the UI evolves; without a nudge, teams silently lose UX-conformance signal in `/sparkle:verify e2e`.

**Soft check only — does NOT block shipping.**

**Skip if**:
- `.sparkle/ux-patterns.md` does not exist on `metadata_branch` (project hasn't opted in to E2E yet)
- The task's changes do not appear to touch UI files (heuristic below)

**Detect UI-Touching Changes.** Run from the worktree root:

```bash
git diff --name-only origin/<pr_target>...HEAD 2>/dev/null
# the feature's base ref (branch-routing.md § Base Ref by Bucket); collapsed, == origin/<metadata_branch>
```

Treat the change set as **UI-touching** if any line matches:
- A directory prefix: `components/`, `pages/`, `app/`, `apps/*/components/`, `apps/*/pages/`, `apps/*/app/`
- A filename pattern: `*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.scss`, `*.sass`, `*.less`, `*.css`
- A config file: `tailwind.config.*`, `postcss.config.*`

If none match, skip to "Mark Task Complete + Update Roadmap" below.

**Read Patterns File Last-Updated Date.** Read the `**Last Updated**` field from `git show <metadata_branch>:.sparkle/ux-patterns.md`. If absent or unparseable, treat as `unknown`.

**Emit Soft Warning.** Display (do NOT block):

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

…consider refreshing ux-patterns.md so future /sparkle:verify e2e runs catch
regressions accurately:

  /sparkle:ignite ux --live-walk <dev-base-url>      # scaffold + live walk
  (or hand-edit .sparkle/ux-patterns.md directly)

This is advisory — shipping proceeds either way.
─────────────────────────────────────────────────────────────────────────
```

**Hard-Block (Opt-In).** If `sparkle-config.md` `## E2E` `e2e_required_for_archive: true` is set, AND no PASS E2E report exists for this task (check `.sparkle/e2e/e2e-<slug>.md` on the branch tip via `git show <task_branch>:.sparkle/e2e/e2e-<slug>.md` and read its `**Result**` field):

Display:
```
⚠️  e2e_required_for_archive is set to true in sparkle-config.md.

No PASS E2E report found for <slug> at .sparkle/e2e/e2e-<slug>.md.

Run /sparkle:verify e2e <slug> before shipping, OR set e2e_required_for_archive
to false in sparkle-config.md if you want to ship without E2E.
```

**STOP** — do not proceed to `land.pr`.

#### Futures Ledger (measurement, never a gate)

**Purpose**: append one structural reading for this task to `.sparkle/futures-ledger.md`,
and report any accumulated trend that has crossed a leverage threshold.

Every other gate in this workflow asks *does it work?* — TDD RED→GREEN, the test suite,
build and lint, the commit guard, code review, the phase gates, E2E. None asks **what did
shipping this cost the structure?** This step is that question. It is Kent Beck's
features-vs-futures split, and until now sparkle implemented only the left half.

**This step CANNOT fail the ship.** Both scripts exit 0 or 2 and never 1; a threshold
crossing is a finding, not a failure. That is deliberate: structural drift is not a defect
in the commit that carries it, and the first time a false positive blocked a ship is
the day the whole mechanism gets switched off — taking with it the only record that spans
months.

**Skip if**: the repo has no tracked source files the scanner recognises (the scan reports
`SOURCE_FILES=0`), or `git` is unavailable. Never skip because the reading looks bad.

```bash
# 1. Measure. --touched makes this task's production files the row's Hotspots, which is
#    what later makes "the same file, K close-outs running" answerable.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/structure-scan.sh <repoPath> \
     --touched "origin/<pr_target>...HEAD" > /tmp/sparkle-scan-<slug>.txt

# 2. Append + evaluate. Creates the ledger with its header on first use.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/futures-ledger.sh \
     <coreStateCheckout>/.sparkle/futures-ledger.md append <slug> /tmp/sparkle-scan-<slug>.txt
```

**Routing**: `futures-ledger.md` is **Core State** → it is written in the Core State target
checkout chosen in § Route Bookkeeping by Taxonomy Bucket, exactly like `completed/<slug>-closeout.md`. Baseline it from
`git show <metadata_branch>:.sparkle/futures-ledger.md` when it already exists.

**Append-only — never edit or delete a row**, including one you believe is wrong. The
series *is* the signal; a corrected row destroys the trend it was correcting. If a reading
is wrong, the fix is to fix the scanner and let the next reading show it.

**On a threshold crossing → open a ROADMAP ITEM, not a task.** Each crossing prints as
`THRESHOLD <id> | <suggested-feat-slug> | <what and why>`. For each one, create or update
`.sparkle/roadmap/<feat-slug>.md` (Core State, same routing as above) with `status:
proposed`, the threshold id, and the printed rationale verbatim.

**Do not open a task, and do not fix it now.** The entire point of a threshold is that it
fires when the fix has *become* worth doing — splitting a file at 340 lines is churn,
splitting it at 900 when four people are colliding in it is leverage. Routing it to
`roadmap/` puts it in front of a human at planning time instead of interrupting a build.
If a crossing repeats across several close-outs without being scheduled, that is information
about priorities, not a reason to escalate it into the current task.

Report the crossings in § Report below so the human sees them at the end of the ship.

#### Promote Structural Observations (advisory, never a gate)

**Purpose**: give the reflection document's `### Technical Debt & Future Work` section the
same promotion path `### Extractable Learnings` has had since v2 — read it, judge it, and
route what survives to `.sparkle/roadmap/` as `status: proposed`.

The Futures Ledger step above records the measurable half of what shipping cost the
structure and fires a threshold when a *trend* crosses a leverage point. It cannot see
**why** a seam is missing, and no scanner can. That half is written by the Reflection Agent
and, until now, was read by nothing — one file wrote the section and no file consumed it.
This step consumes it.

**Runs after the Futures Ledger step, and depends on it having run.** That order is what
lets the ledger's numbers and the reflection's reasons land in one roadmap item instead of
two.

**This step CANNOT fail the ship.** Same posture as the Futures Ledger, and for a stronger
reason: these items are taste. A blocking structure gate at the branch altitude would stall
shipping on an opinion, which is the one thing the no-override doctrine is *not* for. Gate
the guardrails; advise the plan.

**Skip if**: the reflection document has no `### Technical Debt & Future Work` section, or it
reads "None — no structural observations this task."

**Read and judge.** Read the section from `git show <task_branch>:.sparkle/reflection/<slug>-reflection.md` — the
same read the rules-extraction step makes for Extractable Learnings, so no second fetch.

For each item, apply the one judgment this step makes (**Tier 3 — it stays a judgment**; see
`${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md`):

```
Does the item name a FUTURE COST — something a named change will make
expensive, slow, or risky, and for whom?

NO  (it restates the code: "low cohesion", "tightly coupled", "duplication")
    → DO NOT PROMOTE. Leave it in the reflection document.
      Report it in § Report as not-promoted with the reason, so the gap is
      visible rather than silent.

YES → continue below.
```

Two competent reviewers can disagree about whether a cost is worth paying, which is why this
is not a check. They cannot disagree about whether a sentence names one at all — so if you
find yourself arguing the item's merits, you have already passed the test and should promote.

**Reuse the scan — do not re-derive it.** The facts are already measured. **Read
`/tmp/sparkle-scan-<slug>.txt` from the Futures Ledger step**; never re-run
`structure-scan.sh`, and never count lines, imports, or files by hand.

If the item names a production file that appears in the scan's `HOTSPOTS`, `LARGE_LIST`, or
`MAX_LINES_FILE`, quote that file's reading in the roadmap item verbatim (`MAX_LINES`,
`MAX_IMPORTS`, or the hotspot streak). If it names no file the scan knows, promote it with no
numbers — an unmeasurable observation is exactly what this section exists to carry, and
inventing a metric for it is worse than having none.

**Merge with this run's crossings, then route.**

```
FOR each promotable item:
    IF a crossing from the Futures Ledger step in THIS run covers the same file or seam:
        → DO NOT open a second item. Append the observation to that
          crossing's roadmap file under "## Why it matters", and report
          it in § Report as merged into <feat-slug>.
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
          created: <today>
          ---

          # <Title>

          ## Why it matters
          <the item verbatim — the cost it names is the content>

          ## Measurement
          <the scan reading, or "not measurable — structural
           observation from <slug>'s reflection">

          **Observed in**: <slug>
```

Write no `tasks:` graph. Scout splits the item (`/sparkle:roadmap feature scout`) when a human
schedules it — guessing a split here would put a plan nobody reviewed in front of the next
session as though it were approved.

**Do not open a task, and do not fix it now** — the same rule as a threshold crossing, for the
same reason. An observation promoted at ship time is an input to planning, not an
interruption of the ship that surfaced it.

**Routing**: `roadmap/<feat-slug>.md` is **Core State** → written in the Core State target
checkout chosen below, exactly like a Futures Ledger crossing. Report the promotions in
§ Report.

#### Mark Task Complete + Update Roadmap

These edits span both taxonomy buckets (routing applied below): the task file COMPLETE
marker is **Work-Specific** → feature branch; the roadmap feature status is **Core State**
→ Core State target. There is no registry file or progress log to update.

**Update Task File.** Update `tasks/<slug>.md` header:
```markdown
**Status**: COMPLETE
**Closed out**: .sparkle/completed/<slug>-closeout.md
**Completed**: [current date]
```

Close the ledger's `learn.rules-extract` and `land.archive` entries as they are
done, each with the `next` it hands to. `land.pr` closes once the PR
exists (below), and `land.worktree-clean` is `/sparkle:go cleanup`'s node, not this
command's.

**Update the Roadmap Feature's Status.** The task file's frontmatter names its feature (`feature: <feat-slug>`). The graph itself is not edited — the close-out document is what marks this task `done`:

- `roadmap/<feat-slug>.md` is **Core State** → it is written in the Core State target checkout (below). Baseline content from `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md`.
- Run `scripts/scout-ready.sh` on it, counting this task as done. Set the feature's frontmatter `status` to `complete` when every task in the graph is done, otherwise to `in_progress`. Skip the edit when the status already matches.
- **Routing**: when collapsed (`pr_target == metadata_branch`) this rides the feature branch + PR exactly as before. When split, it routes to `chore/sparkle-admin` so the status reaches `metadata_branch` — discovery reads roadmap completion from `metadata_branch`, so a feature-branch edit (which would land on `pr_target`/dev) would be invisible to it.

#### Route Bookkeeping by Taxonomy Bucket

This decides **where** the artifacts produced above are committed. Read `metadata_branch` and `pr_target` from `git show <metadata_branch>:.sparkle/sparkle-config.md`.

**Classify the writes (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Sparkle File Taxonomy):**
- **Work-Specific** → the feature branch (feature PR to `pr_target`): `tasks/<slug>.md` COMPLETE marker. The `creative/` and `reflection/` docs are already on the branch from earlier commands.
- **Core State** → `metadata_branch`: `completed/<slug>-closeout.md`, `_learned/**` consolidation, `futures-ledger.md` row plus any `roadmap/<feat>.md` a threshold crossing opened, any `roadmap/<feat>.md` a structural observation opened or appended to, `roadmap/<feat>.md` status.

```
IF pr_target == metadata_branch  (COLLAPSED — single-branch default):
    → Write ALL of the above in the active feature-branch checkout.
      Everything rides the one feature PR to pr_target (== metadata_branch).
      This is the legacy behavior — proceed to land.pr unchanged.

ELSE  (SPLIT — distinct pr_target such as dev):
    1. Work-Specific: ensure the tasks/<slug>.md COMPLETE marker is committed on
       the feature branch (it is pushed + PR'd in land.pr).
    2. Core State: write completed/<slug>-closeout.md, the _learned/** consolidation,
       the futures-ledger.md row (and any roadmap item a threshold crossing or a
       promoted structural observation opened or appended to),
       and the roadmap/<feat>.md status change onto chore/sparkle-admin using the
       Chore Branches and Worktrees flow (stash-around-checkout) in
       branch-routing.md. Baseline each Core State file from
       git show <metadata_branch>:.sparkle/... ; commit as one admin commit
       (e.g. "<slug>: close-out bookkeeping (status COMPLETE, learning consolidation)");
       push and open-or-extend the chore/sparkle-admin PR per the rolling-PR rules.
    3. If consolidation was mutating (merged/retired/expired/pruned _learned rules),
       carry the REVIEW callout + sparkle:learning-consolidation label on the ADMIN PR
       (that is the PR touching _learned/), not the feature PR.
```

**Reindex routing**: when the rules-index step runs `/sparkle:rules-index`, the index (`agent-rules-index.md`) is Core State — it lands wherever the `_learned/` edits did (feature branch when collapsed, `chore/sparkle-admin` when split).

---

### `land.pr` — Git Operations & Pull Request (TASK CLOSE-OUT ONLY - If Git Repository)

**ONLY for Mode B.** Skip for Phase Close-Outs (Mode A commits in its own step). This node handles the **feature PR to `pr_target`** (code + Work-Specific docs). The Core State admin PR, when split, was already pushed in `land.archive` § Route Bookkeeping by Taxonomy Bucket.

Open `land.pr` on the ledger — `--can-enter`, then append the entry with
`entered` set (`${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md`), **before** any of
the checks below. A HALT further down (missing commit, orphaned files, no `gh`, no
remote) must still leave this entry on the ledger — `entered` with no `completed` is
the interruption record, not an omission. Set `completed` and `next` only once the
PR exists (or the local-merge lands).

If not a git repository, close this entry now (`result: skipped_not_a_git_repo`) and
skip to § Report.

Read git config from `git show <metadata_branch>:.sparkle/sparkle-config.md`: `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`. Read the task header (the branch-tip state from `entry.branch-check`) for **Latest Commit** SHA, **Branch**, and **Worktree** path. If no commit SHA exists, display error and STOP:
```
⚠️  ERROR: No git commit found

Expected to find commit SHA in tasks/<slug>.md header Latest Commit field.
Cannot ship without a commit.

Please ensure /sparkle:build <slug> and /sparkle:reflect <slug> completed successfully.
```

**If git repository with commit:**

#### Orphaned Files Gate (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ship/orphaned-files-cleanup.md`

This file contains the mandatory safety gate: comprehensive checking for uncommitted changes (Case B), untracked files (Case C), stashed changes (Case D), and the worktree status display template. Shipping will NOT proceed until all work is either committed or explicitly discarded.

After the gate passes, **commit the Work-Specific edits to the feature branch** with a conventional message:
- **Collapsed** (`pr_target == metadata_branch`): commit the full close-out-doc/`_learned/`-consolidation/task-COMPLETE/roadmap-update set to the feature branch, e.g. `<slug>: close out task (status COMPLETE, learning consolidation)`.
- **Split**: the Core State edits (close-out doc, `_learned/`, roadmap status) were already committed + pushed to `chore/sparkle-admin` in `land.archive` § Route Bookkeeping by Taxonomy Bucket; here commit only the Work-Specific `tasks/<slug>.md` COMPLETE marker to the feature branch, e.g. `<slug>: mark task COMPLETE`.

#### Strategy Selection, then Push & PR OR Local Merge

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ship/merge-and-pr.md`

This file determines the archive strategy from `sparkle-config.md` (or asks the user if not configured), then follows one of two **mutually exclusive** paths per the routing rules in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`:

- **Strategy A (`push-and-pr`)**: Pushes the feature branch to remote and **opens the PR to `pr_target` — or extends the already-open PR** (the push auto-updates it; refresh the PR body). Push + PR ONLY — does NOT merge anything locally.
- **Strategy B (`local-merge`)**: Valid **only when the target branch is NOT in `protected_branches`** (solo projects). Merges the feature branch locally. Does NOT push or create a PR.

**Protected-branch override (invariant 5)**: if `archive_strategy` is `push-and-pr` **or the target branch is in `protected_branches`**, push + PR is the ONLY path — enforced by `hooks/protected-branch-guard.sh`. Never auto-merge the PR under any condition — the same hook also blocks `gh pr merge` unconditionally, no config lookup needed.

**PR CLI missing/unauthed (`gh`)**: HALT before PR creation, leave the branch pushed, print the branch URL so the user can open the PR manually. **No silent direct-commit fallback.**

#### PR Conventions

Title, body, labels, and callouts follow `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`. For this command specifically:

- **Title prefix**: `[sparkle:feature]` — e.g., `[sparkle:feature] fix-auth-null-pointer: <task description>`
- **Labels**: `sparkle:feature`; add `sparkle:learning-consolidation` if rules consolidation changed `_learned/` files
- **Body**: § 1.2's three sections (`Intent` → `Story` → `Verification`), § 2.1's `Where it deviated` (mandatory here because Sparkle's artifacts make it derivable), and the **trust package** (§ 2.7) — a generated one-screen evidence section assembled per `${CLAUDE_PLUGIN_ROOT}/context/ship/trust-package.md` from the task file's `## Trust Ledger`, the E2E report, and the reflection. It transcribes and cites; it computes nothing.
- **Mutating callout**: add the `REVIEW: mutating change` line if rules consolidation merged/retired/expired/pruned rules. The callout is a line in the body, not a `## Risk Class` section — § 1.3 bans header-line risk declarations
- **The body is gated, not trusted**: `context/ship/merge-and-pr.md`'s PR-creation step runs `scripts/pr-body-guard.sh --require-trust-package` over the composed body (the flag adds the B4 trust-package check — it is mode selection, not an override) and `gh` publishes that same file via `--body-file`. A failing body is fixed and re-checked; there is no `--skip-body-check` and no unchecked-publish path

---

### `land.worktree-clean` — Worktree (TASK CLOSE-OUT ONLY)

**If Strategy A (`push-and-pr`)**: the worktree and feature branch **stay in place** — the PR is open and review may require follow-up commits. Cleanup is automatic and owned by `/sparkle:go cleanup`, not this command: **when the PR merges, sparkle removes the worktree and prunes at the next discovery** (spec §10). Display:

```
ℹ️  Worktree and branch preserved for the open PR.
   They are auto-removed at the first sparkle discovery after the PR merges.

   Manual cleanup (if needed sooner): /sparkle:go cleanup
   or: git worktree remove <worktree-path> && git worktree prune
```

**If Strategy B (`local-merge`, non-protected target only)**: clean up now.

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/ship/worktree-cleanup.md`

This file contains: final safety verification before worktree removal, worktree removal, feature branch deletion (merged branches only), and worktree pruning.

---

### Report

**Mode B output (push-and-pr):**
```
TASK SHIPPED

Task: <slug>                            Status: COMPLETE (on PR)
Close-out: .sparkle/completed/<slug>-closeout.md
Learning consolidation: [N] rules updated / [M] merged or retired
Futures ledger: health [N] ([+/-N] since last close-out)
Feature PR: [PR URL]  →  [pr_target]   (code + work-specific docs)
[SPLIT ONLY] Admin PR: [URL] → [metadata_branch] (bookkeeping)
Worktree: preserved; auto-removed at next discovery after merge

(Omit the Admin PR line when collapsed — everything rode the feature PR.)

[When the Futures Ledger step reported one or more crossings, list them here — verbatim, one per
line, followed by the roadmap item each was written to. They are findings for planning
time, not blockers; the ship has already succeeded by the time this prints.]

  ⚑ THRESHOLD <id> — <what and why>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)

[When the Promote Structural Observations step promoted or declined anything, list it here.
Promotions are findings for planning time, same as a crossing. A declined item is printed
too — the reflection wrote it and nobody would otherwise learn it went nowhere.]

  ⚑ PROMOTED — <the observation's future cost, one line>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)
      [or: → merged into .sparkle/roadmap/<feat-slug>.md (THRESHOLD <id> this run)]
  ⚑ NOT PROMOTED — <the observation, one line>
      names a code smell, not a future cost — left in the reflection document

Next likely: merge the PR(s), then /sparkle:task or /sparkle:plan for the next item
```

**Mode B output (local-merge):**
```
Task <slug> Shipped Successfully
Close-out: .sparkle/completed/<slug>-closeout.md
Merged into [target branch] locally; worktree cleaned up.

Next likely: /sparkle:task or /sparkle:plan for the next item
```

---

## Usage

```
/sparkle:ship <slug>           # Auto-detect mode based on task status
```

The command will automatically determine whether to do a phase close-out or a full task ship based on the Implementation Roadmap in the task file (read from the feature branch tip).
