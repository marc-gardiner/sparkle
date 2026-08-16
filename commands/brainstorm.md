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

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.**
Brainstorm has no lifecycle node — it ends by handing to `/sparkle:task` or
`/sparkle:plan`, which enter `shape.intake` or `shape.plan` themselves — so it
records no provenance. Deltas:

- `entry.clean-tree-check` checks **the current checkout only**, not every
  worktree. Other worktrees are other people's in-flight branches, read via
  `git show`; halting on their dirty state would block every co-located dev.
- `entry.slug-check` skips — there is no work item until the design is approved.
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner.

---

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

     Run /sparkle:init to refresh your memory to the latest format.
     ```
     **STOP** — do not proceed until the refresh is complete.

---

## Memory Knowledge Load (run before any question)

Read the following from the metadata branch via `git show <metadata_branch>:...`
(never the working tree — invariant 6). Use what you load to shape every
question, every proposed approach, and the final design. Any missing file is
skipped with a one-line informational note — never block the conversation.

| Source | Use |
|--------|-----|
| `.sparkle/product.md` | Personas (pick the Primary Persona for the spec), objectives, NFRs, repo structure |
| `.sparkle/standards.md` | **Guiding Principles** + code/testing conventions — proposed approaches must respect these; flag any deviation with justification |
| `.sparkle/technology.md` | Tech stack, components, APIs — ground approaches in what exists |
| `.sparkle/agent-rules/*.md` + `.sparkle/agent-rules/_learned/*.md` | User-supplied + auto-learned rules — inject into the design context |
| `.sparkle/roadmap/` (features + `versions/`) | Avoid duplicating existing features; offer to relate/link; new feature lands in `next` |
| `.sparkle/c4/c4-glossary.md` | Canonical vocabulary (see Glossary Loader in the gates step) |
| existing `.sparkle/tasks/` + `.sparkle/archive/` | Surface similar prior work and patterns to reuse |

**Agent-rules index currency (read-only here):** if rule files exist on the
metadata branch (`git ls-tree -r --name-only <metadata_branch>
.sparkle/agent-rules/`, filter `*.md`), load their content directly to inform
the conversation. Do **NOT** run the `/sparkle:rules-index` workflow here — it writes
and commits `.sparkle/agent-rules-index.md` via `branch-routing.md`, which would
violate this command's HARD GATE (no branch, no file write, no commit before
approval). If the index is missing or stale, just note it; index currency is
(re)established later by `entry.rules-check`, which runs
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
   - An existing `feat-slug` (resolve against `git show <metadata_branch>:.sparkle/roadmap/<slug>.md`, falling back to the `chore/sparkle-admin` tip) → brainstorm to flesh out and plan that existing feature; reuse its name/description/priority and skip re-creating it in Task 5.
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
creation-time collision policy against `git ls-tree <metadata_branch> .sparkle/roadmap/`,
`.sparkle/tasks/`, the `chore/sparkle-admin` tip, and in-flight branches from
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
Write `.sparkle/roadmap/<feat-slug>.md` with the exact shape in
`commands/roadmap.md` (frontmatter `version: next`, `status: planned`,
`priority`, `complexity`, `linked_tasks: [<slug>]`, `created: <date>`; body =
description + `**Complexity rationale**`). Add `<feat-slug>` to the `features:`
list in `.sparkle/roadmap/versions/next.md` (create it with `status: planning`
if absent). **Routing (roadmap/** is Core State — branch-routing.md § Memory File Taxonomy):**
- **COLLAPSED** (`pr_target == metadata_branch`, the default): these ride the feature branch (the spec §4.1 link exception — single PR). This is the accepted decision in `docs/superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md`: do not re-route feature creation through `chore/sparkle-admin`.
- **SPLIT** (distinct `pr_target` such as `dev`): the single-PR decision was made for the collapsed case; under a split the roadmap file MUST reach `metadata_branch` (discovery reads the roadmap from there, so a feature-branch edit landing on `pr_target`/dev would be invisible). Commit `roadmap/<feat-slug>.md` and `roadmap/versions/next.md` on `chore/sparkle-admin` (stash-around-checkout flow) instead; the task + creative docs still ride `feature/<slug>`.

### E. Write the conversational sections of the task file
Create `.sparkle/tasks/<slug>.md` from
`${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`, populated from the approved
design with everything **except** the `## Specification` section (that is
authored by the Spec Writer Agent in Step E' — leave its placeholder in place):
frontmatter (`slug`, `feature: <feat-slug>`), header (Complexity, Roadmap,
Branch), Task Description, User Journey Definition, Test Strategy,
Implementation Roadmap (phases), Creative Phases (marked complete), and the
`## Workflow Provenance` block.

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
  of feature context. product.md / standards.md / architecture.md / technology.md are still read
  from `<metadata_branch>` as usual.
- **Output** — the agent writes the `## Specification` section into
  `.sparkle/tasks/<slug>.md` in this `feature/<slug>` checkout; this command
  commits it in Finalize.

Pick the model per `/sparkle:plan` §3.1's complexity table, using the level inferred in
Step B.

### F. Write the creative design doc
Write `.sparkle/creative/<slug>-design.md` capturing the conversational
design: approaches considered, the decision, and rationale (the conversational
equivalent of a `/sparkle:creative` output).

### G. Run the quality gates (must pass before commit)
1. **Taxonomy lint gate** — reuse `/sparkle:plan` §3.2a verbatim (`commands/plan.md`,
   "Taxonomy Lint Gate"): run
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh .sparkle/tasks/<slug>.md`
   against the just-authored task file and obey its exit code. On exit 1
   **re-prompt the Spec Writer Agent** (same context + the violation list) up to 2
   retries. If still failing after retry 2, STOP per §3.2a's `TAXONOMY
   ENFORCEMENT FAILURE` block — do not commit. Exit 2 stops immediately, with the
   script's stderr. The Spec Writer owns AC prefixes and section headers, so taxonomy
   fixes are made by re-dispatching it, never by editing the spec inline here.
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
   Loader: if `git show <metadata_branch>:.sparkle/c4/c4-glossary.md` exists,
   inject the canonical-terms block and surface any `NEW_TERMS_INTRODUCED`;
   otherwise log "ℹ Glossary not built" and skip.
4. **Test Strategy** — ensure the Test Strategy section is populated (emphasis,
   target count, files to create vs extend, what not to test, per-phase
   guidance) guided by the Testing Patterns in `standards.md`.

---

## Finalize & Handoff

1. Write the itinerary into the task file's `## Workflow Provenance` block and
   record the path the design already walked: `shape.intake` →
   `shape.complexity-fork` → `shape.plan` → `shape.plan-gate` (the human's
   approval of the design **is** that gate — record it as
   `input: {class: human, approved_by: <who>, result: pass}`) →
   `shape.creative-fork`. Then run
   `provenance-validator.sh .sparkle/tasks/<slug>.md` and obey the exit code.
   Brainstorm is the one path where planning and its approval happen in the same
   conversation, so it closes those nodes itself rather than handing to
   `/sparkle:plan`.
2. **Commit and push** per the Auto-Branching Sequence in
   `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, routing by bucket (Step D):
   - **COLLAPSED** — everything rides `feature/<slug>` in one commit:
     ```bash
     git add .sparkle/roadmap/ .sparkle/tasks/<slug>.md .sparkle/creative/<slug>-design.md
     git commit -m "brainstorm(<slug>): design approved — feature + task + creative (Level <X>, <N> phases)"
     git push origin feature/<slug>
     ```
   - **SPLIT** — Work-Specific on the feature branch; Core State roadmap on `chore/sparkle-admin`:
     ```bash
     # feature branch (Work-Specific):
     git add .sparkle/tasks/<slug>.md .sparkle/creative/<slug>-design.md
     git commit -m "brainstorm(<slug>): design approved — task + creative (Level <X>, <N> phases)"
     git push origin feature/<slug>
     # then, via the chore/sparkle-admin stash-around-checkout flow (Core State):
     #   commit .sparkle/roadmap/ and push/extend the admin PR
     ```
   **Do NOT open a feature PR** — the Work-Specific work rides the feature branch; `/sparkle:archive`
   opens (or extends) the PR to `pr_target` (invariant 5).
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