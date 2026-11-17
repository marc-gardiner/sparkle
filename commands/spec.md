---
description: Shape work before it is built: an idea into a feature spec, a question into graded evidence, or one task into its spec
argument-hint: <idea | question | task-slug> [--topic] [--mode <mode>]
---

# SPARKLE-SPEC Command — Shaping Work

One command for deciding what to build before building it. It runs at two levels, with Scout
(`${CLAUDE_PLUGIN_ROOT}/context/scout.md`) between them:

```
idea ──► feature spec ──► Scout: split into tasks, ──► task spec (per task that keeps spec)
         purpose, success   each naming the success     options when a decision is open,
         criteria, design   criteria it covers          then acceptance criteria, tests, phases
         (approved whole)

question ──► research: graded outside evidence ──► (on a task slug) back into that task's spec
```

What it is given decides which stage runs (`§ Route by what was asked`). Each stage lives in its
own file; this command runs the preflight once, and the stage files start after it.

A task spec runs these steps, in this order. Each is a heading below, and the headings are the
names to cite:

1. Route by what was asked
2. Resolve and Start the Task (write the task file, branch setup, research when asked for)
3. Options, when a decision is open
4. Generate the specification (spawn the spec writer agent, the taxonomy lint gate, human review,
   open decisions, finalize the specification in the task file)
5. Analyze Codebase
6. Create Implementation Plan
7. Taxonomy lint of the whole file
8. Finalize and hand off

## Entry

Flags: --topic, --mode landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`**, then route. Routing is this
command's slug resolution; which later preflight steps run depends on the stage it picks:

| Stage | Preflight deltas |
|---|---|
| Feature spec | No work item exists until the spec is approved, so the branch sync, the checkout, the phase gate and the rules-index check do not run (the rules-index check commits; `context/spec/feature-spec.md` reads the rules directly instead). The clean-tree check covers **the current checkout only**: other worktrees are other people's in-flight branches. |
| Research on a topic | Research runs before a plan exists: the branch sync, the checkout and the phase gate do not run. |
| Task spec (research on a task slug included) | Every step. The phase gate runs the **Phase Gate: /sparkle:spec** section of `phase-gates.md`, after `§ Write the task file` has written it. The rules-index check is `context/agent-rules-loading.md` § Index Freshness, run in the task's checkout once that step has made it: the index's hashes against the rule files, never commit or file times, which give different answers on different machines for the same commit (`docs/quality-programme-design.md § The rules index proves itself current by hash`). |

Hold the discovery
index in memory and pass it to every subagent dispatched below.

---

## Route by what was asked

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty or blank:
    STOP with:
    "Usage: /sparkle:spec \"<idea>\"                  # talk an idea into a feature spec and tasks
            /sparkle:spec \"<question>\"              # settle a question with graded evidence
            /sparkle:spec <topic-slug> --topic        # research a free topic
            /sparkle:spec <task-slug> [--mode <mode>] # spec one task from a Scout graph

     To see the next ready task: /sparkle:go"

IF --topic was passed:
    → RESEARCH on the first word as a topic slug (with --mode when given)

IF the first word is a slug (kebab-case, no spaces), RESOLVE it:
    ├─> task_match  = slug in the discovery index (in-flight <type>/<slug>)
    │                 OR bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/tasks/<slug>.md exists
    ├─> graph_match = git grep -l -F "  - slug: <slug>" <metadata_branch> -- .sparkle/roadmap/
    │                 (fall back to the same command on `origin/sparkle/admin`, where a graph waits until
    │                 its admin PR merges — `context/scout.md § Commit`)
    └─> feat_match  = bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<slug>.md exists
                      (same fallback)

    task_match or graph_match → TASK SPEC (resolve and start the task; with --mode, research runs at the research step)
    feat_match, with a tasks: graph → ask one question:
        "<slug> is a feature.
          A. Its next ready task: <task-slug>   (scripts/scout-ready.sh; when none is
             ready, name what each task waits on instead of offering A)
          B. Rework the feature spec — Scout re-splits it; tasks already done stay"
        A → TASK SPEC on <task-slug> (a task that drops spec: STOP, "<task-slug> drops spec, so it needs none. [drops spec]" then "Fix: /sparkle:build <task-slug>")
        B → FEATURE SPEC on <slug>
    feat_match, no tasks: graph → FEATURE SPEC on <slug>
    no match → STOP with:
        "There is no task or feature named <slug>. [unknown slug]
         Fix: describe the new work: /sparkle:spec \"<idea or question>\""

ELSE (free text):
    --mode was passed                                            → RESEARCH on the
                                                                   question as a topic
    asks to settle something with outside evidence (build or buy, which library or
    service, how others solve it, whether an approach holds up) → RESEARCH on the
                                                                   question as a topic
    describes something to build or change                       → FEATURE SPEC
    unclear → ask one multiple-choice question:
        "Build something, or settle a question?
          A. Build something — talk it into a feature spec and a graph of tasks
          B. Settle a question — research it with graded outside evidence"
```

