---
description: Create implementation plans for Level 2-4 tasks
argument-hint: <task-slug | feat-slug> [--slug <task-slug>] [--offline]
---

# SPARKLE-PLAN Command - Task Planning

Creates detailed implementation plans based on complexity level.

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

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch — `/sparkle:plan` is a mutating command). Hold the result in memory for the duration of this command and pass it to every sub-agent dispatched below (Spec Writer, etc.).

`--offline` skips the fetch with a `WARNING: cached refs only` banner.

Discovery also establishes `metadata_branch` (from `.sparkle/sparkle-config.md`; this config bootstrap is the one permitted working-tree read). All other memory reads in this command go through `git show` per the Truth Source table in discovery.md.

### Clean-Tree Gate (invariant 7)

Immediately after discovery: if `git status --porcelain -- .sparkle/` is non-empty in the current checkout **or any worktree** (iterate `git worktree list --porcelain`):

**HALT** — `Uncommitted memory changes: <files>. Commit or stash before proceeding.`

---

## Memory Integration

**Reads (via `git show` — never the local working tree, invariant 6):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - In-flight task state (requirements, complexity level, execution state)
- `git show <metadata_branch>:.sparkle/tasks/<slug>.md` - Completed-task lookups
- `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` - Feature details (frontmatter: `version`, `linked_tasks`, `status`)
- `git show <metadata_branch>:.sparkle/roadmap/versions/<version-slug>.md` - Version gates and feature listings
- `git show <metadata_branch>:.sparkle/product.md` - Product context (personas, markets, NFRs)
- `git show <metadata_branch>:.sparkle/standards.md` - Guiding Principles, code and testing conventions
- `git show <metadata_branch>:.sparkle/architecture.md` - Architecture, design and integration patterns
- `git show <metadata_branch>:.sparkle/technology.md` - Tech stack, components, APIs (read by Spec Writer Agent)
- `git show <metadata_branch>:.sparkle/agent-rules/_learned/*.md` - Learned patterns (read by Spec Writer Agent)
- `.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, plugin version (config bootstrap)

**Updates (on the `feature/<slug>` branch — committed and pushed, no PR yet; `/sparkle:archive` opens it):**
- `.sparkle/tasks/<slug>.md` - Created/updated with Specification section (via Spec Writer Agent), implementation plan, roadmap link
- `.sparkle/roadmap/<feat-slug>.md` - `linked_tasks` frontmatter gains `<slug>` (this edit rides on the feature branch — spec §4.1)

There is no registry file to update: the task registry **is** `git ls-tree <metadata_branch> .sparkle/tasks/` plus in-flight branch tips from discovery.

## Prerequisites

For Level 2-4 tasks, the typical flow is:
1. `/sparkle:init` - Memory setup (if not already done)
2. `/sparkle:roadmap feature create` - Create feature with complexity evaluation
3. `/sparkle:plan` - This command (creates task linked to feature)

**Required state:**
- Memory exists (`/sparkle:init` completed)
- Feature created in roadmap with complexity (for new tasks) — visible at `<metadata_branch>:.sparkle/roadmap/<feat-slug>.md`, or pending merge on `chore/sparkle-admin`
- OR: Task file already has `feature: <feat-slug>` frontmatter (resuming an existing task)

**Note:** The task file (`.sparkle/tasks/<slug>.md`) does NOT need to exist before running this command. `/sparkle:plan` will create it if needed (see Step 0.1).

## Progressive Context Loading

**Before starting workflow**: Load complexity-specific planning rules.

1. **Determine Complexity Level**: Read the task file from the feature branch tip (`git show feature/<slug>:.sparkle/tasks/<slug>.md`), or from the active feature-branch checkout once Branch Setup (Step 0.3) has routed this command there

2. **Load Planning Rules** based on level:
   - Level 2: Read `${CLAUDE_PLUGIN_ROOT}/context/levels/level2-planning.md`
   - Level 3: Read `${CLAUDE_PLUGIN_ROOT}/context/levels/level3-planning.md`
   - Level 4: Read `${CLAUDE_PLUGIN_ROOT}/context/levels/level4-planning.md`

## Workflow

### Version Gate

Before processing, verify memory compatibility.

1. Use **Glob** to check if `.sparkle/sparkle-config.md` exists.

2. **If sparkle-config.md does not exist:**
   ```
   MEMORY VERSION UNKNOWN

   No .sparkle/sparkle-config.md found.
   Run /sparkle:init to initialize or update your memory.
   ```
   **STOP** — do not proceed.

3. **If sparkle-config.md exists**: Read it and extract the `**Sparkle Version**` value.

4. Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` and extract the `version` value.

