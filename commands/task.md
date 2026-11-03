---
description: Fix a bug or make a change — Scout sizes it first, and a small one runs straight through
argument-hint: [request | task-slug] [--slug <slug>] [--full]
---

# TASK Command - Start Work

Two ways in, one command:

- **`/sparkle:task "<request>"`** — a new request. Scout reads the code and splits it into a
  graph of session-sized tasks (`${CLAUDE_PLUGIN_ROOT}/context/scout.md`), and it is saved in the roadmap
  feature file. A human approves the graph, unless it is one task that drops no quality step and
  keeps `verify`: the gate says `approval  silent` for that, it is saved without a question, and the human is shown the steps
  it will run. If the graph is one task that drops `spec`, this command carries straight on and
  does it, so a one-file fix is still one command.
- **`/sparkle:task <task-slug>`** — start a task that drops `spec` from an approved graph. A task
  that keeps `spec` starts at `/sparkle:spec <task-slug>` instead.

There are no complexity levels. Whether a task takes the no-spec path is read from its `steps`: a task that drops `spec` takes it,
and one that keeps `spec` starts at `/sparkle:spec`. Scout set the steps from the measured size, and
the human approved them.

---

## No-spec Path (the default for a task that drops `spec`)

A task that drops `spec` skips the planning and the build ceremony (one phase, no
worktree, no human phase approval). It does **not** skip the steps that prove the work. It runs
the quality steps its graph entry keeps (`steps`), and skips one only if the graph drops it with a
reason (`dropped`, which the human approved). The no-spec path:

