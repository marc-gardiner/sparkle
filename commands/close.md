---
description: Close out the finished task, promote what it taught, and open the PR
argument-hint: <slug>
---

# CLOSE Command - Close Out a Task (Close-Out + PR)

Creates the close-out document, marks the task COMPLETE, **opens or extends the task branch's PR to `pr_target`**, and **proposes what the task taught as learned rules on the rolling learning PR** (`sparkle/learning`, never the task PR). Close is where in-flight work becomes a reviewable PR — nothing is ever merged directly into a protected branch. It is the last of the four stages (`spec -> build -> verify -> close`), and the close-out document it writes is what the plan view reads as "done".

> **Name**: `close` writes the close-out document and opens the PR but never merges, and its name matches its stage. The `.sparkle/` vocabulary keeps it: `.sparkle/completed/`, "close-out doc", and the "Phase Close-Out" / "Task Close-Out" mode names.

**Where close's writes land** (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Sparkle File Taxonomy):
- **Work-Specific** (`tasks/<slug>.md` COMPLETE marker + the `design/` / `reflection/` docs already on the branch): rides the active `<type>/<slug>` branch → **task PR to `pr_target`**, alongside the code.
- **Core State bookkeeping** (`completed/<slug>-closeout.md`, `futures-ledger.md`, `roadmap/<feat>` status): flows to **`metadata_branch`**. Collapsed (`pr_target == metadata_branch`, the default), it rides the task PR. Split (a distinct `dev`), it goes on the rolling **`sparkle/admin`** PR.
- **Learning** (`_learned/**`, `agent-rules-index.md`, `completed/<slug>-sparkle-findings.md`): always the rolling **`sparkle/learning`** PR to `metadata_branch`, collapsed or split (`${CLAUDE_PLUGIN_ROOT}/context/learning.md`). A rule takes effect only when that PR merges.

---

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`**, then
run the close-out, the PR and the learning step, in that order.
Deltas for this command:

- Slug resolution requires a slug: `Usage: /sparkle:close <slug>`. The
  branch is `<type>/<slug>`.
- The branch sync runs — close works on an existing branch.
- The phase gate executes the **Phase Gate: /sparkle:close** section of
  `phase-gates.md` plus any Reference Integrity Checks
  (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`). For a
  Task Close-Out (Mode B) that includes verifying the capture exists and verify ran (or was dropped with a reason).

**Mode A does not finish the task.** A phase close-out is bookkeeping inside the
phase loop; only Mode B runs the close-out, the PR and the learning step.

---

## ⚠️ DATA SAFETY GUARANTEE

**This command includes mandatory safety checks to prevent data loss.**

Before any push, PR, or worktree operation:
1. **The PR § Orphaned Files Gate**: Comprehensive check for uncommitted changes, untracked files, and stashes
2. **Worktree cleanup**: Final verification before any worktree removal (local-merge mode only)

These checks are blocking gates: closing does not proceed until all work is either:
- ✅ Committed to git (preserved forever)
- ✅ Explicitly discarded by user (with confirmation)

**The command never force-removes a worktree with uncommitted changes and never merges locally into a protected branch**, because either one can destroy work that exists nowhere else.

---

This command has two modes:

## Mode A: Phase Close-Out (Optional - for complex phases)
Closes out a single implementation phase (e.g., Phase 1: Foundation) when that phase is complete but the overall task continues.

**When to use:**
- After completing a major implementation phase
- Task has multiple implementation phases remaining (rare: Scout sizes a task to one session)

**Creates:**
- `.sparkle/completed/<slug>-phase[N]-closeout.md` (committed to the active task branch — no PR yet)

**Does NOT:**
- Mark task as COMPLETE
- Open or extend the PR

---

## Mode B: Task Close-Out (every task)
Closes out the ENTIRE task after all implementation phases and verify are complete, then opens the PR.

**When to use:**
- After `/sparkle:verify` completes (it writes the capture as its last step)
- When ALL implementation phases are complete
- Ready to close out the task completely

**Creates:**
- `.sparkle/completed/<slug>-closeout.md`

