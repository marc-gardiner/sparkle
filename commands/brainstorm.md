---
description: Brainstorm an idea into a build-ready Sparkle task through conversation
argument-hint: [idea or feat-slug] [--offline]
---

# SPARKLE-_BRAINSTORM Command — Conversational Front-End

Turns an idea into a build-ready task through natural, one-question-at-a-time
dialogue — the superpowers brainstorming experience — producing the same
artifacts and meeting the same standard as `/sparkle:roadmap feature create` →
`/sparkle:plan` → `/sparkle:creative`, with complexity inferred silently (no L1–L4
prompt). The conversational engine is `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md`.

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Discovery (mandatory)

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch — `/sparkle:brainstorm` is a mutating command once the design is approved). Hold the result in memory for the duration of this command.

`--offline` skips the fetch with a `WARNING: cached refs only` banner.

Discovery also establishes `metadata_branch` (from `memory-bank/projectConfig.md`; this config bootstrap is the one permitted working-tree read). All other memory-bank reads in this command go through `git show` per the Truth Source table in discovery.md.

### Clean-Tree Gate (invariant 7)

Immediately after discovery: if `git status --porcelain -- memory-bank/` is non-empty in **the current worktree/checkout only**:

**HALT** — `Uncommitted memory-bank changes: <files>. Commit or stash before proceeding.`

Do **not** HALT on other worktrees' dirty memory-bank state — those are other people's in-flight branches, which invariant 6 reads via `git show` (their working tree never feeds this command). At most surface a one-line advisory (`note: feature/<other> has uncommitted memory-bank edits in <worktree>`); a cross-worktree HALT would block every co-located dev and defeat the parallel-dev goal.

### Version Gate

Before processing, verify memory bank compatibility.

1. Use **Glob** to check if `memory-bank/projectConfig.md` exists.
2. **If projectConfig.md does not exist:**
   ```
   MEMORY BANK VERSION UNKNOWN

   No memory-bank/projectConfig.md found.
   Run /sparkle:init to initialize or update your memory bank.
   ```
   **STOP** — do not proceed.
