---
description: Fix a bug or make a small change — the short path, no planning step
argument-hint: [task description] [--slug <slug>] [--full]
---

# TASK Command - Quick Task Execution

Execute quick, Level 1 tasks without requiring roadmap features or extensive planning.

**Use this for:** Bug fixes, typos, simple config changes, and other quick tasks.

**Do NOT use this for:** Features requiring planning, design decisions, or multi-component changes. Use `/sparkle:roadmap feature create` instead.

---

## Fast Path (default for Level 1)

Level 1 tasks run a **collapsed pipeline by default** — the full 11-step build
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
  so without this a Level 1 change would be the one route past the spec gate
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

- `entry.discovery-check` serves from the short-TTL cache on the Level 1 fast
  path (`discovery.md` § Async / Cached Discovery) rather than fetching;
  `--fresh` forces a fetch, and the live branch tip is re-validated before any
  write regardless (P2-3 hard guard). `--offline` skips the fetch with a
  `WARNING: cached refs only` banner. The index supplies the in-flight slugs the
  collision check in Step 3 needs.
- `entry.slug-check` **skips** — `skip_when: invocation_names_no_work_item`.
  This command's argument is a task *description*, not a slug; deriving the slug
  is Step 3, and it is this command's own work because `spec.intake` is where a
  work item comes into existence.
- `entry.sync-check` **skips** — `skip_when: branch_not_behind_its_base`. There
  is no prior branch to be behind.
- `entry.phase-gate` **skips** — `skip_when: command_has_no_phase_gate`.
  `/sparkle:task` has no Phase Gate section (the item has no ledger yet).

Pass any subagent only its minimal projection of the discovery index
(`discovery.md` § Minimal Projection).

---

## Memory Integration

**Reads from:**
- Discovery index — in-flight `task/*`/`feature/*` branches and their slugs (creation-time collision check)
- `git ls-tree <metadata_branch> .sparkle/tasks/` — completed/baseline task registry (v2 has no registry file; the per-task files are the registry)
- `git show <metadata_branch>:.sparkle/sparkle-config.md` — `metadata_branch`, `protected_branches`
- `git show <metadata_branch>:.sparkle/technology.md` — development commands (if needed)

All baseline/completed memory state is read via `git show <metadata_branch>:.sparkle/...`; in-flight task state via `git show <branch>:.sparkle/tasks/<slug>.md` (invariant 6). The new task file this command creates on the routed `task/<slug>` branch is the one exception — it may be read/written normally in that checkout.