5. **Compare versions** (major.minor only — patch differences are OK):
   - If project major.minor matches plugin major.minor: **Continue**.
   - If project version is older:
     ```
     MEMORY VERSION MISMATCH

     Project memory: v[project_version]
     Installed plugin:      v[plugin_version]

     This project's Memory predates the current release.
     Run /sparkle:init to refresh your memory to the latest format.
     ```
     **STOP** — do not proceed until the refresh is complete.

---

### Step 0.0: Parse Arguments and Resolve Task (REQUIRED)

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty or blank:
    STOP with:
    "Usage: /sparkle:plan <task-slug | feat-slug>

    Examples:
      /sparkle:plan fix-auth-null-pointer       Plan an existing task
      /sparkle:plan newsletter-distribution     Create a task for a feature and plan it

    To see all features: /sparkle:roadmap view
    To create a new feature: /sparkle:roadmap feature create [name]"

ELSE:
    EXTRACT identifier from $ARGUMENTS (first word)

    RESOLVE the slug against discovery + the metadata branch:
    ├─> task_match  = slug in the discovery index (in-flight feature/<slug>)
    │                 OR git show <metadata_branch>:.sparkle/tasks/<slug>.md exists
    ├─> feat_match  = git show <metadata_branch>:.sparkle/roadmap/<slug>.md exists
    │                 (fall back to chore/sparkle-admin tip for features pending merge)
    └─> IF both match: ask the user which they meant

    IF task_match:
        ├─> SET slug = identifier
        ├─> SET task_file = ".sparkle/tasks/<slug>.md"
        └─> CONTINUE to Step 0.3 (Branch Setup)

    ELSE IF feat_match:
        ├─> SET feat_slug = identifier
        ├─> READ feature details (description, complexity, version, linked_tasks)
        │   from git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md
        ├─> CHECK linked_tasks frontmatter:
        │   IF a linked task exists (in-flight or on metadata_branch):
        │       SET slug = linked task slug
        │       Log: "Feature [feat_slug] already linked to [slug], resuming planning."
        │       CONTINUE to Step 0.3 (Branch Setup)
        │   ELSE:
        │       GOTO Step 0.1 (Create Task for Feature)
        └─> CONTINUE

    ELSE:
        STOP with:
        "No task or feature found for: [identifier].

        To plan a feature, create it first:
          /sparkle:roadmap feature create [name]

        To see available features: /sparkle:roadmap view
        To see in-flight tasks: discovery index above (feature/* branches)"
```

---

### Step 0.1: Create Task for Feature (AUTO-PROVISIONING)

**Purpose**: When `/sparkle:plan` receives a feature with no linked task, automatically create the task file on a new feature branch so planning can proceed.

```
1. DETERMINE task slug per ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md:
   ├─> Default: slug = feat_slug (or derive from the feature name)
   ├─> --slug <value> override: validate charset [a-z0-9-], length ≤ 60
   ├─> Run the creation-time collision policy against discovery (in-flight
   │   branches) and git ls-tree <metadata_branch> .sparkle/tasks/
   │   — on conflict offer (a) resume existing branch (b) different slug (c) abort
   └─> SET task_file = ".sparkle/tasks/<slug>.md"

2. VERIFY feature complexity (from the feature file read in Step 0.0):
   └─> IF complexity not set: STOP with "Feature [feat_slug] has no complexity.
        Run /sparkle:roadmap feature update [feat_slug] to evaluate complexity."

3. CREATE the feature branch (Step 0.3 mechanics):
   └─> feature/<slug> branched off origin/<pr_target> (the feature base ref —
       branch-routing.md § Base Ref by Bucket; collapsed, == origin/<metadata_branch>),
       switch to it

4. CREATE task file from template (on the feature branch):
   ├─> Read ${CLAUDE_PLUGIN_ROOT}/templates/task-template.md
   ├─> Fill in:
   │   - Frontmatter: slug: <slug>, feature: <feat_slug>, status: INITIALIZED
   │   - Task Title: [feature name]
   │   - Complexity: [from feature]
   │   - Status: INITIALIZED
   │   - Roadmap: [feat_slug]
   │   - Branch: feature/<slug>
   │   - Task Description: [from feature description]
   └─> Write to .sparkle/tasks/<slug>.md

5. LINK task to feature (roadmap/** is Core State — route per taxonomy):
   ├─> Baseline .sparkle/roadmap/<feat-slug>.md from the metadata branch
   │   (git show <metadata_branch>:... > file)
   ├─> Update its linked_tasks frontmatter to include <slug>
   └─> ROUTE the edit per branch-routing.md § Memory File Taxonomy:
       - COLLAPSED (pr_target == metadata_branch): commit on the feature branch
         (rides the feature PR, as before — spec §4.1)
       - SPLIT (distinct pr_target): commit on chore/sparkle-admin (stash-around-
         checkout flow). Discovery reads the roadmap from metadata_branch, so the
         link MUST reach metadata_branch — a feature-branch edit would land on
         pr_target/dev and be invisible to discovery.

6. LOG:
   "Created task <slug> for feature [feat_slug]: [feature name]
    Complexity: Level [X] (inherited from [feat_slug])
    Branch: feature/<slug>"
```

**CONTINUE** to Step 0.2 (Phase Gate) with the newly created task.

---

### Step 0.2: Phase Gate (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:plan** section.

This is a **hard block**. If any check fails, STOP and display the error. Do not proceed.

---

### Step 0.3: Branch Setup (invariant 5)

Work-Specific writes (the plan in `tasks/<slug>.md`) land on `feature/<slug>` — never on a protected branch. The Core State roadmap-link edit (Step 5 above) routes per the taxonomy. Routing and mechanics: `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (`/sparkle:plan` row: `feature/<slug>`, created at plan time off `origin/<pr_target>`, holds the plan and later the implementation; PR target `pr_target`, but **no PR is opened by this command** — `/sparkle:archive` opens it).

```
IF feature/<slug> already exists (discovery index):
    └─> Switch to it (or its worktree, if one exists per git worktree list)
ELSE:
    └─> Create it off origin/<pr_target> (the feature base ref — branch-routing.md
        § Base Ref by Bucket; collapsed, == origin/<metadata_branch>) per the
        auto-branching sequence in branch-routing.md, switch to it
```

From this point on, `.sparkle/tasks/<slug>.md` (and the roadmap-link edit) may be read and edited directly in this checkout — it is the file this command is about to write (the invariant-6 exception).

---

### Step 0.5: Agent Rules Index Check

**Purpose**: Ensure user-supplied agent rules are indexed and current before planning.

1. Check if any rule files exist on the metadata branch:
   `git ls-tree -r --name-only <metadata_branch> .sparkle/agent-rules/` (filter `*.md`).
   - If no matches: No agent rules configured (optional). Skip to next step.
   - If matches found: Continue.

2. Check if the index exists: `git show <metadata_branch>:.sparkle/agent-rules-index.md`.
   - If missing: Agent rules found but not indexed. Run the `/sparkle:rules-index` workflow inline (its writes route per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`), then continue.
   - If present: Agent rules index exists. Continue.

3. Check if reindex is needed by comparing last-commit times on the metadata branch:
   `git log -1 --format=%ct <metadata_branch> -- .sparkle/agent-rules/` vs
   `git log -1 --format=%ct <metadata_branch> -- .sparkle/agent-rules-index.md`.
   - If any rule file is newer than the index: Run the `/sparkle:rules-index` workflow inline.
   - Otherwise: Agent rules index is current.

---

### Step 1: Check for Interrupted Planning (RESUMPTION)

**FIRST ACTION**: Check if planning was previously interrupted.

**Read**: `.sparkle/tasks/<slug>.md` Execution State section (from the feature-branch checkout)

```
IF tasks/<slug>.md Execution State shows "Build Status: RUNNING" AND "Current Phase: PLAN":
    ├─> READ the task file completely
    ├─> CHECK if task file already has a partial plan (Implementation Roadmap section)
    ├─> IF partial plan exists:
    │   ├─> Log: "🔄 RESUMING INTERRUPTED PLANNING"
    │   ├─> Review what's already documented
    │   └─> Continue from where planning left off
    └─> ELSE: Start fresh planning
ELSE:
    └─> This is a NEW planning session → PROCEED to Step 2
```

**Update `tasks/<slug>.md` Execution State section:**
```markdown
**Build Status**: RUNNING
**Current Phase**: PLAN
**Current Step**: Planning in progress
```

---

### Step 2: Verify Roadmap Feature Link (Level 2-4 Only)

**Purpose**: Link tasks to product roadmap features for traceability.

**Skip if**: Level 1 task OR task already has `feature: <feat-slug>` frontmatter (or `**Roadmap**` header)

```
1. LIST features from the metadata branch:
   ├─> git ls-tree --name-only <metadata_branch> .sparkle/roadmap/
   │   (per-feature files; exclude the versions/ subdirectory)
   ├─> Determine "next" and "active" versions from
   │   git show <metadata_branch>:.sparkle/roadmap/versions/<version-slug>.md
   └─> IF no roadmap/ directory exists: log "📋 No roadmap features yet"

2. DISPLAY available features from "next" and "active" versions
   └─> List: slug, name, version, status — read each feature's frontmatter via
       git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md (exclude released)

3. PROMPT user:
   ├─> [1-N] Select existing feature
   ├─> [C]   Create new feature — runs the /sparkle:roadmap feature create
   │         workflow (admin op on chore/sparkle-admin per branch-routing.md)
   └─> [S]   Skip (with warning)

4. EXECUTE selection:
   ├─> Selected existing: Add feature: <feat-slug> frontmatter + Roadmap/Branch
   │   header fields to tasks/<slug>.md (Work-Specific, always commits on
   │   feature/<slug>), AND update linked_tasks in
   │   .sparkle/roadmap/<feat-slug>.md — roadmap/** is Core State, so
   │   ROUTE that edit per branch-routing.md § Memory File Taxonomy:
   │     - COLLAPSED (pr_target == metadata_branch): commit on the feature
   │       branch (rides the feature PR, as before — spec §4.1)
   │     - SPLIT (distinct pr_target): commit on chore/sparkle-admin
   │       (stash-around-checkout flow) — a feature-branch edit would land
   │       on pr_target/dev and be invisible to discovery
   ├─> Created new: link as above once the feature file exists
   └─> Skipped: Log warning — task proceeds without a roadmap link
```

**`tasks/<slug>.md` header additions when linked:**
```markdown
**Roadmap**: newsletter-distribution
**Branch**: feature/<slug>
```

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before the planning-agent dispatch. Its purpose: enforce canonical naming from the c4 glossary in the produced plan.

**Procedure**:

If `git show <metadata_branch>:.sparkle/c4/c4-glossary.md` fails (file absent on the metadata branch):
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** the glossary via `git show <metadata_branch>:.sparkle/c4/c4-glossary.md`.
2. **Scope resolution**:
   - **Read** the task file (`.sparkle/tasks/<slug>.md`) for any component-scope hint
   - If hint names component(s): scope = those components
   - Else: system-wide
3. **Build the Term Pack** capped at ~2KB:
   - System-wide canonicals (top 30 most-frequent) + in-scope component glossaries (full) + all bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** into the planning-agent dispatch prompt using this block:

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

5. After plan generation, parse the plan output for `NEW_TERMS_INTRODUCED:`. Surface to the user:

```
⚠ N new term(s) introduced this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.

---

### Step 3: Generate Feature Specification (CRITICAL STEP)

> ⚠️ **THIS IS THE MOST IMPORTANT STEP OF PLANNING**
>
> A feature without a clear, validated specification will fail to deliver value.
> Getting this right prevents wasted implementation effort.
>
> **MANDATORY**: Load acceptance criteria requirements:
> `${CLAUDE_PLUGIN_ROOT}/context/acceptance-criteria-requirements.md`

**Purpose**: Spawn the **Spec Writer Agent** to generate a draft specification from product context and codebase analysis. This replaces manual Q&A — the agent reads context and produces a concrete spec for human review.

---

#### 3.1: Spawn Spec Writer Agent

**Before spawning, update `tasks/<slug>.md` Execution State:**
```markdown
**Current Step**: Step 3 - Spec Writer Agent - RUNNING
**Step Started**: [timestamp]
```

**Model selection by complexity:**

| Level | Model | Rationale |
|-------|-------|-----------|
| Level 2 | Sonnet | Requirements straightforward, formalize what's known |
| Level 3 | Sonnet | Deeper analysis, structured output |
| Level 4 | Opus | Complex system interactions, multiple personas, distributed concerns |

**Agent tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:spec-writer-agent"  # methodology = system prompt (cached)
- model: [sonnet for L2-L3, opus for L4]   # per-invocation override of the agent's default model
- run_in_background: false      # blocks; the written spec + return come back as the tool result — consume it directly
- description: "Write spec for <slug>"
- prompt: [See Spec Writer Agent Prompt below — variable task context only]
```

**Spec Writer Agent Prompt Template:**
```
You are a Spec Writer Agent generating a feature specification.

## Your Task
Generate a draft specification for: [SLUG] - [TASK_NAME]
Complexity: Level [N]

## Task Context
[PASTE from .sparkle/tasks/<slug>.md]:
- Full task description
- Feature name and linked roadmap item

## Discovery Context
[PASTE the discovery result: metadata_branch, in-flight index]

## Startup Reads (batch — one parallel turn)
Your methodology is your **system prompt** (dispatched as `sparkle:spec-writer-agent`) —
already loaded; do NOT read it from disk. Per
`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md` Rule 1, your FIRST action
issues ALL of the following reads TOGETHER in a single message (parallel calls), never
one-per-turn — none of their paths depend on another's contents:
1. git show <metadata_branch>:.sparkle/product.md — personas, user flows, NFRs
2. git show <metadata_branch>:.sparkle/standards.md — guiding principles, conventions
2b. git show <metadata_branch>:.sparkle/architecture.md — architecture patterns
3. git show <metadata_branch>:.sparkle/technology.md — tech stack, components, APIs
4. git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md — feature context
   (and its version file: git show <metadata_branch>:.sparkle/roadmap/versions/<version-slug>.md)

Then explore the codebase to find:
- Existing UI components, pages, navigation structure
- Existing API endpoints and data models
- Similar features already implemented
- Patterns to follow

## Output
Write the Specification section following your methodology template.
Save directly to: .sparkle/tasks/<slug>.md
(in the active feature/<slug> checkout — the orchestrator commits it;
add the ## Specification section after the Task Description section)

Be concrete. Reference actual files and patterns from the codebase.
Be honest about confidence levels — flag LOW confidence for creative exploration.
```

**The dispatch blocks and returns the agent's result** — consume it directly (no polling, no notification wait).

---

#### 3.2a: Taxonomy Lint Gate (HARD GATE — runs before human review)

> **Load before this step**: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`

After the Spec Writer Agent writes the draft, immediately run the taxonomy linter against the just-written task file **before** presenting it to the human.

**Linter invocation:**

Apply all rules in `taxonomy-linter.md` against `.sparkle/tasks/<slug>.md`. Produce the structured violation output.

**If result is CLEAN (zero errors, zero warnings):**

Continue to Step 3.2 (Human Review) without comment. Append `[Taxonomy: CLEAN]` to the spec summary header.

**If result is PASS WITH WARNINGS (zero errors, warnings only):**

Continue to Step 3.2, but surface the warnings in the human review block so the human can decide whether to accept them.

**If result is FAIL (any errors):**

DO NOT present the draft to the human yet. Initiate the re-prompt loop:

```
TAXONOMY LINT FAILED — [N] error(s) found. Re-prompting Spec Writer.
Retry 1 of 2.
```

**Re-prompt the Spec Writer Agent** (same model, same context) with the following addition to the original prompt:

```
## Taxonomy Lint Violations (MUST FIX)

The draft you wrote contained the following taxonomy errors.
Fix every ERROR before re-writing the Specification section.
Do NOT invent new AC categories — use the canonical mapping table in
${CLAUDE_PLUGIN_ROOT}/context/canonical-taxonomy.md.

[Paste structured violation list here]

Rewrite only the affected sections. Preserve all unaffected content.
```

**The re-dispatch blocks and returns — then run the linter again.**

**If still FAIL after retry 1:** Repeat (retry 2 of 2) with the new violation list.

**If still FAIL after retry 2:** STOP. Do NOT commit the draft. Output:

```
TAXONOMY ENFORCEMENT FAILURE
Task: <slug>

The Spec Writer Agent failed to produce a taxonomy-clean draft after 2 retries.
Remaining violations:
[full violation list]

Resolution options:
  A. Accept the suggested canonical mappings by replying "apply mappings" — the
     orchestrator will apply the Hint suggestions and re-run the linter once more.
  B. Amend canonical-taxonomy.md to add a new prefix (for genuinely novel categories)
     then re-run /sparkle:plan <slug>.

The task file has NOT been updated with a non-canonical draft.
```

STOP — do not proceed to Step 3.2.

---

#### 3.2: Human Review of Specification

**After the Spec Writer Agent completes**, present the specification to the human for review:

```
SPECIFICATION DRAFT COMPLETE

Task: <slug> - [TASK_NAME]
Spec Writer: [model used]

Please review the specification in .sparkle/tasks/<slug>.md:

Key fields to validate:
  - Invocation Method: [summary]
  - Success Criteria: [summary]
  - Acceptance Criteria: [count] criteria defined
  - Creative Exploration: [Yes/No — if Yes, what questions]

Options:
  [A] Approve — specification is concrete, proceed to codebase analysis
  [B] Adjust — I'll make changes, then approve
  [C] Creative needed — flag for /sparkle:creative to explore design questions
```

**If human approves (A)**: Proceed to Step 4.
**If human adjusts (B)**: Wait for edits, then proceed to Step 4.
**If human flags creative (C)**: Record creative needs, proceed to Step 4.

---

#### 3.3: Creative Phase Decision

Based on the Spec Writer Agent's confidence assessment AND human review:

| Level | Spec Status | Action |
|-------|------------|--------|
| **Level 2** | All HIGH confidence, human approved | No creative needed, proceed |
| **Level 2** | Any LOW confidence fields | Flag `Creative: User Journey Design` |
| **Level 3** | All HIGH confidence, human approved | Creative optional (recommend for UI features) |
| **Level 3** | Any LOW confidence OR human flagged | **REQUIRED**: Flag appropriate creative phase |
| **Level 4** | Any status | **REQUIRED**: Creative phase (at minimum User Journey or Architecture) |

**Creative phases that may be flagged:**
- `User Journey Design` → `${CLAUDE_PLUGIN_ROOT}/agents/creative-user-journey-agent.md` — when invocation or success criteria need design exploration
- `Architecture Design` → `${CLAUDE_PLUGIN_ROOT}/agents/creative-architecture-agent.md` — when system design decisions are needed
- `Algorithm Design` → `${CLAUDE_PLUGIN_ROOT}/agents/creative-algorithm-agent.md` — when algorithmic approach needs exploration
- `UI/UX Design` → `${CLAUDE_PLUGIN_ROOT}/agents/creative-uiux-agent.md` — when interface design needs exploration

> When creative IS needed, the specification makes the creative phase **faster and more focused** — instead of "design the whole journey", it becomes "resolve these specific design questions identified in the spec."

---

#### 3.4: Finalize Specification in Task File

Ensure `tasks/<slug>.md` contains the complete specification with:

```markdown
## Specification

**Feature Type**: [End-User Feature | NFR/Infrastructure]
**Primary Persona**: [from product.md]
**Creative Exploration Needed**: [Yes: {specific questions} | No]

### Invocation Method
[filled by Spec Writer Agent, validated by human]

### Success Criteria
[filled by Spec Writer Agent, validated by human]

### Acceptance Criteria
[AC-ENTRY-1, AC-HAPPY-1, AC-ERROR-1, etc.]

### Scope Boundaries
[In scope, out of scope, dependencies, NFR implications]
```

**Update `tasks/<slug>.md` Execution State:**
```markdown
**Current Step**: Step 3 - Spec Writer Agent - COMPLETE
**Completed**: [timestamp]
```

---

### Step 4: Analyze Codebase

1. **Read standards** (`git show <metadata_branch>:.sparkle/standards.md`) to understand established patterns and Guiding Principles
2. **Identify relevant files and components**
3. **Understand existing patterns** and verify they align with standards.md
4. **Note integration points for user journey**
5. **Validate that the proposed approach respects Guiding Principles** — if the implementation plan would deviate from a documented principle, flag this explicitly with justification

---

### Step 5: Create Implementation Plan

1. **Follow complexity-specific planning rules** (loaded in Progressive Context Loading)

2. **Structure plan around specification:**
   - Implementation phases must map to the specification's acceptance criteria
   - Each phase should produce testable, demonstrable progress
   - **Final phase MUST deliver the complete entry-to-success flow defined in the Specification**

3. **Map implementation to concrete criteria from Specification:**
   ```
   For End-User Features:
   - Phase N must implement the Entry Point at [location] with [element]
   - Phase N must implement the Success Feedback showing [exact message]
   - Phase N must persist data to [specific location defined]

   For NFRs:
   - Phase N must implement the verification method defined
   - Phase N must achieve the specific metrics defined
   ```

4. **Plan test strategy (REQUIRED — fills the Test Strategy section in task file):**

   a. **Read the Testing Patterns section** of `git show <metadata_branch>:.sparkle/standards.md` to understand project conventions
   b. **Identify existing test files** for the components being modified — prefer extending these over creating new files
   c. **Fill the Test Strategy section** in `tasks/<slug>.md`:
      - Set overall emphasis and target test count (guided by standards.md defaults)
      - List which test files to create vs extend
      - Document what NOT to test and why
      - Assign per-phase test counts and key behaviors to verify
   d. **Test count guidelines** (override with project-specific norms from standards.md if available):
      - Single function/method: 3-6 tests
      - Single component/module: 6-12 tests
      - Multi-component feature: 10-20 tests
   e. **Plan tests that verify the ACTUAL user journey:**
      - Unit tests for components
      - **E2E test that starts at [Entry Point Location] and ends at [Success Indicator]**
      - E2E test MUST use the concrete values from Specification (not abstract assertions)
      - For NFRs: verification tests using exact method defined in Specification

4b. **Pin new source files (REQUIRED — fills the "New Source Files" list in the Implementation Roadmap):**

   a. **Read the Code Organization Patterns section** of `git show <metadata_branch>:.sparkle/standards.md` (and `architecture.md` → component **Source extensions**) to learn the binding extension for each target directory/role.
   b. **List EVERY new source file** the plan will create — including hooks, utilities, types, and schemas, not just components — each with its **explicit path AND extension** resolved from that convention. Mark files being modified as "extend".
   c. **Never leave a new file's extension to be guessed at build time.** If the convention is silent for a directory, resolve it as the **dominant extension of that directory** (`git ls-files <dir>` mode) and record that — do NOT defer to "match nearby files," which can anchor on a wrong-role neighbor (e.g. a `.jsx` component next to a `.ts` hook).

5. **For NFRs without automated verification:**
   - Include documentation phase as explicit deliverable
   - Documentation is a required artifact, not optional

6. **Document plan in `tasks/<slug>.md`** (Test Strategy, Implementation Roadmap, and Creative Phases sections)

---

### Step 6: Finalize

1. **VALIDATION GATE - Verify Specification is Concrete (BLOCKING)**

   > ⛔ **DO NOT mark PLANNING_COMPLETE** until this checklist passes:

   **For End-User Features:**
   - [ ] Invocation Location is concrete (exact page/screen, not "in the UI")
   - [ ] Invocation Element is concrete (exact button/link/command, not "a button")
   - [ ] Success Message is concrete (exact text, not "a success message")
   - [ ] Success Verification Location is concrete (exact page/path, not "in the system")
   - [ ] Data Persistence is concrete (exact table/collection, not "in the database")
   - [ ] At least AC-ENTRY-1 and AC-HAPPY-1 acceptance criteria exist

   **For NFRs:**
   - [ ] Test Method is concrete (exact command/tool, not "run tests")
   - [ ] Success Metrics are concrete (specific numbers, not "good performance")
   - [ ] Observable Location is concrete (exact dashboard/log, not "in metrics")

   **For ALL tasks:**
   - [ ] Specification reviewed and approved by human (Step 3.2)
   - [ ] Implementation approach respects Guiding Principles in standards.md
   - [ ] No undocumented deviations from established architectural patterns

   **IF ANY checkbox fails**: Return to Step 3 and resolve, or flag Creative Phase.

2. **Emit the itinerary and confirm it at THIS gate** (no new approval step — the
   plan approval the human is already giving is the confirmation).

   The itinerary is the path this work item commits to taking through the workflow
   graph. See `${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md` for the full
   contract; the rules that bind here:

   - It is a **path template, not an unrolled sequence.** It fixes which nodes are
     visited, their order, which optional nodes are in or out, and every loop's
     budget ceiling. It does **not** fix how many times a loop body runs — a phase
     that fails its tests once is not a deviation.
   - Include `shape.creative` only if Step 2 below flags a creative phase; include
     `prove.uat` only if this repo has UAT configured and the task ships an
     end-user journey. Those are the optional nodes, and what you choose here is
     what conformance is judged against.
   - Set `make.phase-each`'s budget to the phase count from the Implementation
     Roadmap. The graph declares that ceiling as `plan:phase_count` precisely
     because only planning knows it.
   - Record `confirmed_by` as the human who approved the plan. An itinerary nobody
     confirmed is not a commitment, and the validator rejects it.

   Write it into the task file's `## Workflow Provenance` section (the template
   ships the section, so fill it rather than inventing a shape), then check it:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md
   ```

   **Obey the exit code.** There is no override flag. From here on, every node
   entered is checked against this itinerary, and any step outside it fails the
   run rather than being absorbed. If the plan turns out to be wrong mid-flight,
   that is an `amend` / `replan` / `restart` — recorded, human-approved, and with
   the lesson captured in all three cases. It is not something to quietly diverge
   from.

3. **Set Creative phases** (from Step 3.3 decision):
   - Level 4: Creative phase REQUIRED (at minimum User Journey or Architecture Design)
   - Level 3: REQUIRED if Spec Writer flagged LOW confidence or human flagged creative
   - Level 2: REQUIRED only if Spec Writer flagged LOW confidence on critical fields

4. **Mark status**: `**Status**: PLANNING_COMPLETE` in the `tasks/<slug>.md` header and `status: PLANNING_COMPLETE` in its frontmatter

5. **Update `tasks/<slug>.md` Execution State:**
   ```markdown
   **Build Status**: IDLE
   **Current Phase**: [CREATIVE if flagged, BUILD if not]
   **Can Resume**: NO
   ```

6. **Commit and push the plan (invariant 5 — see branch-routing.md):**
   - On `feature/<slug>` (Work-Specific), commit `.sparkle/tasks/<slug>.md` with a conventional message, e.g. `plan(<slug>): planning complete (Level [X], [N] phases)`
   - The `linked_tasks` edit to `.sparkle/roadmap/<feat-slug>.md` is Core State — ROUTE it per branch-routing.md § Memory File Taxonomy, same as Step 2:
     - COLLAPSED (pr_target == metadata_branch): commit alongside the plan on `feature/<slug>` (rides the feature PR, as before — spec §4.1)
     - SPLIT (distinct pr_target): commit on `chore/sparkle-admin` (stash-around-checkout flow) — a feature-branch edit would land on pr_target/dev and be invisible to discovery
   - Push to origin
   - **Do NOT open a PR** for the feature branch — the plan rides on it with the later implementation; `/sparkle:archive` opens (or extends) the PR to `pr_target`

7. **Final display:**
   ```
   PLANNING COMPLETE

   Task: <slug> ([feature name])
   Complexity: Level [X]
   Branch: feature/<slug> (pushed to origin)
   Phases: [N]
   Creative: [flagged type(s) | not required]

   Next likely: [/sparkle:creative <slug> if a creative phase was flagged (Level 3-4,
                 or Level 2 with LOW confidence), otherwise /sparkle:build <slug>]
   ```

## Usage

```
/sparkle:plan <task-slug>        # Plan an existing task
/sparkle:plan <feat-slug>        # Create a task for the feature and plan it
```

## Next Steps

- **Level 2 (journey clear):** `/sparkle:build <slug>`
- **Level 2 (journey unclear):** `/sparkle:creative <slug>` (optional, recommended)
- **Level 3:** `/sparkle:creative <slug>` (required for user journey design)
- **Level 4:** `/sparkle:creative <slug>` (required)