### The stages

Load only the file for the stage the routing step picked:

- **FEATURE SPEC** — read `${CLAUDE_PLUGIN_ROOT}/context/spec/feature-spec.md` and follow it: the
  conversation, the approval before any file is written, the design doc, the numbered success criteria, and Scout.
- **RESEARCH** — read `${CLAUDE_PLUGIN_ROOT}/context/spec/research.md` and follow it from its
  first step after the preflight. Hand it the argument with `--topic` and `--mode` exactly as
  given; for a free-text question, derive a topic slug per
  `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`, pass `--topic`, and give it the question as the
  research question. A topic run's handoff is read by no task spec, so tell the user where it is.
- **TASK SPEC** — `§ Resolve and Start the Task` below. It loads
  `${CLAUDE_PLUGIN_ROOT}/context/spec/research.md` only when research is asked for
  (`§ Research`), `${CLAUDE_PLUGIN_ROOT}/context/spec/design-options.md` only when a decision is
  open (`§ Options`), and dispatches the spec writer (`§ Spawn the spec writer agent`).

---

## The Task Spec

Specifies one task that keeps `spec` in a feature's Scout graph: options when a decision is open,
then its acceptance criteria, the tests, and the order of the work. Scout already decided what the
task covers and that it fits one session; this stage does not re-scope it.

**Reads (via `git show` — never the local working tree):**
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/tasks/<slug>.md` - In-flight task state
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/tasks/<slug>.md` - Completed-task lookups
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` - The feature, its `success_criteria:` and Scout's `tasks:` graph (this task's goal, covers, steps, files, model)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/design/<feat-slug>-design.md` - The approved design, when the feature has a feature spec
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/versions/<version-slug>.md` - Version gates and feature listings
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md`, `quality.md`, `agent-rules/_learned/*.md` - read by the spec writer (`§ Spawn the spec writer agent`)
- `.sparkle/sparkle-config.md` - `metadata_branch`, `protected_branches`, plugin version (config bootstrap)

**Updates (on `<type>/<slug>` — committed and pushed, no PR yet; `/sparkle:close` opens it):**
`.sparkle/tasks/<slug>.md`, and the option records in `.sparkle/design/` when the options step runs. There is
no registry file: the task registry **is** `git ls-tree <metadata_branch> .sparkle/tasks/` plus the
in-flight branch tips from discovery.

**Before starting**: read `${CLAUDE_PLUGIN_ROOT}/context/stages/spec.md` — the spec steps and the
task-file layout, the same for every task.

### Resolve and Start the Task

```
IF task_match:
    SET slug = identifier                       (a task already started)
    READ its graph entry too, when there is one
    CONTINUE to Branch setup

IF graph_match:
    ├─> SET slug = identifier, feat_slug = the feature file's slug
    ├─> READ the task's graph entry (goal, covers, steps, dropped, files, design_questions)
    ├─> IF `spec` is in the entry's `dropped` list:
    │       STOP with "<slug> drops spec, so it needs none. [drops spec]" then "Fix: /sparkle:build <slug>"
    ├─> RUN scripts/scout-ready.sh --ref <metadata_branch> on the feature file:
    │       blocked → STOP with "<slug> waits on <the tasks it waits on>. [blocked]" then "Fix: /sparkle:go"
    │       done    → STOP with "<slug> has already landed. [done]" then "Fix: /sparkle:go"
    │       in-progress → continue; its branch already exists and the task-file step uses it
    └─> GOTO Write the task file
```