**Creates:**
- `.sparkle/tasks/<slug>.md` — per-task file (from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`), committed on `task/<slug>` and pushed

**Updates:**
- (none — there is no shared registry to update; the `task/<slug>` branch tip is the in-flight truth source)

**References:**
- `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md` - Complexity decision tree
- `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` - Slug generation, `--slug` override, collision policy
- `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Routing Table + § Auto-Branching Sequence
- `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Discovery Sequence + § Fetch Policy
- `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Commit Operations (heredoc message, Step 4.3's convention)

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before any task-creation or dispatch step. Its purpose: enforce canonical naming from the memory's C4 glossary in task descriptions and build dispatch context. It is the **ratification path** the build-time enforcement (`agents/build-standards-agent.md` Step 0.5, `scripts/glossary-lint.sh`) points at for a genuinely new term — `NEW_TERMS_INTRODUCED:` below is where a new term gets surfaced and, via `/sparkle:c4 --refresh-from glossary`, ratified into the glossary, rather than being blocked at review time with no way forward (ROADMAP.md Phase 16 item 3).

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

## Step 0: Check Memory Exists

```
IF .sparkle/ directory does NOT exist:
    STOP with message:
    "Memory not initialized. Run /sparkle:ignite first to set up Memory."
```

---

## Step 1: Capture Task Description

**Arguments provided**: `$ARGUMENTS`

```
Parse $ARGUMENTS:
    IF it contains `--slug <value>`:
        Extract the value as slug_override
        Validate against ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md
        (charset [a-z0-9-], ≤ 60 chars); invalid → reject with a corrected suggestion
    The remainder is the task description

IF task description is empty:
    Ask user: "What task would you like to complete?"
    Wait for response
ELSE:
    Use the remainder as task description
```

---

## Step 2: Evaluate Complexity

Load and apply the complexity decision tree from:
```
Read: ${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md
```

Walk through the decision tree:

1. **Q1:** Is this a bug fix, typo, or simple config change?
   - YES → **Level 1** (continue to Step 3)
   - NO → Continue to Q2

2. **Q2:** Does it affect a single file or 2-3 files max? AND Is the solution obvious/straightforward?
   - YES to both → **Level 1** (continue to Step 3)
   - NO → Continue to Q3

3. **Q3:** Is it a simple enhancement with clear requirements? AND No design decisions needed?
   - YES to both → **Level 2** (redirect to roadmap)
   - NO → **Level 3+** (redirect to roadmap)

---

## Step 3: Handle Based on Complexity

### If Level 1: Generate Slug

#### Step 3.1: Derive the Slug

Generate the slug from the task description per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`:
- Kebab-case, ≤ 60 characters, derived from the title (lowercase → strip punctuation → spaces to hyphens → collapse repeats → trim → truncate at a word boundary)
- If the user supplied `--slug <value>` in Step 1, the validated override wins

The slug is the canonical identifier and the display label everywhere — never invent a numeric ID.

#### Step 3.2: Creation-Time Collision Check

Check the derived slug against the discovery index (in-flight `task/*`/`feature/*` branches) and against `git ls-tree <metadata_branch> .sparkle/tasks/` (completed tasks).

```
IF the slug collides:
    Offer three options (per ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md):
    (a) Resume the existing branch — show its recent scope:
        git log --oneline -10 <existing-branch>
        On accept: check out the existing branch and skip to Step 5
    (b) Pick a different slug — present 2-3 suggestions that distinguish
        the new work from the existing branch's recent commits
    (c) Abort — STOP, create nothing
```

**Output to user (no collision, or after resolution):**
```
TASK SLUG: <slug>
Complexity: Level 1 (Quick Task)
Description: [task description]

Setting up git branch...
```

---

## Step 4: Branch Routing and Task File Creation (Level 1 Tasks)

Per the routing table in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, Level 1 tasks write on `task/<slug>`, created at task time off `origin/<pr_target>` (the Work-Specific base ref — § Base Ref by Bucket; collapsed, == `origin/<metadata_branch>`); the PR target is `pr_target`.

### Step 4.1: Create and Switch to the Task Branch

Follow the auto-branching sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (discovery already ran in this command). Branch `task/<slug>` off `origin/<pr_target>` if it doesn't exist locally, and switch to it. Never check out or commit to a branch listed in `protected_branches`.

**Note on the PR step**: `/sparkle:task` stops after the push (sequence step 6). The PR to `pr_target` is typically opened later by `/sparkle:ship`, when the work is complete.

### Step 4.2: Create the Task File

Create `.sparkle/tasks/<slug>.md` on the task branch, from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`. For a Level 1 quick task, fill the frontmatter and header and trim the plan-level sections:

```markdown
---
slug: <slug>
feature:
status: INITIALIZED
---

# <slug>: [Task Description]

**Complexity**: Level 1
**Status**: INITIALIZED
**Roadmap**: N/A
**Branch**: task/<slug>
**Worktree**: N/A (Level 1 uses direct branch, not worktree)

## Task Description

[User's full task description]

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
    next: spec.complexity-fork
```
```

**No `itineraries` block for a Level 1 task, deliberately.** An itinerary is a
commitment confirmed at the plan-approval gate, and a Level 1 task has no plan
to approve — inventing a `confirmed_by` for a gate nobody stood at would make the
ledger claim something untrue. Adjacency and completeness still apply; only
conformance is absent, because there is nothing to conform to. If the work turns
out to need a plan after all, that is `/sparkle:plan`, and the itinerary is
written then.

Then record the complexity fork. On the fast path (the default) it takes
`level_1`, which routes to `build.fast-path`; with `--full` it takes
`level_1_full`, which routes to `build.phase-each` and `/sparkle:build`. Record
exactly the one this invocation will actually run:

```yaml
  - node: spec.complexity-fork
    entered: [ISO-8601 UTC]
    completed: [ISO-8601 UTC]
    input: {class: observed, result: level_1}      # level_1_full with --full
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
git commit -m "task(<slug>): create Level 1 task file"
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

### If Level 2+: Redirect to Roadmap

**Output to user:**
```
COMPLEXITY ASSESSMENT: Level [2/3/4]

This task appears to require [planning/design decisions/multiple components/etc.].

Level 2+ tasks should be tracked as roadmap features for proper planning and tracking.

RECOMMENDED NEXT STEPS:
1. Create a feature: /sparkle:roadmap feature create [suggested name]
2. The feature will be assigned the appropriate complexity level
3. Then run /sparkle:plan to create a linked task

Alternatively, if you believe this is actually a Level 1 task, you can:
- Provide more context to clarify it's a simple change
- Break it into smaller, independent Level 1 tasks

Next likely: /sparkle:roadmap feature create [suggested name]
```

**STOP** - Do not create a task file. Let user decide how to proceed.

---

## Workflow Summary

```
User provides task description
         |
         v
    /sparkle:task
         |
         v
[Discovery + clean-tree gate]
         |
         v
[Complexity Evaluation]
         |
    +----+----+
    |         |
Level 1    Level 2+
    |         |
    v         v
Generate   STOP with
slug +     Redirect to
collision  /sparkle:roadmap
check
    |
    v
task/<slug> off origin/<pr_target>
(collapsed, == origin/<metadata_branch>)
    |
    v
Create .sparkle/tasks/<slug>.md
(fast path: ledger leaves build.fast-path open)
Commit + push
    |
    v
+------+------+
|             |
fast path   --full
(default)     |
    |         v
    |    /sparkle:build <slug>
    |    (full pipeline)
    v         |
[TDD Implementation, inline] |
    |         |
    +----+----+
         |
         v
(optional) /sparkle:reflect
    |
    v
/sparkle:ship  →  PR to <metadata_branch>
```

---

## Usage Examples

### Example 1: Bug Fix (Level 1)
```
User: /sparkle:task Fix null pointer exception in user service

→ Complexity: Level 1 (bug fix, likely single file)
→ Slug: fix-null-pointer-exception-in-user-service
→ Branch: task/fix-null-pointer-exception-in-user-service (off origin/<pr_target>)
→ Task file committed and pushed
→ Fast path (default): TDD agent runs inline, single affected-test run, commit
→ Next likely: /sparkle:reflect fix-null-pointer-exception-in-user-service
```

### Example 2: Feature Request (Level 2+)
```
User: /sparkle:task Add user authentication with OAuth

→ Complexity: Level 3 (requires design decisions, multiple components)
→ STOP with redirect message
→ User runs: /sparkle:roadmap feature create User Authentication OAuth integration
```

### Example 3: Typo Fix with Slug Override (Level 1)
```
User: /sparkle:task Fix typo in README.md --slug fix-typo-readme

→ Complexity: Level 1 (typo, single file)
→ Slug: fix-typo-readme (user override, validated)
→ Branch: task/fix-typo-readme
→ Fast path (default): TDD agent runs inline, single affected-test run, commit
→ Next likely: /sparkle:reflect fix-typo-readme
```

### Example 4: Config Change with Collision (Level 1)
```
User: /sparkle:task Update database timeout to 30 seconds

→ Complexity: Level 1 (config change, single file)
→ Slug: update-database-timeout-to-30-seconds
→ Collision: task/update-database-timeout-to-30-seconds already in flight (@kevin)
→ Options: (a) resume existing branch (b) different slug (c) abort
→ User picks (a) → checks out existing branch → /sparkle:build
```

---

## Quick Reference

| Scenario | Complexity | Branch | Action |
|----------|------------|--------|--------|
| Bug fix | Level 1 | `task/<slug>` | Generate slug → task branch → /sparkle:build |
| Error/crash fix | Level 1 | `task/<slug>` | Generate slug → task branch → /sparkle:build |
| Typo/docs | Level 1 | `task/<slug>` | Generate slug → task branch → /sparkle:build |
| Config change | Level 1 | `task/<slug>` | Generate slug → task branch → /sparkle:build |
| Simple refactor | Level 1 | `task/<slug>` | Generate slug → task branch → /sparkle:build |
| New endpoint (existing patterns) | Level 2 | - | Redirect to /sparkle:roadmap |
| New feature | Level 3+ | - | Redirect to /sparkle:roadmap |
| Multi-component change | Level 3+ | - | Redirect to /sparkle:roadmap |
| Architecture change | Level 4 | - | Redirect to /sparkle:roadmap |

---

## Error Handling

### No Memory
```
ERROR: Memory not initialized.
Run /sparkle:ignite first to set up Memory for this project.
```

### Uncommitted Memory Changes
```
HALT: Uncommitted memory changes: <files>.
Commit or stash before proceeding.
```

### Ambiguous Complexity
If complexity is unclear after evaluation:
```
COMPLEXITY UNCLEAR

This task could be Level 1 or Level 2. Help me understand:

1. How many files do you expect to change? (1-3 = likely Level 1)
2. Is the solution obvious, or do you need to explore options?
3. Are there any design decisions to make?

[Wait for user response to refine assessment]
```