3. **If projectConfig.md exists**: Read it and extract the `**Sparkle Version**` value.
4. Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` and extract the `version` value.
5. **Compare versions** (major.minor only — patch differences are OK):
   - If project major.minor matches plugin major.minor: **Continue**.
   - If project version is older:
     ```
     MEMORY BANK VERSION MISMATCH

     Run /sparkle:init to refresh your memory bank to the latest format.
     ```
     **STOP** — do not proceed until the refresh is complete.

---

## Memory Bank Knowledge Load (run before any question)

Read the following from the metadata branch via `git show <metadata_branch>:...`
(never the working tree — invariant 6). Use what you load to shape every
question, every proposed approach, and the final design. Any missing file is
skipped with a one-line informational note — never block the conversation.

| Source | Use |
|--------|-----|
| `memory-bank/productBrief.md` | Personas (pick the Primary Persona for the spec), objectives, NFRs, repo structure |
| `memory-bank/systemPatterns.md` | Architecture patterns + **Guiding Principles** — proposed approaches must respect these; flag any deviation with justification |
| `memory-bank/techContext.md` | Tech stack, components, APIs — ground approaches in what exists |
| `memory-bank/agent-rules/*.md` + `memory-bank/agent-rules/_learned/*.md` | User-supplied + auto-learned rules — inject into the design context |
| `memory-bank/roadmap/` (features + `versions/`) | Avoid duplicating existing features; offer to relate/link; new feature lands in `next` |
| `memory-bank/c4/c4-glossary.md` | Canonical vocabulary (see Glossary Loader in the gates step) |
| existing `memory-bank/tasks/` + `memory-bank/archive/` | Surface similar prior work and patterns to reuse |

**Agent-rules index currency (read-only here):** if rule files exist on the
metadata branch (`git ls-tree -r --name-only <metadata_branch>
memory-bank/agent-rules/`, filter `*.md`), load their content directly to inform
the conversation. Do **NOT** run the `/sparkle:rules-index` workflow here — it writes
and commits `memory-bank/agent-rules-index.md` via `branch-routing.md`, which would
violate this command's HARD GATE (no branch, no file write, no commit before
approval). If the index is missing or stale, just note it; index currency is
(re)established later by `/sparkle:build` Step 0.1 (Agent Rules Index Check), which runs
before any subagent actually consumes the index — so deferring is safe.

After loading, briefly tell the user what relevant knowledge you found (e.g.
"Primary persona: …; existing related feature: …; relevant learned rule: …") so
the dialogue is visibly informed.

---

## Conversation (superpowers brainstorming UX)

**Load the engine:** read `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md` and
follow it exactly. In summary:

1. **Argument handling** (`$ARGUMENTS`):
   - Empty or free-text idea → start a fresh brainstorm from the idea.
   - An existing `feat-slug` (resolve against `git show <metadata_branch>:memory-bank/roadmap/<slug>.md`, falling back to the `chore/sparkle-admin` tip) → brainstorm to flesh out and plan that existing feature; reuse its name/description/priority and skip re-creating it in Task 5.
2. **Assess scope first** — decompose multi-subsystem ideas before refining.
3. **Ask clarifying questions one at a time**, multiple-choice preferred,
   grounded in the knowledge just loaded. Never ask about or mention
   complexity / L1–L4.
4. **Propose 2–3 approaches** with trade-offs and a lead recommendation.
5. **Present the design section by section** (architecture, components, data
   flow, error handling, testing); get approval after each.

**HARD GATE — do not proceed past this point until the user explicitly approves
the full design.** No branch, no file write, no commit before approval. This is
text-only; there is no visual companion. When the design is approved, continue
to **Artifact Production**.

---

## Artifact Production (after design approval only)

### A. Derive the slug
Derive `<feat-slug>` / `<slug>` from the feature name per
`${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` (kebab-case, ≤60 chars). Run the
creation-time collision policy against `git ls-tree <metadata_branch> memory-bank/roadmap/`,
`memory-bank/tasks/`, the `chore/sparkle-admin` tip, and in-flight branches from
discovery — on conflict offer (a) resume the existing entry, (b) a different
slug, (c) abort. For a brainstorm that started from an existing `feat-slug`,
reuse it (no new feature created).

### B. Infer complexity (never prompt)
From the approved design's scope, component count, and design depth, derive
Level 1–4 using `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md` as the
rubric. Record it — do NOT display the decision tree or ask the user to confirm.
Both the feature and task files get `Complexity rationale: inferred by /sparkle:brainstorm`.

### C. Create the feature branch
Create `feature/<slug>` off `origin/<pr_target>` (the feature base ref —
branch-routing.md § Base Ref by Bucket; collapsed, == `origin/<metadata_branch>`)
per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` and switch to it. Work-Specific
writes below (task file, creative doc) happen in this checkout (the invariant-6
exception for files this command authors); the Core State roadmap file routes per
Step D.

### D. Write the roadmap feature file (unless resuming an existing feature)
Write `memory-bank/roadmap/<feat-slug>.md` with the exact shape in
`commands/roadmap.md` (frontmatter `version: next`, `status: planned`,
`priority`, `complexity`, `linked_tasks: [<slug>]`, `created: <date>`; body =
description + `**Complexity rationale**`). Add `<feat-slug>` to the `features:`
list in `memory-bank/roadmap/versions/next.md` (create it with `status: planning`
if absent). **Routing (roadmap/** is Core State — branch-routing.md § Memory-Bank File Taxonomy):**
- **COLLAPSED** (`pr_target == metadata_branch`, the default): these ride the feature branch (the spec §4.1 link exception — single PR). This is the accepted decision in `docs/superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md`: do not re-route feature creation through `chore/sparkle-admin`.
- **SPLIT** (distinct `pr_target` such as `dev`): the single-PR decision was made for the collapsed case; under a split the roadmap file MUST reach `metadata_branch` (discovery reads the roadmap from there, so a feature-branch edit landing on `pr_target`/dev would be invisible). Commit `roadmap/<feat-slug>.md` and `roadmap/versions/next.md` on `chore/sparkle-admin` (stash-around-checkout flow) instead; the task + creative docs still ride `feature/<slug>`.

### E. Write the conversational sections of the task file
Create `memory-bank/tasks/<slug>.md` from
`${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`, populated from the approved
design with everything **except** the `## Specification` section (that is
authored by the Spec Writer Agent in Step E' — leave its placeholder in place):
frontmatter (`slug`, `feature: <feat-slug>`, `status: PLANNING_COMPLETE`),
header (Complexity, Status, Roadmap, Branch), Task Description, User Journey
Definition, Test Strategy, Implementation Roadmap (phases), Creative Phases
(marked complete), Execution State (`Build Status: IDLE`, `Current Phase: BUILD`).

### E'. Dispatch the Spec Writer Agent to author `## Specification`
Delegate `## Specification` authoring to the Spec Writer Agent — the single owner
of the spec standard — so brainstorm and `/sparkle:plan` stay in lockstep. Use the
**same prompt template as `/sparkle:plan` §3.1** (`commands/plan.md`, "Spec Writer
Agent Prompt Template"), with these brainstorm-specific fills:

- **Task Context** — paste the full task description, feature name, and Feature
  Type, **plus an `## Approved Design` block** capturing the conversation's
  outcome: chosen approach, decisions and rationale, the user journey, and any
  concrete invocation / success / persistence / verification facts already agreed.
  The agent honors this as authoritative (see its "Approved Design Mode").
- **Feature/roadmap context** — the roadmap file is freshly written on
  `feature/<slug>` and is **not yet on `<metadata_branch>`**, so the agent cannot
  `git show <metadata_branch>:…` it; the `## Approved Design` block is its source
  of feature context. productBrief / systemPatterns / techContext are still read
  from `<metadata_branch>` as usual.
- **Output** — the agent writes the `## Specification` section into
  `memory-bank/tasks/<slug>.md` in this `feature/<slug>` checkout; this command
  commits it in Finalize.

Pick the model per `/sparkle:plan` §3.1's complexity table (Sonnet for L2–L3, Opus for
L4), using the level inferred in Step B.

### F. Write the creative design doc
Write `memory-bank/creative/<slug>-design.md` capturing the conversational
design: approaches considered, the decision, and rationale (the conversational
equivalent of a `/sparkle:creative` output).

### G. Run the quality gates (must pass before commit)
1. **Taxonomy lint gate** — reuse `/sparkle:plan` §3.2a verbatim (`commands/plan.md`,
   "Taxonomy Lint Gate"): load `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`,
   run it against the just-authored `memory-bank/tasks/<slug>.md`, and on FAIL
   **re-prompt the Spec Writer Agent** (same context + the violation list) up to 2
   retries. If still failing after retry 2, STOP per §3.2a's `TAXONOMY
   ENFORCEMENT FAILURE` block — do not commit. The Spec Writer owns AC prefixes
   and section headers, so taxonomy fixes are made by re-dispatching it, never by
   editing the spec inline here.
2. **Concrete-spec validation gate** — load
   `${CLAUDE_PLUGIN_ROOT}/context/acceptance-criteria-requirements.md` and apply the
   same BLOCKING checklist as `/sparkle:plan` Step 6, **keyed off the task's Feature
   Type**:
   - **End-User Feature** → concrete Invocation Location/Element, Success Message,
     Success Verification Location, Data Persistence, and at least AC-ENTRY-1 +
     AC-HAPPY-1.
   - **NFR/Infrastructure** → concrete Test Method, Success Metrics, and Observable
     Location (the Spec Writer emits Verification Method + success metrics for these,
     not invocation/persistence — do not reject NFR output for lacking End-User
     fields).

   If the required fields for the task's type are vague, re-dispatch the Spec Writer
   Agent (or return to the Conversation to settle the missing facts, then
   re-dispatch) and re-run gate 1.
3. **Glossary / naming conventions** — soft loader per `/sparkle:plan`'s Glossary
   Loader: if `git show <metadata_branch>:memory-bank/c4/c4-glossary.md` exists,
   inject the canonical-terms block and surface any `NEW_TERMS_INTRODUCED`;
   otherwise log "ℹ Glossary not built" and skip.
4. **Test Strategy** — ensure the Test Strategy section is populated (emphasis,
   target count, files to create vs extend, what not to test, per-phase
   guidance) guided by the Testing Patterns in `systemPatterns.md`.

---

## Finalize & Handoff

1. Set `**Status**: PLANNING_COMPLETE` (and `status: PLANNING_COMPLETE` in
   frontmatter) on the task file; set its Execution State to
   `Build Status: IDLE`, `Current Phase: BUILD`, `Can Resume: NO`.
2. **Commit and push** per the Auto-Branching Sequence in
   `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, routing by bucket (Step D):
   - **COLLAPSED** — everything rides `feature/<slug>` in one commit:
     ```bash
     git add memory-bank/roadmap/ memory-bank/tasks/<slug>.md memory-bank/creative/<slug>-design.md
     git commit -m "brainstorm(<slug>): design approved — feature + task + creative (Level <X>, <N> phases)"
     git push origin feature/<slug>
     ```
   - **SPLIT** — Work-Specific on the feature branch; Core State roadmap on `chore/sparkle-admin`:
     ```bash
     # feature branch (Work-Specific):
     git add memory-bank/tasks/<slug>.md memory-bank/creative/<slug>-design.md
     git commit -m "brainstorm(<slug>): design approved — task + creative (Level <X>, <N> phases)"
     git push origin feature/<slug>
     # then, via the chore/sparkle-admin stash-around-checkout flow (Core State):
     #   commit memory-bank/roadmap/ and push/extend the admin PR
     ```
   **Do NOT open a feature PR** — the Work-Specific work rides the feature branch; `/sparkle:archive`
   opens (or extends) the PR to `pr_target`. Never commit to a protected branch.
3. **Final display:**
   ```
   BRAINSTORM COMPLETE

   Feature: <feat-slug> (<feature name>)
   Task:    <slug>
   Complexity: Level <X> (inferred)
   Branch:  feature/<slug> (pushed to origin)
   Phases:  <N>
   Artifacts: roadmap/<feat-slug>.md · tasks/<slug>.md · creative/<slug>-design.md

   Next likely: /sparkle:build <slug>
   ```