**A design-question task** keeps `spec` and drops `build` (`steps: [spec, close]`): Scout split it
out to answer an open design question for the tasks that wait on it. It runs the steps up to and including Options,
then ends (`§ A design-question task ends here`); it has no acceptance criteria to write.

#### Write the task file (the first time a task from a graph is specified)

Write the task file the first time a task from a graph is specified.

```
1. CHECK the slug for collisions per ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md against
   discovery (in-flight branches) and git ls-tree <metadata_branch> .sparkle/tasks/
   — on conflict offer (a) continue on the existing branch (b) re-scout the feature (c) abort.
   The slug is the graph entry's: never derive a second one.

2. CREATE the task's branch (the mechanics of Branch setup):
   └─> <type>/<slug>, <type> the graph entry's `type` (feat, fix, docs ...; a design-question
       task is docs), branched off origin/<pr_target> (the task branch's base ref —
       branch-routing.md § Base Ref by Bucket; collapsed, == origin/<metadata_branch>)
       with `git switch --no-track -c <type>/<slug> origin/<pr_target>`, so it does not
       track the base branch; switch to it

3. CREATE task file from template (on the task branch):
   ├─> Read ${CLAUDE_PLUGIN_ROOT}/templates/task-template.md
   ├─> Fill in:
   │   - Frontmatter: slug: <slug>, feature: <feat_slug>, status: INITIALIZED
   │   - Task Title: [the graph entry's goal]
   │   - Status: INITIALIZED
   │   - Roadmap: [feat_slug]
   │   - Branch: <type>/<slug>
   │   - Task Description: [the graph entry's goal, the success criteria it covers
   │     (id and text, from the feature file), its files, and the feature description;
   │     then a line `**Covers**: SC-1, SC-2`, the entry's `covers` ids, or `none` for `[]`]
   └─> Write to .sparkle/tasks/<slug>.md

4. LOG:
   "Started task <slug> from feature [feat_slug]'s graph
    Branch: <type>/<slug>"
```

The roadmap feature file is not edited: the graph already lists this task.

#### Branch setup

`/sparkle:spec` is where `<type>/<slug>` first comes into existence. Work-specific writes land on
`<type>/<slug>` — never on a protected branch. Routing and mechanics:
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (`/sparkle:spec` row: `<type>/<slug>`, created
off `origin/<pr_target>`, holds the spec and later the implementation; PR target `pr_target`, but
**no PR is opened by this command** — `/sparkle:close` opens it).

```
IF <type>/<slug> already exists (discovery index):
    └─> Switch to it (or its worktree, if one exists per git worktree list)
ELSE:
    └─> Create it off origin/<pr_target> (the task branch's base ref — branch-routing.md
        § Base Ref by Bucket; collapsed, == origin/<metadata_branch>) per the
        auto-branching sequence in branch-routing.md (`--no-track`, so it does not track
        the base branch), switch to it
```

From this point on, `.sparkle/tasks/<slug>.md` may be read and edited directly in this checkout — it
is the file this command is about to write (the one exception to reading through `git show`).

Then run the preflight's phase gate (**Phase Gate: /sparkle:spec**).

#### Research (only when asked for)

Research runs on a task when `--mode` was passed with its slug, or when the human picks it at
the options step. Read `${CLAUDE_PLUGIN_ROOT}/context/spec/research.md` and run it on `<slug>` (with `--mode`
when given), in this checkout: the task file now exists, so research scopes itself to it. When it
ends with option A, its handoff (`.sparkle/research/<slug>-*-handoff.md`) is in this checkout, and
this run carries on at the options step; the spec writer's dispatch pastes the handoff into its prompt. Option B
or C ends the run where research says.

