---
description: Fix a bug or make a change — Scout sizes it first, and a small one runs straight through
argument-hint: [request | task-slug] [--slug <slug>] [--full]
---

# TASK Command - Start Work

Two ways in, one command:

- **`/sparkle:task "<request>"`** — a new request. Scout reads the code and splits it into a
  graph of session-sized tasks (`${CLAUDE_PLUGIN_ROOT}/context/scout.md`), a human approves the
  graph, and it is saved in the roadmap feature file. If the graph is one `fast` task, this
  command carries straight on and does it, so a one-file fix is still one command.
- **`/sparkle:task <task-slug>`** — start a `fast` task from an approved graph. A `full` task
  starts at `/sparkle:plan <task-slug>` instead.

There are no complexity levels. Whether a task takes the fast path is its `route` field, which
Scout set from the measured size and the human approved.

---

## Fast Path (the default for a `fast` task)

A `fast` task runs a **collapsed pipeline by default** — the full 11-step build
gauntlet is overkill for a one-file fix. The fast path:

- **Lazy/cached discovery** — use the short-TTL discovery cache (per
  `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Async / Cached Discovery) instead
  of a synchronous fetch; `--fresh` forces a fetch.
- **One TDD agent** (`${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`) — writes
  tests (RED) and implements (GREEN) in one context.
- **One affected-test run** (`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`)
  — no test batching, no parallel groups.
- **One spec check, when the project has a universe** — `scripts/spec-gate.sh`, a single
  command rather than an agent (Step 5 below). The fast path skips the build verifier,
  so without this a fast-path change would be the one route past the spec gate
  (ROADMAP.md Phase 18a; Marc's ruling 2026-09-27, option B).
- **No creative, no phase-gate machinery.**

`--full` runs the complete `/sparkle:build` pipeline instead (batching, full-suite
integration verification, code review, documentation).

**Invariants preserved (safety, not ceremony):** the fast path STILL runs the
clean-tree gate, protected-branch routing, and re-validates the live branch tip
before any write — exactly as the full pipeline does. The fast path drops
ceremony, never safety.

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
enter `spec.intake`. Deltas for this command:

- `entry.discovery-check` serves from the short-TTL cache on the fast
  path (`discovery.md` § Async / Cached Discovery) rather than fetching;
  `--fresh` forces a fetch, and the live branch tip is re-validated before any
  write regardless (P2-3 hard guard). `--offline` skips the fetch with a
  `WARNING: cached refs only` banner. The index supplies the in-flight slugs the
  collision check in Step 3 needs.
- `entry.slug-check` **skips** — `skip_when: invocation_names_no_work_item`.
  For a new request the argument is a description, not a slug; for a task slug the
  task file does not exist yet. Either way `spec.intake` is where the work item comes
  into existence, so resolving it is this command's own work (Steps 1-3).
- `entry.sync-check` **skips** — `skip_when: branch_not_behind_its_base`. There
  is no prior branch to be behind.
- `entry.phase-gate` **skips** — `skip_when: command_has_no_phase_gate`.
  `/sparkle:task` has no Phase Gate section (the item has no ledger yet).

Pass any subagent only its minimal projection of the discovery index
(`discovery.md` § Minimal Projection).

---

## Sparkle Integration

**Reads from:**
- `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` — Scout's graph; a task slug's entry (route, files, goal)
- Discovery index — in-flight `task/*`/`feature/*` branches and their slugs (creation-time collision check)
- `git ls-tree <metadata_branch> .sparkle/tasks/` — completed/baseline task registry (v2 has no registry file; the per-task files are the registry)
- `git show <metadata_branch>:.sparkle/sparkle-config.md` — `metadata_branch`, `protected_branches`
- `git show <metadata_branch>:.sparkle/technology.md` — development commands (if needed)

All baseline/completed Sparkle state is read via `git show <metadata_branch>:.sparkle/...`; in-flight task state via `git show <branch>:.sparkle/tasks/<slug>.md` (invariant 6). The new task file this command creates on the routed `task/<slug>` branch is the one exception — it may be read/written normally in that checkout.

**Creates:**
- `.sparkle/roadmap/<feat-slug>.md` — Scout's graph, for a new request (`context/scout.md` S4-S6)
- `.sparkle/tasks/<slug>.md` — per-task file (from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`), committed on `task/<slug>` and pushed

**Updates:**
- (none — there is no shared registry to update; the `task/<slug>` branch tip is the in-flight truth source)

**References:**
- `${CLAUDE_PLUGIN_ROOT}/context/scout.md` - Scout: the graph, its gate, its approval
- `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` - Slug generation, `--slug` override, collision policy
- `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Routing Table + § Auto-Branching Sequence
- `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Discovery Sequence + § Fetch Policy
- `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Commit Operations (heredoc message, Step 4.3's convention)

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before any task-creation or dispatch step. Its purpose: enforce canonical naming from the project's C4 glossary in task descriptions and build dispatch context. It is the **ratification path** the build-time enforcement (`agents/build-standards-agent.md` Step 0.5, `scripts/glossary-lint.sh`) points at for a genuinely new term — `NEW_TERMS_INTRODUCED:` below is where a new term gets surfaced and, via `/sparkle:c4 --refresh-from glossary`, ratified into the glossary, rather than being blocked at review time with no way forward (ROADMAP.md Phase 16 item 3).

**Procedure**:

If `git show <metadata_branch>:.sparkle/c4/c4-glossary.md` fails (file absent on the metadata branch):
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** the glossary via `git show <metadata_branch>:.sparkle/c4/c4-glossary.md`.
2. **Scope resolution**:
   - Examine the task description for component names matching entries in `git show <metadata_branch>:.sparkle/c4/c4-component.md` (master index)
   - If exactly one component matches: component-scoped
   - Else: system-wide
3. **Build the Term Pack** capped at ~2KB:
   - Component-scoped: top 30 canonicals from in-scope component's glossary + all `## Bounded Contexts` rows for that component
   - System-wide: top 30 canonicals across all categories + all bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles when truncating
4. **Inject** into the task-creation dispatch prompt (and any downstream subagent prompts) using this block:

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

5. After task creation, search the produced task file (`.sparkle/tasks/<slug>.md`, in the routed `task/<slug>` checkout) for `NEW_TERMS_INTRODUCED:`. If present, surface to the user:

```
⚠ N new term(s) introduced this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.

---

## Step 0: Check Sparkle Is Set Up

```
IF .sparkle/ directory does NOT exist:
    STOP with message:
    "Sparkle not initialized. Run /sparkle:ignite first."
```

---

## Step 1: Read the Argument

**Arguments provided**: `$ARGUMENTS`

```
Parse $ARGUMENTS:
    IF it contains `--slug <value>`:
        Extract the value as slug_override
        Validate against ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md
        (charset [a-z0-9-], ≤ 60 chars); invalid → reject with a corrected suggestion
    The remainder is the argument

IF the argument is empty:
    Ask user: "What would you like to do?"
    Wait for response

IF the argument is a task slug in an approved graph:
    git grep -l -F "  - slug: <argument>" <metadata_branch> -- .sparkle/roadmap/
    (falling back to the chore/sparkle-admin tip, where a graph waits until its
    admin PR merges — context/scout.md S6)
    → Step 3 with that task's graph entry
ELSE:
    → Step 2: it is a new request
```

---

## Step 2: Scout a New Request

Run Scout per `${CLAUDE_PLUGIN_ROOT}/context/scout.md`, S1 to S6, with the request as its input.
A `--slug` override names the feature and, for a one-task graph, the task.

When the human has approved the graph and it is committed:

```
IF the graph is exactly one task AND its route is fast:
    → Step 3 with that task
ELSE:
    Print the graph and the first ready task:
      bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
    Next likely: /sparkle:task <slug>   (route fast)
                 /sparkle:plan <slug>   (route full)
    STOP — each task is its own session.
```

---

## Step 3: Start the Task

### If its route is full: hand off to plan

```
TASK <slug> is route: full — it gets a plan first.
Next likely: /sparkle:plan <slug>
```

**STOP.** Create nothing.

### If its route is fast

#### Step 3.1: Check it can start

Run `scripts/scout-ready.sh --ref <metadata_branch>` on the task's feature file. A task whose
state is `blocked` cannot start: print the tasks it waits on and stop. A task that is `done`
has already landed: say so and stop. A task that is `in-progress` already has a branch: Step 3.2
offers to pick it up.

The slug is the graph entry's slug — the canonical identifier and the display label
everywhere. Never derive a second one or invent a numeric ID.

#### Step 3.2: Creation-Time Collision Check

Check the slug against the discovery index (in-flight `task/*`/`feature/*` branches) and against `git ls-tree <metadata_branch> .sparkle/tasks/` (completed tasks).

```
IF a branch for the slug already exists:
    Offer three options (per ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md):
    (a) Resume the existing branch — show its recent scope:
        git log --oneline -10 <existing-branch>
        On accept: check out the existing branch and skip to Step 5
    (b) Re-scout — the graph is out of date; run Step 2 again for this feature
    (c) Abort — STOP, create nothing
```

**Output to user (no collision, or after resolution):**
```
TASK SLUG: <slug>
Feature: <feat-slug>
Route: fast
Goal: [the graph entry's goal]

Setting up git branch...
```

---

## Step 4: Branch Routing and Task File Creation (fast tasks)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, a fast task writes on `task/<slug>`, created at task time off `origin/<pr_target>` (the Work-Specific base ref — § Base Ref by Bucket; collapsed, == `origin/<metadata_branch>`); the PR target is `pr_target`.

### Step 4.1: Create and Switch to the Task Branch

Follow the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (discovery already ran in this command). Branch `task/<slug>` off `origin/<pr_target>` if it doesn't exist locally, and switch to it. Never check out or commit to a branch listed in `protected_branches`.

**Note on the PR step**: `/sparkle:task` stops after the push (sequence step 6). The PR to `pr_target` is typically opened later by `/sparkle:ship`, when the work is complete.

### Step 4.2: Create the Task File

Create `.sparkle/tasks/<slug>.md` on the task branch, from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`. For a fast task, fill the frontmatter and header from the task's graph entry and trim the plan-level sections:

```markdown
---
slug: <slug>
feature: <feat-slug>
status: INITIALIZED
---

# <slug>: [the graph entry's goal]

**Route**: fast
**Status**: INITIALIZED
**Roadmap**: <feat-slug>
**Branch**: task/<slug>
**Worktree**: N/A (a fast task uses a direct branch, not a worktree)

## Task Description

[The graph entry's goal, and the request it came from]

## Implementation Notes

[Any inferred context about the fix]

## Out of Scope

[1-3 bullets: adjacent things this fix deliberately does NOT touch — e.g. other
call sites of the same bug pattern, related cleanup, a broader refactor the
description gestures at. Infer from the task description; if genuinely nothing
is adjacent enough to call out, write "N/A — narrowly scoped fix, no adjacent
work to exclude."]

---

## Workflow Provenance

```yaml
provenance:
  - node: spec.intake
    entered: [ISO-8601 UTC]
    completed: [ISO-8601 UTC]
    input: {class: state, result: created}
    next: spec.route-fork
```
```

**No `itineraries` block for a fast task, deliberately.** An itinerary is a
commitment confirmed at the plan-approval gate, and a fast task has no plan
to approve — inventing a `confirmed_by` for a gate nobody stood at would make the
ledger claim something untrue. Adjacency and completeness still apply; only
conformance is absent, because there is nothing to conform to. If the work turns
out to need a plan after all, that is `/sparkle:plan`, and the itinerary is
written then.

Then record the route fork. On the fast path (the default) it takes
`fast`, which routes to `build.fast-path`; with `--full` it takes
`fast_full`, which routes to `build.phase-each` and `/sparkle:build`. Record
exactly the one this invocation will actually run:

```yaml
  - node: spec.route-fork
    entered: [ISO-8601 UTC]
    completed: [ISO-8601 UTC]
    input: {class: observed, result: fast}      # fast_full with --full
    next: build.fast-path                          # build.phase-each with --full
```

On the fast path, **open `build.fast-path` in this same write** — an entry with
`entered` and no `completed`. With `--full`, write no such entry: `/sparkle:build`
opens `build.phase-each` and `build.build` itself, in its Step 2.5, before it
dispatches the orchestrator.

```yaml
  - node: build.fast-path
    entered: [ISO-8601 UTC]
```

**Why it is written here, not just before the TDD agent runs.**
`hooks/workflow-transition-guard.sh` refuses to dispatch `build-tdd-agent` (the
agent the graph attributes to `build.fast-path`) while no node is open. Writing the
open entry in the same write that creates the task file means the one commit in
Step 4.3 already carries it, and the dispatch is authorised the moment that commit
exists. Opening the node later would also work now — the hook does not judge a write
to the task file, since that file is the ledger — but it costs a second write and a
second commit for nothing.

**Never record a node whose work did not happen.** The fast path does not run the
build loop, `/sparkle:verify`, or a human phase gate, so its ledger names none of
them; `build.fast-path` goes straight to `learn.reflect`. A ledger that claims
those steps ran would let `/sparkle:reflect` in on work nobody checked. An open
entry claims nothing finished: Step 4.3 commits and pushes it, so a crash leaves
`build.fast-path` open on the branch, which is the signal to resume there.

### Step 4.3: Commit and Push

```bash
git add .sparkle/tasks/<slug>.md
git commit -m "task(<slug>): create task file"
git push -u origin task/<slug>
```

The pushed branch tip is now the in-flight truth source for this task — other team members' discovery will surface it.

### Step 4.4: Handle Git Errors

**If git is not initialized:**
```
ERROR: Not a git repository.
Sparkle v2 requires git — branches are the source of truth for in-flight work.
Initialize the repository (git init + remote) and re-run /sparkle:task.
```
- STOP. Do not create the task file.

**If the push fails (no remote, auth failure):**
```
⚠️ Push failed: <error>
The task branch and file exist locally. Push manually when the remote is
reachable — until then, teammates' discovery will not see this task.
```
- Continue with workflow (local branch carries the state).

(A pre-existing `task/<slug>` branch is handled by the collision check in Step 3.2 — the resume option checks it out.)

---

## Step 5: Proceed to Build

**Output to user:**
```
TASK READY
Slug: <slug>
Branch: task/<slug>
PR target (later, via /sparkle:ship): <metadata_branch>
Mode: fast path (default) — one TDD agent + one affected-test run (+ spec check if universe_path is set)
```

**Continue execution on the fast path (default).** `build.fast-path` is already open
on the ledger (Step 4.2), which is what authorises the dispatch below. If you got here
by resuming an existing branch (Step 3.2 option a), that open entry is the resume
point — check with `workflow-position.sh` and carry on from it; do not add another.
Run the TDD agent
(`${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`) for the task, then a single
affected-test run, then the spec check below, then commit on `task/<slug>`
(clean-tree gate + branch-tip re-validation still apply).

**The spec check** (ROADMAP.md Phase 18a). After the affected tests pass and before
the commit, run:

```bash
git show <metadata_branch>:.sparkle/sparkle-config.md > "${TMPDIR:-/tmp}/<slug>.sparkle-config.md"
bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh \
  --config "${TMPDIR:-/tmp}/<slug>.sparkle-config.md" "$(git rev-parse --show-toplevel)"
```

Print its last line (`spec: …`) and obey its exit code — the script owns every
decision about the result (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/step7-integration-verification.md`
Step 7.4 has the table):

- **Exit 0** — `spec: n/a` (no `universe_path`: nothing changes for a project that has not
  opted in) or `spec: PASS`. Commit.
- **Exit 1** — `spec: FAIL`, the spec has a problem. **Do not commit.** Show the
  `nsm-validate` `[BLOCK]` lines and stop: the universe needs fixing, and editing it to
  make the check pass is not this command's call.
- **Exit 2** — `spec: ERROR`, run wrong or nothing to validate. **Do not commit.** Show the
  script's message — it names the install command, the missing directory, or the empty
  universe — and stop.

The work is left uncommitted on `task/<slug>` in both failure cases, so nothing is lost:
fix the spec or the setup, run the spec check again, and commit once it exits 0.
`build.fast-path` stays open meanwhile, which is correct — the work is not done.

**Close the fast path on the ledger, in the same commit as the change.** The entry
Step 4.2 opened is still the last one. Complete it in place — add `completed`,
`input` and `next` to that entry; do not append a second `build.fast-path` — and
include the task file in the commit. The finished entry reads:

```yaml
  - node: build.fast-path
    entered: [ISO-8601 UTC, the value Step 4.2 wrote]
    completed: [ISO-8601 UTC, now]
    input: {class: state, result: committed}
    next: learn.reflect
```

That entry is what lets `/sparkle:reflect` in (`learn.reflect`'s entry check
refuses anything that has not reached it through a legal edge), and what
`/sparkle:go` reads to say "reflect next".

On a commit, end with `Next likely: /sparkle:reflect <slug>` —
implementation already ran inline, so there is no separate `/sparkle:build`
step left to invoke. If `--full` was passed, **automatically invoke
`/sparkle:build <slug>`** to run the complete pipeline instead; `/sparkle:build`
prints its own `Next likely` breadcrumb when it stops.

---

## Workflow Summary

```
/sparkle:task "<request>"                  /sparkle:task <task-slug>
         |                                          |
         v                                          |
   SCOUT (context/scout.md)                         |
   trace -> measure -> gate -> human approves       |
   graph saved in .sparkle/roadmap/<feat-slug>.md   |
         |                                          |
   one fast task? --no--> print next task, STOP     |
         | yes                                      |
         +--------------------+---------------------+
                              v
                     route full? --yes--> /sparkle:plan <slug>, STOP
                              | no
                              v
               blocked? done? --yes--> say so, STOP
                              | no
                              v
               task/<slug> off origin/<pr_target>
               Create .sparkle/tasks/<slug>.md
               (ledger leaves build.fast-path open)
               Commit + push
                              |
                      +-------+-------+
                      |               |
               fast path          --full
               (default)              |
                      |               v
                      |      /sparkle:build <slug>
                      v               |
          [TDD, inline + spec check]  |
                      +-------+-------+
                              v
                 (optional) /sparkle:reflect
                              v
                 /sparkle:ship  ->  PR to <pr_target>
```

---

## Usage Examples

### Example 1: Bug fix
```
User: /sparkle:task Fix null pointer exception in user service

→ Scout: 1 task, fix-null-pointer-in-user-service, 2 files, route fast
→ Human approves the graph; it is committed
→ Branch: task/fix-null-pointer-in-user-service (off origin/<pr_target>)
→ Fast path: TDD agent runs inline, single affected-test run, commit
→ Next likely: /sparkle:reflect fix-null-pointer-in-user-service
```

### Example 2: A request that is really several tasks
```
User: /sparkle:task Add user authentication with OAuth

→ Scout: 4 tasks — oauth-provider-choice (design, full), oauth-callback (full,
  blocked by the design), session-store (full), login-button (fast, blocked by
  oauth-callback)
→ Human approves the graph; it is committed
→ Next likely: /sparkle:plan oauth-provider-choice   (its design fork leads to /sparkle:design)
```

### Example 3: Starting the next task from a graph
```
User: /sparkle:task login-button

→ Graph entry found in .sparkle/roadmap/user-authentication.md: route fast
→ scout-ready.sh: ready (oauth-callback is done)
→ Branch: task/login-button
→ Fast path: TDD agent runs inline, single affected-test run, commit
```

### Example 4: A collision
```
User: /sparkle:task update-database-timeout

→ task/update-database-timeout already in flight (@kevin)
→ Options: (a) resume existing branch (b) re-scout (c) abort
```

---

## Error Handling

### Sparkle Not Initialized
```
ERROR: Sparkle not initialized.
Run /sparkle:ignite first.
```

### Uncommitted Sparkle Changes
```
HALT: Uncommitted Sparkle changes: <files>.
Commit or stash before proceeding.
```

### A Task That Turns Out Bigger Than Scout Measured
If the work outgrows the task while it runs — more files, a design question nobody named —
stop and re-scout the feature (Step 2) rather than widening the task in place. The graph is the
plan; change it there, where the human approves it.