**Updates — routed by taxonomy bucket:**
- `.sparkle/tasks/<slug>.md` (Work-Specific) — header status to COMPLETE → rides the task branch → task PR to `pr_target`
- `.sparkle/roadmap/<feat-slug>.md` (Core State) — Feature status update (if linked) → `metadata_branch` (via `sparkle/admin` when split; rides the task branch when collapsed)

**Then:** push the task branch and **open or extend the PR to `pr_target`**; when split, also commit the Core State bookkeeping onto `sparkle/admin` (the close-out § Route Bookkeeping by Taxonomy Bucket). Last, the learning step proposes the capture's learnings as `_learned/` rules, and commits `.sparkle/completed/<slug>-sparkle-findings.md`, on the rolling `sparkle/learning` PR (§ The learning step).

---

## Sparkle Integration

**Reads (via `git show`: reads come from branches, never from a working tree other than files this command writes):**
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/tasks/<slug>.md` - Task details, Implementation Roadmap, git workspace info (post-rebase tip), and the `## Trust Ledger` blocks the trust package (`context/pr-conventions.md § The trust package`) is assembled from
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/reflection/<slug>-capture.md` - The capture `/sparkle:verify` wrote, incl. Extractable Learnings (the learning step) and Technical Debt & Future Work (§ Promote Structural Observations) (for task close-out)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/reflection/<slug>-reflection.md` - The reflection, only if `/sparkle:reflect` was run (`git ls-tree` first; absence is not an error). Its Technical Debt & Future Work, in addition to the capture's. Not its Extractable Learnings: `/sparkle:reflect` proposed those on the learning PR itself
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/reflection/<slug>-phase[N]-reflection.md` - Phase reflection (for phase close-out, if it exists)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/design/<slug>-*.md` - Design decision documents (list via `git ls-tree <type>/<slug> .sparkle/design/`)
- `git log <pr_target>..<type>/<slug>` - Phase completion timeline (the task branch's base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, this equals `<metadata_branch>..<type>/<slug>`)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, `pr_target`, `close_strategy`

**Branch routing**: Work-Specific writes ride the active `<type>/<slug>` branch → task PR to `pr_target`; Core State bookkeeping routes to `metadata_branch` (via `sparkle/admin` when `pr_target != metadata_branch`, else it rides the task branch); learning goes on `sparkle/learning` either way. Follow the auto-branching sequence and § Sparkle File Taxonomy in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (the protected-branch rule). No auto-merge under any condition.

## Prerequisites

**For Phase Close-Out:**
- Implementation phase complete
- Optional: Phase reflection document

**For Task Close-Out:**
- ALL implementation phases complete
- `/sparkle:verify` completed, or was dropped with a reason (the phase gate checks both)
- The capture exists at `.sparkle/reflection/<slug>-capture.md` on the task branch tip. A reflection from `/sparkle:reflect` is optional and does not replace it

## Load Close-Out Context

Read `${CLAUDE_PLUGIN_ROOT}/context/stages/closeout.md` — the close-out steps and template, the
same for every task. Every task is closed out: the close-out document reaching the metadata branch
is what marks the task `done` in its feature's graph.

## Determine Close-Out Mode

From the task state read at the checkout:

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

**ELSE IF** all implementation phases are complete AND the capture exists:
   ```
   → This is a TASK CLOSE-OUT (Mode B)
   → Close out the entire task
   → Mark task COMPLETE in tasks/<slug>.md (on the task branch)
   → Open or extend the PR to pr_target
   ```

**ELSE**:
   ```
   -> The task is not ready to close: a phase is not built, or the capture is missing. [cannot close yet]
   -> Fix: /sparkle:build <slug> for the phases left, then /sparkle:verify <slug> once they are all built
   ```

---

## Mode A: Phase Close-Out

Does not finish the task — bookkeeping inside the phase loop.

1. **Identify Phase**
   - Determine which phase number was just completed
   - Get phase name and scope from the task state read at the checkout

2. **Load Close-Out Context**
   - Load `${CLAUDE_PLUGIN_ROOT}/context/stages/closeout.md`

3. **Create Phase Close-Out**
   - Follow close-out template for the specific phase
   - Save as `.sparkle/completed/<slug>-phase[N]-closeout.md` in the active task checkout
   - Document: phase goals, implementation, tests, lessons learned

4. **Commit to the Task Branch**
   - Phase close-outs ride the active `<type>/<slug>` branch like `/sparkle:build` commits — no PR yet
   - **DO NOT** mark task complete; **DO NOT** update task status to COMPLETE
   - (Phase-completion narrative lives in git history — there is no progress log to update)

5. **Report**
   ```
   <slug> · phase [N] close-out done
   Close-out: .sparkle/completed/<slug>-phase[N]-closeout.md

   Next likely: /sparkle:build <slug> (in a fresh session: earlier steps' context adds cost; continue with Phase [N+1])
   ```

---

## Mode B: Task Close-Out

1. **Verify Prerequisites** — all implementation phases complete, the capture exists on the branch tip. If not, return an error with guidance.
2. **Load Close-Out Context** — `context/stages/closeout.md`.
3. **The close-out** — write the close-out doc, run the freshness/futures-ledger/structural-observation checks, mark the task COMPLETE, update the roadmap, and route Core State bookkeeping by taxonomy bucket. See below.
4. **The PR** — the mandatory safety gate, then push and open/extend the PR (or local-merge, for non-protected solo targets). See below.
5. **The learning step** — propose the capture's learnings as rules, with the Sparkle findings file, on the rolling learning PR. See below.
6. **Cleanup** — runs on its own, with no prompt in the common case: the worktree is kept for the open PR, or removed in local-merge mode. See below.
7. **Report** — see below; ends with `Next likely:`.

---

### The close-out — Close-Out Docs, Freshness Checks, Futures Ledger, Mark Complete, Route Bookkeeping (TASK CLOSE-OUT ONLY)

#### Create Task Close-Out

- Follow the close-out template in `context/stages/closeout.md`
- Include ALL phases from Implementation Roadmap
- Run `scripts/closeout-usage.sh` as `context/stages/closeout.md § Write the close-out` shows and paste its six lines into `## Metadata` unchanged (models, tokens used, peak context, Scout's estimate and measurement, and which sessions were counted)
- Run `scripts/scout-misses.sh` on it as the same section shows, and keep its `Overrun check:` lines for § Report. It warns and the close carries on
- End it with a `## Close` section for the facts § Report does not print. Its lines are
  `Futures ledger: <N> reading(s), <K> threshold(s) crossed` (written once the Futures Ledger step
  below has run, before the commit) and, when the close strategy is `push-and-pr`,
  `Worktree: kept for the open PR; removed at the next discovery after it merges`
- Save as `.sparkle/completed/<slug>-closeout.md` — **Core State**, written in the Core State target checkout (§ Route Bookkeeping by Taxonomy Bucket below): the task branch when collapsed, else `sparkle/admin`

#### ux-patterns.md Freshness Check (soft warning)

**Skip if** `.sparkle/ux-patterns.md` does not exist on `metadata_branch` (the project has not
opted in to E2E). Otherwise read and run
`${CLAUDE_PLUGIN_ROOT}/context/close/ux-patterns-freshness.md`: it checks whether this task
touched UI files and, if so, prints an advisory. It never blocks the close.

#### Futures Ledger (measurement, never a gate)

**Purpose**: append one structural reading for this task to `.sparkle/futures-ledger.md`,
and report any accumulated trend that has crossed a leverage threshold.

Every other gate asks *does it work?*; this step asks **what did this change cost the
structure?**

**This step CANNOT fail the close.** Both scripts exit 0 or 2 and never 1; a threshold
crossing is a finding, not a failure.

**Skip if**: the repo has no tracked source files the scanner recognises (the scan reports
`SOURCE_FILES=0`), or `git` is unavailable. Never skip because the reading looks bad.

```bash
# 1. Measure. --touched makes this task's production files the row's Hotspots, which is
#    what later makes "the same file, K close-outs running" answerable.
SCAN=$(mktemp "${TMPDIR:-/tmp}/sparkle-scan.XXXXXX")   # keep this path: the structural-observations step reads it
bash ${CLAUDE_PLUGIN_ROOT}/scripts/structure-scan.sh <repoPath> \
     --touched "origin/<pr_target>...HEAD" > "$SCAN"

# 2. Append + evaluate. Creates the ledger with its header on first use.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/futures-ledger.sh \
     <coreStateCheckout>/.sparkle/futures-ledger.md append <slug> "$SCAN"
```

**Routing**: `futures-ledger.md` is **Core State** → it is written in the Core State target
checkout chosen in § Route Bookkeeping by Taxonomy Bucket, exactly like `completed/<slug>-closeout.md`. Baseline it from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/futures-ledger.md` when it already exists.

**Append-only — never edit or delete a row**, including one you believe is wrong. The
series *is* the signal; a corrected row destroys the trend it was correcting. If a reading
is wrong, the fix is to fix the scanner and let the next reading show it.

**On a threshold crossing → open a ROADMAP ITEM, not a task.** Each crossing prints as
`THRESHOLD <id> | <suggested-feat-slug> | <what and why>`. For each one, create or update
`.sparkle/roadmap/<feat-slug>.md` (Core State, same routing as above) with `status:
proposed`, the threshold id, and the printed rationale verbatim.

**Do not open a task, and do not fix it now.** A threshold fires when the fix has *become*
worth doing; `roadmap/` puts it in front of a human at planning time instead of interrupting
the close. A crossing that repeats unscheduled is information about priorities, not a reason
to escalate it into the current task.

Report the crossings in § Report below so the human sees them at the end of the close.

#### Promote Structural Observations (advisory, never a gate)

Runs after the Futures Ledger step. **Skip if** neither the capture nor a reflection has a
`### Technical Debt & Future Work` section, or it reads "None — no structural observations this
task." Otherwise read and run `${CLAUDE_PLUGIN_ROOT}/context/close/structural-observations.md`:
it judges each item and routes what names a future cost to `.sparkle/roadmap/` as
`status: proposed`. It never fails the close.

#### Keep Doc Mismatches (advisory, never a gate)

Runs after the structural observations. **Skip if** no `DOC MISMATCH:` line came back from the TDD
agent for this task. Build copies them into each phase's Trust Ledger block (`doc_mismatch:`),
so collect them from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md` § Trust Ledger, every
phase. Add one bullet per `doc_mismatch:` line to
`.sparkle/roadmap/doc-drift.md`, creating the file when it is absent, in the shape of
`context/ignite/brownfield-exploration.md § Doc mismatches become one tracked item` (one `proposed` item).
Copy the line's text into the bullet as the ledger has it, because the check below looks for that
text. Skip a line whose text the file already holds or a human marked `dismissed:`, and edit
none of the documents. Then prove every line arrived:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/doc-drift-check.sh <the task file read above> .sparkle/roadmap/doc-drift.md
```

It prints `MISSING: <text>` for each line the file lacks and exits 1: add those bullets and run it
again. It never fails the close: a line you cannot add goes in § Report instead.

#### Mark Task Complete + Update Roadmap

These edits span both taxonomy buckets (routing applied below): the task file COMPLETE
marker is **Work-Specific** → task branch; the roadmap feature status is **Core State**
→ Core State target. There is no registry file or progress log to update.

**Update Task File.** Update `tasks/<slug>.md` header:
```markdown
**Status**: COMPLETE
**Closed out**: .sparkle/completed/<slug>-closeout.md
**Completed**: [current date]
```

**Update the Roadmap Feature's Status.** The task file's frontmatter names its feature (`feature: <feat-slug>`). The graph itself is not edited — the close-out document is what marks this task `done`:

- `roadmap/<feat-slug>.md` is **Core State** → it is written in the Core State target checkout (below). Baseline content from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md`.
- Run `scripts/scout-ready.sh` on it, counting this task as done. Set the feature's frontmatter `status` to `complete` when every task in the graph is done, otherwise to `in_progress`. Skip the edit when the status already matches.
- That `status` line is the only edit; leave the measured numbers as Scout wrote them (`scripts/closeout-usage.sh` reports them as Scout's). Do not run `scripts/scout-graph-check.sh` on the graph: it is Scout's plan-time gate, and its `measured` check compares those numbers with the code as it is now, which this task has changed, so it fails on a finished task by design. `scripts/scout-ready.sh` above is the check this step needs.
- **Routing**: when collapsed (`pr_target == metadata_branch`) this rides the task branch + PR exactly as before. When split, it routes to `sparkle/admin` so the status reaches `metadata_branch` — discovery reads roadmap completion from `metadata_branch`, so a task-branch edit (which would land on `pr_target`/dev) would be invisible to it.

#### Route Bookkeeping by Taxonomy Bucket

This decides **where** the artifacts produced above are committed. Read `metadata_branch` and `pr_target` from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md`.

**Classify the writes (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Sparkle File Taxonomy):**
- **Work-Specific** → the task branch (task PR to `pr_target`): `tasks/<slug>.md` COMPLETE marker. The `design/` and `reflection/` docs are already on the branch from earlier commands.
- **Core State** → `metadata_branch`: `completed/<slug>-closeout.md`, `futures-ledger.md` row plus any `roadmap/<feat>.md` a threshold crossing opened, any `roadmap/<feat>.md` a structural observation opened or appended to, `roadmap/doc-drift.md` when doc mismatches were kept, `roadmap/<feat>.md` status.
- Not here: `_learned/**`, `agent-rules-index.md` and `completed/<slug>-sparkle-findings.md` go on `sparkle/learning` in § The learning step, collapsed or split.

```
IF pr_target == metadata_branch  (COLLAPSED — single-branch default):
    → Write ALL of the above in the active task-branch checkout.
      It rides the one task PR to pr_target (== metadata_branch); proceed to the PR step.

ELSE  (SPLIT — distinct pr_target such as dev):
    1. Work-Specific: ensure the tasks/<slug>.md COMPLETE marker is committed on
       the task branch (it is pushed + PR'd in the PR step).
    2. Core State: write completed/<slug>-closeout.md,
       the futures-ledger.md row (and any roadmap item a threshold crossing or a
       promoted structural observation opened or appended to, and `roadmap/doc-drift.md`),
       and the roadmap/<feat>.md status change onto sparkle/admin using the
       Sparkle's Own Branches and Worktrees flow (stash-around-checkout) in
       branch-routing.md. Baseline each Core State file from
       bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/... ; commit as one admin commit
       (e.g. "<slug>: close-out bookkeeping (status COMPLETE)");
       push and open-or-extend the sparkle/admin PR per the rolling-PR rules.
```

---

### The PR — Git Operations & Pull Request (TASK CLOSE-OUT ONLY - If Git Repository)

**ONLY for Mode B.** Skip for Phase Close-Outs (Mode A commits in its own step). This step handles the **task PR to `pr_target`** (code + Work-Specific docs). The Core State admin PR, when split, was already pushed in the close-out § Route Bookkeeping by Taxonomy Bucket.

If not a git repository, skip to § Report.

Read git config from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md`: `metadata_branch`, `protected_branches`, `pr_target`, `close_strategy`. Read the task header (the branch-tip state from the checkout) for **Branch** and **Worktree** path. The commit to close is the tip of the task branch (`git rev-parse <branch>`); the header carries no commit field, so a task with no commits ahead of its base stops here:
```
There are no commits on <branch> ahead of <base>, so there is nothing to close. [no commits to close]
Fix: /sparkle:build <slug>, then /sparkle:verify <slug>
```

**If git repository with commit:**

#### Orphaned Files Gate

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/close/orphaned-files-cleanup.md`

This file contains the safety gate: checks for uncommitted changes (Case B), untracked files (Case C), stashed changes (Case D), and the worktree status display template. Closing does not proceed until all work is either committed or explicitly discarded, so nothing is lost when the worktree is removed.

After the gate passes, **commit the Work-Specific edits to the task branch** with a conventional message:
- **Collapsed** (`pr_target == metadata_branch`): commit the full close-out-doc/futures-ledger/task-COMPLETE/roadmap-update set to the task branch, e.g. `<slug>: close out task (status COMPLETE)`. No `_learned/` file is in it: rules go on the learning PR.
- **Split**: the Core State edits (close-out doc, futures ledger, roadmap status) were already committed + pushed to `sparkle/admin` in the close-out § Route Bookkeeping by Taxonomy Bucket; here commit only the Work-Specific `tasks/<slug>.md` COMPLETE marker to the task branch, e.g. `<slug>: mark task COMPLETE`.

#### Strategy Selection, then Push & PR OR Local Merge

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/close/merge-and-pr.md`

This file determines the close strategy from `sparkle-config.md` (or asks the user if not configured), then follows one of two **mutually exclusive** paths per the routing rules in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`:

- **Push and PR (`push-and-pr`)**: Pushes the task branch to remote and **opens the PR to `pr_target` — or extends the already-open PR** (the push auto-updates it; refresh the PR body). Push + PR ONLY — does NOT merge anything locally.
- **Local merge (`local-merge`)**: Valid **only when the target branch is NOT in `protected_branches`** (solo projects). Merges the task branch locally. Does NOT push or create a PR.

**Protected-branch override (the protected-branch rule)**: if `close_strategy` is `push-and-pr` **or the target branch is in `protected_branches`**, push + PR is the ONLY path — enforced by `hooks/protected-branch-guard.sh`. Never auto-merge the PR under any condition — the same hook also blocks `gh pr merge` unconditionally, no config lookup needed.

**PR CLI missing/unauthed (`gh`)**: HALT before PR creation and leave the branch pushed. Show `The PR was not opened because gh is missing or not signed in. [gh unavailable]`, the branch URL, and `Fix: gh auth login, then run /sparkle:close <slug> again` (or open the PR by hand from that URL). **No silent direct-commit fallback.**

#### PR Conventions

Title, body, labels, and callouts follow `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`. For this command specifically:

- **Title**: the project's own commit style, per `context/pr-conventions.md § Titles` (e.g. `fix(auth): <task description>` in a Conventional Commits project whose history uses an `auth` scope, or `fix: <task description>` when none fits)
- **Labels**: `sparkle:feature`
- **Body**: the three sections of `context/pr-conventions.md § The PR body` (`Intent` → `Story` → `Verification`, which on a Sparkle PR points at the trust package, see `context/pr-conventions.md § Beats that gain a link or citation`), the beat of `context/pr-conventions.md § Where it deviated` (mandatory here because Sparkle's artifacts make it derivable, and opening with lines `phase-approval-check.sh --deviations` prints from the task file), and the **trust package** (`context/pr-conventions.md § The trust package`) — a generated one-screen evidence section assembled per `${CLAUDE_PLUGIN_ROOT}/context/close/trust-package.md` from the task file's `## Trust Ledger`, the E2E report, and the reflection. It transcribes and cites; it computes nothing.
- **The body is gated, not trusted**: `context/close/merge-and-pr.md`'s PR-creation step runs `scripts/pr-body-guard.sh --require-trust-package --task <the task file>` over the composed body (the flags add the `trust-package` check and the `deviations` check that `Where it deviated` carries the task file's deviation lines — they are mode selection, not overrides) and `gh` publishes that same file via `--body-file`. A failing body is fixed and re-checked; there is no `--skip-body-check` and no unchecked-publish path

---

### The learning step — Propose Learned Rules (TASK CLOSE-OUT ONLY)

Read and run `${CLAUDE_PLUGIN_ROOT}/context/learning.md` with the **capture** as its document. It
runs after § The PR, once the task branch is committed and pushed (whether or not `gh` could open
the PR), so the checkout it switches is clean. It turns the capture's Extractable Learnings into
proposed `_learned/` rules, rebuilds the rules index, writes the Sparkle findings file
(`.sparkle/completed/<slug>-sparkle-findings.md`), and commits all three on the rolling
`sparkle/learning` PR to `metadata_branch`, never on the task PR. A rule takes effect only
when that PR merges. Keep the lines `context/learning.md § What the command gets back` hands back for § Report.

---

### Cleanup — runs on its own, last (TASK CLOSE-OUT ONLY)

No separate command starts this and the human decides nothing in the common case. Orphan
handling and worktree cleanup are the end of `/sparkle:close`, not steps someone has to remember:

1. **Orphaned files.** The gate in § The PR already ran before the push
   (`${CLAUDE_PLUGIN_ROOT}/context/close/orphaned-files-cleanup.md`). It stays ahead of the push
   because it protects work that a push or a removal would lose. A clean worktree passes in one
   line; unsaved work stops the close until it is committed or explicitly discarded.
2. **Worktree and branch**, per `${CLAUDE_PLUGIN_ROOT}/context/close/worktree-cleanup.md`:
   - **Push and PR (`push-and-pr`)**: both **stay** — the PR is open and review may need follow-up
     commits. They are removed at the first sparkle discovery after the PR merges
     (`git worktree remove` and `git branch -d` do it sooner). The notice that file shows is not
     printed: its one line is in the close-out's `## Close` section.
   - **Local merge (`local-merge`, non-protected target only)**: the file's final safety check
     runs, then the worktree is removed, the merged branch is deleted and worktrees are pruned.
     Never `--force`.

---

### Report

The report leads with what the person does next, then what needs a decision, then one line on
what to run after that. Everything else is in the close-out file, not here.

**Merge next.** Ask the plan view which closed tasks wait on a merge, the way `/sparkle:go` does
(`commands/go.md` § `status`), from the feature file as it is on `<metadata_branch>`:

```bash
GRAPH=$(mktemp "${TMPDIR:-/tmp}/sparkle-graph.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md > "$GRAPH" || { rm -f "$GRAPH"; exit 1; }
bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> --base origin/<pr_target> "$GRAPH"
```

Its `merge <slug> unblocks <slug,slug,...>` lines are the order to merge the task PRs in, most
waiting tasks first. Print one numbered line for each, in that order, with the task's PR link and
what it unblocks. This task's PR is one of them when something waits on it; when nothing does (or
the task is in no graph, or the bookkeeping went to the admin branch and the plan view still reads
the task as in progress), print its PR after the others with no `unblocks`. Then, in this order, the
admin PR (split only) and the learning PR. Three separate PRs stay three lines.

**Mode B output (push-and-pr):**
```
<slug> · close done

Merge next:
  1. [Task PR URL] → [pr_target]   unblocks <slug,slug>
  2. [SPLIT ONLY] [Admin PR URL] → [metadata_branch]   bookkeeping
  3. [The learning PR line the learning step handed back, verbatim, and the line saying when its
     rules reach other tasks (plus, split only, the line about <pr_target>)]

[The Overrun check lines from scripts/scout-misses.sh, verbatim. A miss is a finding for the human,
who decides whether to re-plan or re-scout; the close has already succeeded.]

[The Sparkle findings line the learning step handed back, verbatim.]

[When the Futures Ledger step reported one or more crossings, list them here — verbatim, one per
line, followed by the roadmap item each was written to. They are findings for planning
time, not blockers; the close has already succeeded by the time this prints.]

  ⚑ THRESHOLD <id> — <what and why>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)

[When the Promote Structural Observations step promoted or declined anything, list it here.
Promotions are findings for planning time, same as a crossing. A declined item is printed
too — the capture wrote it and nobody would otherwise learn it went nowhere.]

  ⚑ PROMOTED — <the observation's future cost, one line>
    → roadmap item: .sparkle/roadmap/<feat-slug>.md (status: proposed)
      [or: → merged into .sparkle/roadmap/<feat-slug>.md (THRESHOLD <id> this run)]
  ⚑ NOT PROMOTED — <the observation, one line>
      names a code smell, not a future cost — left in the capture

Next likely: merge the PR(s), then /sparkle:build or /sparkle:spec for the next item, in a fresh session: earlier steps' context adds cost
```

**Mode B output (local-merge):** there is no task PR to merge, so Merge next holds only the
learning PR. The same trim applies.
```
<slug> · close done

Merge next:
  1. [The learning PR line the learning step handed back, verbatim, and the line saying when its
     rules reach other tasks]

[The Overrun check lines from scripts/scout-misses.sh, verbatim.]

[The Sparkle findings line the learning step handed back, verbatim.]

Next likely: /sparkle:build or /sparkle:spec for the next item, in a fresh session: earlier steps' context adds cost
```

The close-out path, the futures-ledger counts and the worktree notice are not printed: the
close-out file carries them (§ Create Task Close-Out).

---

## Usage

```
/sparkle:close <slug>           # Auto-detect mode based on task status
```

The command will automatically determine whether to do a phase close-out or a spec task close-out based on the Implementation Roadmap in the task file (read from the task branch tip).