---

### Options (when a decision is open)

A decision is open when the task is a design-question task, when the task file's Design Decisions
section has a decision still pending, or when human review or the open-decisions table flags one (`§ Human Review of Specification`, `§ Open Decisions`). Otherwise skip to `§ Generate the specification`.

When the open question is one only outside evidence settles — build or buy, which library or
service, an area this project has never touched — and research has not run in this invocation,
ask once: "Research it first, or lay out the options now?"

Read `${CLAUDE_PLUGIN_ROOT}/context/spec/design-options.md` and follow it for this task: it
works through each open decision itself, with one lens file per kind (user journey, architecture,
UI/UX, algorithm), records the option chosen and why in `.sparkle/design/`, and marks the decision
done in the task file. The
user-journey record keeps its path, `.sparkle/design/<slug>-*-user-journey.md`, because
`/sparkle:verify`'s walk reads it there.

#### A design-question task ends here

Commit the option records and the task file on `<type>/<slug>` and push (as `§ Finalize and hand off`, item 3), then
show:

```
<slug> · spec done
Design question answered.

Task:     <slug> ([feature name])
Branch:   <type>/<slug> (pushed to origin)
Decision: [the option chosen, one line] → .sparkle/design/<slug>-<type>.md

Next likely: /sparkle:close <slug>   (in a fresh session: earlier steps' context adds cost; its close-out unblocks the tasks waiting on this answer)
```

Any other task carries on to `§ Generate the specification`, and the spec writer reads the options chosen.

---

## Glossary Loader (skippable when there is no glossary)

Run `${CLAUDE_PLUGIN_ROOT}/context/glossary-loader.md` before the spec writer dispatch. For this
command:

- **Scope**: component-scoped when the task file (`.sparkle/tasks/<slug>.md`) names one or more
  components; otherwise system-wide.
- **Inject into**: the spec writer's dispatch prompt.
- **New terms**: the spec writer's output.

---

### Generate the specification

Load the acceptance criteria requirements, which say what a testable criterion contains:
`${CLAUDE_PLUGIN_ROOT}/context/acceptance-criteria-requirements.md`

**Purpose**: Spawn the **Spec Writer Agent** to draft the specification from product context and
codebase analysis, for human review.

#### Spawn the spec writer agent

**Model:** the agent's own frontmatter, because a poor spec costs every phase after it
(`context/model-selection-strategy.md` § Scenario: Planning Phase). The task's `model` field is
for the agents that implement it (`context/model-map.md`).