- **Lazy/cached discovery** — use the short-TTL discovery cache (per
  `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Async / Cached Discovery) instead
  of a synchronous fetch; `--fresh` forces a fetch.
- **Tests first** (`tests-first`) — the TDD agent
  (`${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`) writes tests (RED) and implements
  (GREEN) in one context, then **one affected-test run**
  (`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`), as `/sparkle:build` does.
- **The verifier** (`verifier`) — `build-verifier-agent` runs the full test suite, build and
  lint, and the spec check when the project has a universe (ROADMAP.md Phase 18a).
- **Standards** (`standards`) — `build-standards-agent` checks the change against the
  project's rules, the security checklist and the architecture.
- **The adversarial verifier** (`adversarial`) — `build-adversarial-verifier-agent`
  mutation-tests the change and keeps only edge-case tests that prove they catch something.
- **No creative, no phase-gate machinery.**

These are the build's own agents, run the way build runs them; how the no-spec path dispatches each
one, what it changes in their prompts and what happens when one finds a problem is in
`${CLAUDE_PLUGIN_ROOT}/context/task-quality-steps.md`. After the commit,
`scripts/commit-guard.sh` C6 checks the dispatch log for every quality step the task keeps, and
the commit does not count until it passes.

`--full` runs the complete `/sparkle:build` pipeline instead (phases, full-suite
integration verification between them, documentation).

**Invariants preserved (safety, not ceremony):** the no-spec path STILL runs the
clean-tree gate, protected-branch routing, and re-validates the live branch tip
before any write — exactly as the full pipeline does. The no-spec path drops
ceremony, never safety.

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
do intake (Steps 1-4). Deltas for this command:

- Discovery serves from the short-TTL cache on the no-spec
  path (`discovery.md` § Async / Cached Discovery) rather than fetching;
  `--fresh` forces a fetch, and the live branch tip is re-validated before any
  write regardless (P2-3 hard guard). `--offline` skips the fetch with a
  `WARNING: cached refs only` banner. The index supplies the in-flight slugs the
  collision check in Step 3 needs.
- Slug resolution does not apply. For a new request the argument is a description,
  not a slug; for a task slug the task file does not exist yet. Either way intake is
  where the work item comes into existence, so resolving it is this command's own
  work (Steps 1-3).
- The branch sync does not apply. There is no prior branch to be behind.
- The phase gate does not apply. `/sparkle:task` has no Phase Gate section.

Pass any subagent only its minimal projection of the discovery index
(`discovery.md` § Minimal Projection).

---

## Sparkle Integration

**Reads from:**
- `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` — Scout's graph; a task slug's entry (steps, dropped, files, goal)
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
- `${CLAUDE_PLUGIN_ROOT}/context/task-quality-steps.md` - The quality steps the no-spec path runs, and the commit check after them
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

When the graph is committed — approved by the human, or saved without a question because the gate
said `approval  silent` (scout.md S5; the steps were shown either way):

```
IF the graph is exactly one task AND it drops `spec`:
    → Step 3 with that task
ELSE:
    Print the graph and the first ready task:
      bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
    Next likely: /sparkle:task <slug>   (the task drops spec)
                 /sparkle:spec <slug>   (the task keeps spec)
    STOP — each task is its own session.
```

---

## Step 3: Start the Task

### If it keeps `spec`: hand off to spec

```
TASK <slug> keeps spec — it gets a specification first.
Next likely: /sparkle:spec <slug>
```

**STOP.** Create nothing.

### If it drops `spec`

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
    (a) Continue on the existing branch — show its recent scope:
        git log --oneline -10 <existing-branch>
        On accept: check out the existing branch and skip to Step 5
    (b) Re-scout — the graph is out of date; run Step 2 again for this feature
    (c) Abort — STOP, create nothing
```

**Output to user (no collision, or after resolution):**
```
TASK SLUG: <slug>
Feature: <feat-slug>
Steps: <the graph entry's steps line>
Goal: [the graph entry's goal]

Setting up git branch...
```

---

## Step 4: Branch Routing and Task File Creation (no-spec tasks)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, a no-spec task writes on `task/<slug>`, created at task time off `origin/<pr_target>` (the Work-Specific base ref — § Base Ref by Bucket; collapsed, == `origin/<metadata_branch>`); the PR target is `pr_target`.

### Step 4.1: Create and Switch to the Task Branch

Follow the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (discovery already ran in this command). Branch `task/<slug>` off `origin/<pr_target>` if it doesn't exist locally, and switch to it. Never check out or commit to a branch listed in `protected_branches`.

**Note on the PR step**: `/sparkle:task` stops after the push (sequence step 6). The PR to `pr_target` is typically opened later by `/sparkle:close`, when the work is complete.

### Step 4.2: Create the Task File

Create `.sparkle/tasks/<slug>.md` on the task branch, from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`. For a no-spec task, fill the frontmatter and header from the task's graph entry and trim the plan-level sections:

```markdown
---
slug: <slug>
feature: <feat-slug>
status: INITIALIZED
steps: <the graph entry's steps line, copied verbatim>
dropped: <the graph entry's dropped line, copied verbatim>
---

# <slug>: [the graph entry's goal]

**Status**: INITIALIZED
**Roadmap**: <feat-slug>
**Branch**: task/<slug>
**Worktree**: N/A (a no-spec task uses a direct branch, not a worktree)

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

```

**Copy the `steps` and `dropped` lines, never retype them.** `scripts/commit-guard.sh` C6
reads `dropped` to decide which quality steps this task owes (where the graph entry is on the
branch it reads that instead, so a copy that disagrees with the approved graph does not win). A
task with no graph entry has no such lines, and keeps all four quality steps. Copy exactly
what the entry says: a quality step is skipped only if `dropped` lists it with a reason.

Nothing else goes in the file when it is created. The no-spec path does not run the build loop,
`/sparkle:verify`, or a human phase approval, so the file claims none of them. The one block
added later is `## Quality Steps` (Step 5), a one-line result per quality step.
`/sparkle:reflect`'s phase gate lets a no-spec task in once its branch carries a commit
outside `.sparkle/` (`context/phase-gates.md` § Phase Gate: /sparkle:reflect).

**With `--full`, add one more section**, because `/sparkle:build` builds phases and its phase
gate refuses a task file with no `## Implementation Roadmap` (`context/phase-gates.md` § Phase
Gate: /sparkle:build, check 1). The task is one phase, named for the graph entry's goal:

```markdown
## Implementation Roadmap

### Phases
- [ ] Phase 1: [the graph entry's goal]
```

`/sparkle:build` then takes the task from Step 5 and runs the full pipeline: it ticks that box,
writes the phase's Trust Ledger block and asks for the phase approval, like any spec task.
With a roadmap, `scripts/commit-guard.sh` C6 treats the task as a spec task and requires all
four quality workers, which the build runs anyway. (From v15.0.0 until v16.4.0 nothing wrote
this section, so `--full` stopped at build's phase gate on every no-spec task.)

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

(A pre-existing `task/<slug>` branch is handled by the collision check in Step 3.2 — the continue option checks it out.)

---

## Step 5: Proceed to Build

**Output to user:**
```
TASK READY
Slug: <slug>
Branch: task/<slug>
PR target (later, via /sparkle:close): <metadata_branch>
Mode: no-spec path (default) — quality steps this task keeps: <tests-first, verifier, standards, adversarial, less any dropped>
Skipped (reason approved with the graph): <step: reason, or "none">
```

**Continue execution on the no-spec path (default).** If you got here by continuing on an
existing branch (Step 3.2 option a), read what the branch already carries before
dispatching, so work already committed is not redone.
Run the quality steps this task keeps, in order, as
`${CLAUDE_PLUGIN_ROOT}/context/task-quality-steps.md` sets out: the TDD agent
(`${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`) and one affected-test run, then the
verifier, standards and adversarial agents. Read which steps to skip from the task file's
`dropped:` line; a step with no reason there is run. Then the spec check below if it applies,
then commit on `task/<slug>` (clean-tree gate + branch-tip re-validation still apply), then
run the commit check (`task-quality-steps.md` § Then the commit is checked) and obey its exit code.

**The spec check** (ROADMAP.md Phase 18a). When the verifier ran, it ran this check already
(`spec:` line in its return, decided per Step 7.4) — do not run it twice. When the task
dropped `verifier`, run it here yourself: after the affected tests pass and before the
commit,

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

The commit check can fail even when every step above passed: it refuses a commit when a kept
quality step has no dispatch recorded. Do not push the commit or print the breadcrumb until it
exits 0.

That commit is what lets `/sparkle:verify` and `/sparkle:reflect` in (their phase gates want
a commit outside `.sparkle/` on the branch), and what the plan view
(`scripts/scout-ready.sh`, read by `/sparkle:go`) reads to say "verify next".

Once the commit check exits 0, end with `Next likely: /sparkle:verify <slug>` —
implementation and its quality steps already ran, so there is no separate `/sparkle:build`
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
   one no-spec task? --no--> print next task, STOP     |
         | yes                                      |
         +--------------------+---------------------+
                              v
                  keeps spec? --yes--> /sparkle:spec <slug>, STOP
                              | no
                              v
               blocked? done? --yes--> say so, STOP
                              | no
                              v
               task/<slug> off origin/<pr_target>
               Create .sparkle/tasks/<slug>.md
               Commit + push
                              |
                      +-------+-------+
                      |               |
               no-spec path          --full
               (default)              |
                      |               v
                      |      /sparkle:build <slug>
                      v               |
          [TDD, verifier, standards,  |
           adversarial, commit check] |
                      +-------+-------+
                              v
                 /sparkle:verify  (writes the capture)
                              v
                 /sparkle:close  ->  PR to <pr_target>
```

---

## Usage Examples

### Example 1: Bug fix
```
User: /sparkle:task Fix null pointer exception in user service

→ Scout: 1 task, fix-null-pointer-in-user-service, 2 files, drops spec
→ Human approves the graph; it is committed
→ Branch: task/fix-null-pointer-in-user-service (off origin/<pr_target>)
→ No-spec path: TDD agent, one affected-test run, then verifier, standards and adversarial
  agents (a step the graph dropped with a reason is skipped), commit, commit check passes
→ Next likely: /sparkle:verify fix-null-pointer-in-user-service
```

### Example 2: A request that is really several tasks
```
User: /sparkle:task Add user authentication with OAuth

→ Scout: 4 tasks — oauth-provider-choice (design, keeps spec), oauth-callback (keeps spec,
  blocked by the design), session-store (keeps spec), login-button (drops spec,
  blocked by oauth-callback)
→ Human approves the graph; it is committed
→ Next likely: /sparkle:spec oauth-provider-choice   (its design fork leads to /sparkle:design)
```

### Example 3: Starting the next task from a graph
```
User: /sparkle:task login-button

→ Graph entry found in .sparkle/roadmap/user-authentication.md: drops spec
→ scout-ready.sh: ready (oauth-callback is done)
→ Branch: task/login-button
→ No-spec path: the quality steps its graph entry keeps, then commit and commit check
```

### Example 4: A collision
```
User: /sparkle:task update-database-timeout

→ task/update-database-timeout already in flight (@kevin)
→ Options: (a) continue on existing branch (b) re-scout (c) abort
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