**Agent tool call** (wait for its completion notification — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:spec-writer-agent"  # methodology = system prompt (cached)
- description: "OH · Write spec for <slug>"
- prompt: [See Spec Writer Agent Prompt below — variable task context only]
```

**Spec Writer Agent Prompt Template:**
```
You are a Spec Writer Agent generating a task specification.

## Your Task
Generate a draft specification for: [SLUG] - [TASK_NAME]

## Task Context
[PASTE from .sparkle/tasks/<slug>.md]:
- Spec task description
- Feature name, and this task's Scout graph entry (goal, covers, files, blocked_by)
- The feature success criteria this task covers (id and text) — its acceptance
  criteria together deliver these

## Approved Design
[ONLY when bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/design/<feat-slug>-design.md exists —
the feature has a feature spec. PASTE it. Omit this whole section otherwise.]

## Options Chosen
[ONLY when the options step recorded a decision for this task. PASTE each record's decision and
its reason from .sparkle/design/<slug>-*.md. Omit this whole section otherwise.]

## Research Handoff
[ONLY when Glob `.sparkle/research/<slug>-*-handoff.md` finds a file in this checkout —
research on <slug> ended with option A. PASTE it; if there are several, the newest by
modification time, and name the others in one line. Omit this whole section otherwise.]

## Discovery Context
[PASTE the discovery result: metadata_branch, in-flight index]

## Startup Reads (batch — one parallel turn)
Your methodology is your **system prompt** (dispatched as `sparkle:spec-writer-agent`) —
already loaded; do NOT read it from disk. Your FIRST action
issues ALL of the following reads TOGETHER in a single message (parallel calls), never
one-per-turn — none of their paths depend on another's contents:
1. bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md — purpose, personas, principles,
   architecture, layout, testing, stack, external systems (a section is absent when the
   project has no answer for it; its `## Sources` table says why)
1b. bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/quality.md — the quality topology (absent is
   normal: every dimension keeps its registry default)
2. bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md — feature context
   (and its version file: bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/versions/<version-slug>.md)

Then explore the codebase to find:
- Existing UI components, pages, navigation structure
- Existing API endpoints and data models
- Similar features already implemented
- Patterns to follow

## Output
Write the Specification section following your methodology template.
Save directly to: .sparkle/tasks/<slug>.md
(in the active <type>/<slug> checkout — this session commits it;
add the ## Specification section after the Task Description section)

Be concrete. Reference actual files and patterns from the codebase.

Return a short summary and your "Needs the owner" list only; the full text stays in the task file.
Be honest about confidence levels — flag LOW confidence where a decision is still open.
```

#### Taxonomy lint gate (runs before human review)

After the Spec Writer Agent writes the draft, immediately run the taxonomy linter against the
just-written task file **before** presenting it to the human.

**Linter invocation** — run the script and obey its exit code. Do not read `taxonomy-linter.md`
and apply the rules yourself; the script replaces that model-judgment step.

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh --quality "$Q" .sparkle/tasks/<slug>.md
```

The topology goes in because the linter's `verification-method` check checks the spec against it: every dimension `quality.md`
raises to `enforce` needs a criterion naming it, and a criterion may not name an `off` one. It
is the copy the Spec Writer read (1b above). When `<metadata_branch>` has none, the linter
uses the registry's defaults, which raise nothing.

**If exit 0 and the report says CLEAN:** continue to human review without comment.
Append `[Taxonomy: CLEAN]` to the spec summary header.

**If exit 0 and the report says PASS WITH WARNINGS:** continue to human review, but surface the
warnings in the human review block so the human can decide whether to accept them.

**If exit 2:** the linter could not read its allow-lists, or the topology check could not
run. STOP and report the script's own stderr — an unreadable taxonomy is not a clean one —
then `Fix: <the thing that stderr names>`.

**If exit 1 (FAIL, one or more errors):**

DO NOT present the draft to the human yet. Initiate the re-prompt loop:

```
TAXONOMY LINT FAILED — [N] error(s) found. Re-prompting Spec Writer.
Retry 1 of 2.
```

**Re-prompt the Spec Writer Agent** (same model, same context) with the following addition to
the original prompt:

```
## Taxonomy Lint Violations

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
The spec draft for <slug> still breaks the taxonomy after 2 retries, so it was not saved. [TAXONOMY ENFORCEMENT FAILURE]
Remaining violations:
[full violation list]

The task file has NOT been updated with a non-canonical draft. A genuinely new category
needs a new prefix in canonical-taxonomy.md; that is a change to make by hand, then
re-run /sparkle:spec <slug>.
Fix: reply "apply mappings" and the session applies the Hint suggestions, then runs the
linter once more (the linter still decides: a hint is a new draft to be re-checked, never
a waiver of the violation it came from)
```

STOP — do not proceed to human review.

#### Human Review of Specification

**After the Spec Writer Agent completes**, present the specification to the human for review:

```
<slug> · specification draft done

Task: [TASK_NAME]
Spec Writer: [model used]

Please review the specification in .sparkle/tasks/<slug>.md:

Key fields to validate:
  - Invocation Method: [summary]
  - Done when: [summary]
  - Acceptance Criteria: [count] criteria defined
  - Covers: [the feature success criteria this task delivers]
  - Needs you: [None | the "Needs the owner" list the Spec Writer returned; nothing else is asked]
  - Choices made for you: [the count] in Design Exploration Needed, for review, not asked

Options:
  [A] Approve — specification is concrete, proceed to codebase analysis
  [B] Adjust — I'll make changes, then approve
  [C] Options needed — lay out the options for an open decision first
```

With no one to ask (a headless `claude -p` run), end the reply with the review block and a line
that starts `DECISION_NEEDED: approve specification`, and stop. The caller answers in the next turn
(the benchmark harness does this from a declared resolution), and that answer is the human's
choice among A, B and C. Never treat silence as approval.

**If human approves (A)**: Proceed to Analyze Codebase.
**If human adjusts (B)**: Wait for edits, then proceed to Analyze Codebase.
**If human picks options (C)**: Record the decision in the task file's Design Decisions section,
run the options step, then dispatch the spec writer again (with its `## Options Chosen` block) and
review the new draft.

#### Open Decisions

Based on the Spec Writer Agent's confidence assessment AND human review:

| Spec Status | Action |
|------------|--------|
| All HIGH confidence, human approved | No decision open, proceed |
| Any LOW confidence field, or human picked (C) | Record the decision the field needs, run the options step, then re-dispatch the spec writer — and say plainly that Scout missed a design question, so the reflection can record it |

**Decisions that may be recorded** (the lens that answers each runs in the options step):
- `User Journey` — when invocation or the done-when conditions need exploring
- `Architecture` — when system design decisions are needed
- `Algorithm` — when the algorithmic approach needs exploring
- `UI/UX` — when interface design needs exploring

#### Finalize Specification in Task File

Ensure `tasks/<slug>.md` contains the complete specification with:

```markdown
## Specification

**Work Item Type**: [End-User Feature | NFR Infrastructure]
**Primary Persona**: [from the profile's Personas]
**Design Exploration Needed**: [Yes: {specific questions} | No]

### Invocation Method
[filled by Spec Writer Agent, validated by human]

### Done when
[filled by Spec Writer Agent, validated by human]

### Acceptance Criteria
[AC-ENTRY-1, AC-HAPPY-1, AC-ERROR-1, etc.]

### Scope Boundaries
[In scope, out of scope, dependencies, NFR implications]
```

---

### Analyze Codebase

1. **Read the profile** (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md`) for the Principles and Architecture sections: established patterns and Guiding Principles
2. **Identify relevant files and components**
3. **Understand existing patterns** and verify they align with the profile's Principles and Architecture
4. **Note integration points for user journey**
5. **Validate that the proposed approach respects Guiding Principles** — if the implementation plan would deviate from a documented principle, flag this explicitly with justification

---

### Create Implementation Plan

1. **Follow the planning rules** in `context/stages/spec.md` (loaded before starting). One phase is the norm: Scout sized the task to one session

2. **Structure plan around specification:**
   - Implementation phases must map to the specification's acceptance criteria
   - Each phase should produce testable, demonstrable progress
   - **The final phase must deliver the complete entry-to-success flow defined in the Specification**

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

   a. **Read the Testing section** of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md` to understand project conventions
   b. **Identify existing test files** for the components being modified — prefer extending these over creating new files
   c. **Fill the Test Strategy section** in `tasks/<slug>.md`:
      - Set overall emphasis and target test count (guided by the profile's Testing section)
      - List which test files to create vs extend
      - Document what NOT to test and why
      - Assign per-phase test counts and key behaviors to verify
   d. **Test count guidelines** (override with project-specific norms from the profile's Testing section if it gives any):
      - Single function/method: 3-6 tests
      - Single component/module: 6-12 tests
      - Multi-component feature: 10-20 tests
   e. **Plan tests that verify the ACTUAL user journey:**
      - Unit tests for components
      - **E2E test that starts at [Entry Point Location] and ends at [Success Indicator]**
      - E2E test uses the concrete values from Specification (not abstract assertions)
      - For NFRs: verification tests using exact method defined in Specification

4b. **Pin new source files (REQUIRED — fills the "New Source Files" list in the Implementation Roadmap):**

   a. **Read the Layout section** of `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md` (its `New files` column) to learn the binding extension for each target directory/role.
   b. **List EVERY new source file** the plan will create — including hooks, utilities, types, and schemas, not just components — each with its **explicit path AND extension** resolved from that convention. Mark files being modified as "extend".
   c. **Never leave a new file's extension to be guessed at build time.** If the convention is silent for a directory, resolve it as the **dominant extension of that directory** (`git ls-files <dir>` mode) and record that — do NOT defer to "match nearby files," which can anchor on a wrong-role neighbor (e.g. a `.jsx` component next to a `.ts` hook).

5. **For NFRs without automated verification:**
   - Include documentation phase as explicit deliverable
   - Documentation is a required artifact, not optional

6. **Document plan in `tasks/<slug>.md`** (Test Strategy, Implementation Roadmap, and Design Decisions sections)

---

### Taxonomy lint of the whole file

The taxonomy lint gate linted the draft Specification before a human saw it. The task file now also
carries a Test Strategy and an Implementation Roadmap (the two steps just above), and the linter's
`test-strategy-headers` and `task-sections` checks cover those, so lint the whole file once more before it is committed. This is the same
check `/sparkle:build` runs again at its phase gate.

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh --quality "$Q" .sparkle/tasks/<slug>.md
```

Obey the exit code, as in the taxonomy lint gate:

- **Exit 0** (CLEAN or PASS WITH WARNINGS): continue to `§ Finalize and hand off`. Show any warnings in the
  final display.
- **Exit 2**: the linter could not read its allow-lists. STOP and report its stderr, then
  `Fix: <the thing that stderr names>`.
- **Exit 1** (ERROR): fix each violation in the section it names, then run the linter again.
  Two fixes at most, then STOP and report the remaining violations, then
  `Fix: correct <the sections they name> by hand and run /sparkle:spec <slug> again`. If a fix changed the
  Specification, show the changed sections to the human again (human review) before committing.
  Do NOT commit a file that fails the lint.

---

### Finalize and hand off

1. **VALIDATION GATE - Verify Specification is Concrete (BLOCKING)**

   > ⛔ **DO NOT finish this command** until this checklist passes:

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
   - [ ] Specification reviewed and approved by human
   - [ ] Every open decision answered in the options step, none still pending in Design Decisions
   - [ ] Implementation approach respects the Principles in the profile
   - [ ] No undocumented deviations from established architectural patterns

   **IF ANY checkbox fails**: Return to `§ Generate the specification` and resolve, or run the options step for the open decision.

2. **Say what comes next: build.** Every decision was answered in this run, so the plan view
   (`scripts/scout-ready.sh`) puts the task at build; there is nothing else to mark.

3. **Commit and push the spec (see branch-routing.md):**
   - On `<type>/<slug>` (Work-Specific), commit `.sparkle/tasks/<slug>.md`, and the `.sparkle/design/` records the options step wrote, with a conventional message, e.g. `spec(<slug>): specification complete ([N] phases)`
   - Push with `git push -u origin <type>/<slug>`
   - **Do NOT open a PR** for the task branch — the spec rides on it with the later implementation; `/sparkle:close` opens (or extends) the PR to `pr_target`

4. **Final display:**
   ```
   <slug> · spec done

   Task: <slug> ([feature name])
   Branch: <type>/<slug> (pushed to origin)
   Phases: [N]
   Options: [the decisions recorded in the options step | none open]

   Next likely: /sparkle:build <slug>   (in a fresh session: earlier steps' context adds cost)
   ```

## Usage

```
/sparkle:spec "<idea>"                         # talk an idea into a feature spec, then Scout's graph of tasks
/sparkle:spec "<question>"                     # settle a question with graded outside evidence
/sparkle:spec <topic-slug> --topic             # research a free topic
/sparkle:spec <task-slug>                      # spec a task from a Scout graph (or continue one already started)
/sparkle:spec <task-slug> --mode architecture  # research the task first, then spec it
/sparkle:spec <feat-slug>                      # spec the feature's next ready task, or rework its feature spec
```
