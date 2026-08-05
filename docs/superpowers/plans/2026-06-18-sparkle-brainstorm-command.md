# /sparkle:_brainstorm Command Implementation Plan

> ⚠️ **HISTORICAL — IMPLEMENTED & SUPERSEDED (do not re-execute).** This plan has
> already shipped. The authoritative source of truth is the runtime files
> `commands/_brainstorm.md` and `context/brainstorming.md` — **not** this plan. Do
> NOT re-run it task-by-task; where this document differs from the runtime files,
> the runtime files win. Known post-review corrections this plan still describes in
> its pre-fix form (kept for historical record only):
> - **Clean-tree gate** scoped cross-worktree (HALT on *any* worktree). Final
>   behavior: HALT on the **current checkout only**, advisory note for others
>   (discovery.md invariant 7).
> - **Agent-rules index** run via the write-capable `/sparkle:rules-index` before
>   approval. Final behavior: **read-only** before approval; `/sparkle:build` Step 0.1
>   re-establishes index currency later.
> - **Concrete-spec gate** hardcoded End-User fields. Final behavior: **Feature-Type
>   aware** (End-User invocation/success/persistence *or* NFR Test Method / Success
>   Metrics / Observable Location).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a `/sparkle:_brainstorm` command that delivers the superpowers brainstorming conversational UX and produces the same build-ready artifacts (roadmap feature + task + creative design) as running `roadmap create` → `plan` → `creative`, with complexity inferred silently and full Sparkle knowledge/gates retained.

**Architecture:** A new command file `commands/_brainstorm.md` orchestrates a conversational flow whose engine lives in a factored-out context file `context/brainstorming.md`. The command reuses Sparkle's standard preamble (context line, v1 guard, discovery, clean-tree gate, version gate) verbatim from `plan.md`, loads memory-bank knowledge up front, runs the superpowers dialogue, and — only after explicit design approval — creates `feature/<slug>`, writes all artifacts to Sparkle standard, runs the existing planning-quality gates, and commits/pushes (no PR). The release is a minor version bump, so it also carries the release artifacts CI enforces.

**Tech Stack:** Markdown command/context files consumed by Claude Code; `${CLAUDE_PLUGIN_ROOT}` path references; JSON manifests (`plugin.json`, `marketplace.json`) validated by `jq`; CHANGELOG + upgrade-migration prose validated by `grep`.

## Global Constraints

- These are prose/prompt files — there is no runtime unit-test harness. "Verification" = structural checks (`jq`, `grep`, file-existence) that mirror CI, plus a review checklist per task. Every `${CLAUDE_PLUGIN_ROOT}/...` reference a task introduces MUST resolve to a file that exists in the repo.
- Never instruct the command to commit to a protected branch. All target-project writes land on `feature/<slug>`; no PR is opened by this command (`/sparkle:archive` opens it).
- The command must NOT prompt for or display an L1–L4 complexity decision; complexity is inferred and recorded only.
- Output artifacts must match the standard of `roadmap create` → `plan` → `creative`: see `docs/superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md`.
- Plugin version target: **2.0.0 → 2.1.0** (minor). plugin.json, marketplace.json (`metadata.version` + each `plugins[].version`), CHANGELOG.md top entry, and a `commands/upgrade.md` migration section ending at `2.1.0` MUST all be in sync (CI hard-fails otherwise).
- Date stamp for all new dated artifacts: `2026-06-18`.
- All commits in this plan happen on the current branch `feature/greg/brainstorm` (not a protected branch).

---

### Task 1: Conversational engine context file (`context/brainstorming.md`)

Factor the superpowers brainstorming prompt into a Sparkle context file the command will load. This isolates the "how to converse" logic from the command's orchestration.

**Files:**
- Create: `context/brainstorming.md`

**Interfaces:**
- Produces: a context file referenced as `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md` by Task 4. Must contain the section anchors `## Conversation Principles`, `## Flow`, and `## HARD GATE` (Task 4 and the self-review grep for these literal strings).

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `test -f context/brainstorming.md && grep -q '## HARD GATE' context/brainstorming.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Create `context/brainstorming.md` with this content**

```markdown
# Brainstorming Engine

The conversational engine for `/sparkle:_brainstorm`. Turns an idea into an approved
design through natural, one-question-at-a-time dialogue, then hands the approved
design to the command's artifact-production step. Adapted from the superpowers
brainstorming skill for the Sparkle.

## Conversation Principles

- **One question at a time.** Never batch questions. If a topic needs more
  exploration, break it into multiple turns.
- **Multiple choice preferred** over open-ended when it fits.
- **YAGNI ruthlessly** — strip unnecessary features from every design.
- **Explore alternatives** — always propose 2–3 approaches before settling.
- **Incremental validation** — present the design in sections, get approval on
  each before moving on.
- **Be flexible** — go back and re-clarify when something stops making sense.
- **No complexity talk.** Never ask the user to pick a level or mention L1–L4.
  Scope is discovered through the conversation, not selected.
- **Ground every question and approach in loaded memory-bank knowledge**
  (personas, Guiding Principles, tech stack, learned rules, existing roadmap).
  This is what makes the dialogue informed rather than generic.

## Flow

1. **Assess scope.** If the idea spans multiple independent subsystems, say so
   first and help decompose into sub-projects; brainstorm the first one. Do not
   refine details of something that needs decomposition.
2. **Clarifying questions**, one at a time — purpose, constraints, success
   criteria. Prefer multiple choice. Reference what the memory bank already
   knows.
3. **Propose 2–3 approaches** with trade-offs; lead with a recommendation and
   say why, grounded in systemPatterns/techContext.
4. **Present the design section by section** — architecture, components, data
   flow, error handling, testing — scaling each section to its complexity. Ask
   after each section whether it looks right.
5. **Design for isolation and clarity** — units with one clear purpose,
   well-defined interfaces, independently testable.

## HARD GATE

Do NOT create a branch, write any memory-bank file, or commit anything until the
user has explicitly approved the full design. This applies to every idea
regardless of perceived simplicity. The design may be short, but it must be
presented and approved first. When approved, return control to the command's
artifact-production step.
```

- [ ] **Step 3: Run the validation check to verify it passes**

Run: `test -f context/brainstorming.md && grep -q '## HARD GATE' context/brainstorming.md && grep -q '## Conversation Principles' context/brainstorming.md && grep -q '## Flow' context/brainstorming.md && echo OK || echo FAIL`
Expected: `OK`

- [ ] **Step 4: Commit**

```bash
git add context/brainstorming.md
git commit -m "feat(brainstorm): add conversational engine context file"
```

---

### Task 2: Command skeleton — preamble & gates (`commands/_brainstorm.md`)

Create the command file with the standard Sparkle preamble copied from `plan.md` and adapted. This task produces a runnable-but-incomplete command (preamble only) that already enforces git hygiene.

**Files:**
- Create: `commands/_brainstorm.md`
- Reference (read for exact copy): `commands/plan.md:1-129` (frontmatter, Context Line, Step 0 v1 guard, Discovery, Clean-Tree Gate, Version Gate)

**Interfaces:**
- Produces: `commands/_brainstorm.md` with a frontmatter block and the section headers `## Context Line (always first)`, `## Step 0: v1 Structure Guard`, `## Discovery (mandatory)`, `### Clean-Tree Gate`, `### Version Gate`. Later tasks append sections to this same file.

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `test -f commands/_brainstorm.md && echo EXISTS || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Create `commands/_brainstorm.md` with the preamble**

Write this content. The Context Line, v1 guard, Discovery, and Clean-Tree Gate blocks are copied verbatim from `commands/plan.md` (cited lines) with only the command name changed to `/sparkle:_brainstorm`; the Version Gate is copied from `plan.md:98-129`.

````markdown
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

## Step 0: v1 Structure Guard

Before anything else (including discovery), use **Glob** to check for `memory-bank/tasks.md`.

If it exists, **STOP**:

```
This project uses the v1 memory-bank structure. Run /sparkle:upgrade to migrate to v2 before using this command.
```

---

## Discovery (mandatory)

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch — `/sparkle:_brainstorm` is a mutating command once the design is approved). Hold the result in memory for the duration of this command.

`--offline` skips the fetch with a `WARNING: cached refs only` banner.

Discovery also establishes `metadata_branch` (from `memory-bank/projectConfig.md`; this config bootstrap is the one permitted working-tree read). All other memory-bank reads in this command go through `git show` per the Truth Source table in discovery.md.

### Clean-Tree Gate (invariant 7)

Immediately after discovery: if `git status --porcelain -- memory-bank/` is non-empty in the current checkout **or any worktree** (iterate `git worktree list --porcelain`):

**HALT** — `Uncommitted memory-bank changes: <files>. Commit or stash before proceeding.`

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

     Run /sparkle:upgrade to update your memory bank to the latest format.
     ```
     **STOP** — do not proceed until upgrade is complete.

---
````

- [ ] **Step 3: Verify frontmatter parses and all references resolve**

Run:
```bash
# frontmatter present
head -4 commands/_brainstorm.md | grep -q '^description:' && echo FM_OK || echo FM_FAIL
# every ${CLAUDE_PLUGIN_ROOT}/... reference points at a real file
grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9/_.-]+' commands/_brainstorm.md | sed 's#${CLAUDE_PLUGIN_ROOT}/##' | sort -u | while read -r p; do [ -e "$p" ] && echo "OK $p" || echo "MISSING $p"; done
```
Expected: `FM_OK`, and every path line starts with `OK` (no `MISSING`). At this point: `context-line.md`, `discovery.md`, `.claude-plugin/plugin.json` all resolve.

- [ ] **Step 4: Commit**

```bash
git add commands/_brainstorm.md
git commit -m "feat(brainstorm): command skeleton with discovery + gates"
```

---

### Task 3: Memory Bank Knowledge Load section

Append the section that reads and *uses* saved memory-bank knowledge — the primary value-add over plain superpowers.

**Files:**
- Modify: `commands/_brainstorm.md` (append after the Version Gate section)

**Interfaces:**
- Consumes: the `metadata_branch` established in Discovery (Task 2).
- Produces: the section header `## Memory Bank Knowledge Load`, referenced by the self-review and by Task 4 (the conversation uses what this loads).

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `grep -q '## Memory Bank Knowledge Load' commands/_brainstorm.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Append this section to `commands/_brainstorm.md`**

````markdown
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

**Agent-rules index currency:** apply the same check `/sparkle:plan` uses
(`commands/plan.md` Step 0.5): if rule files exist on the metadata branch but
the index is missing or stale, run the `/sparkle:rules-index` workflow inline before
proceeding.

After loading, briefly tell the user what relevant knowledge you found (e.g.
"Primary persona: …; existing related feature: …; relevant learned rule: …") so
the dialogue is visibly informed.

---
````

- [ ] **Step 3: Run the validation check to verify it passes**

Run: `grep -q '## Memory Bank Knowledge Load' commands/_brainstorm.md && grep -q 'agent-rules/_learned' commands/_brainstorm.md && echo OK || echo FAIL`
Expected: `OK`

- [ ] **Step 4: Commit**

```bash
git add commands/_brainstorm.md
git commit -m "feat(brainstorm): memory-bank knowledge load section"
```

---

### Task 4: Conversation flow section (superpowers UX)

Append the section that runs the dialogue by loading the engine from Task 1.

**Files:**
- Modify: `commands/_brainstorm.md` (append after Knowledge Load)

**Interfaces:**
- Consumes: `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md` (Task 1).
- Produces: section header `## Conversation`, and must contain the literal phrase `HARD GATE` (gates the transition to Task 5's artifact production).

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `grep -q '## Conversation' commands/_brainstorm.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Append this section to `commands/_brainstorm.md`**

````markdown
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
````

- [ ] **Step 3: Run the validation check to verify it passes**

Run: `grep -q '## Conversation' commands/_brainstorm.md && grep -q 'context/brainstorming.md' commands/_brainstorm.md && grep -q 'HARD GATE' commands/_brainstorm.md && echo OK || echo FAIL`
Expected: `OK`

- [ ] **Step 4: Commit**

```bash
git add commands/_brainstorm.md
git commit -m "feat(brainstorm): conversation flow section"
```

---

### Task 5: Artifact production, complexity inference & quality gates

Append the section that — only after approval — derives the slug, infers complexity, writes all four artifacts to Sparkle standard, and runs the existing planning-quality gates.

**Files:**
- Modify: `commands/_brainstorm.md` (append after Conversation)
- Reference (read for exact gate procedures): `commands/plan.md:425-660` (Spec/Concrete-spec gate, Taxonomy Lint Gate, Test Strategy), `context/acceptance-criteria-requirements.md`, `context/taxonomy-linter.md`, `context/canonical-taxonomy.md`, `templates/task-template.md`, `commands/roadmap.md:330-449` (feature-file shape), `commands/creative.md` (creative-doc shape).

**Interfaces:**
- Consumes: the approved design from the Conversation; `<slug>`/`<feat-slug>` derived here.
- Produces: section header `## Artifact Production` and the four artifact paths; the `<slug>` and `feature/<slug>` branch consumed by Task 6.

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `grep -q '## Artifact Production' commands/_brainstorm.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Append this section to `commands/_brainstorm.md`**

````markdown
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
Both the feature and task files get `Complexity rationale: inferred by /sparkle:_brainstorm`.

### C. Create the feature branch
Create `feature/<slug>` off `origin/<metadata_branch>` per
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` and switch to it. All writes
below happen in this checkout (the invariant-6 exception for files this command
authors).

### D. Write the roadmap feature file (unless resuming an existing feature)
Write `memory-bank/roadmap/<feat-slug>.md` with the exact shape in
`commands/roadmap.md` (frontmatter `version: next`, `status: planned`,
`priority`, `complexity`, `linked_tasks: [<slug>]`, `created: <date>`; body =
description + `**Complexity rationale**`). Add `<feat-slug>` to the `features:`
list in `memory-bank/roadmap/versions/next.md` (create it with `status: planning`
if absent). These ride the feature branch (the §4.1 link exception — single PR).

### E. Write the task file
Create `memory-bank/tasks/<slug>.md` from
`${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`, fully populated from the
approved design: frontmatter (`slug`, `feature: <feat-slug>`, `status: PLANNING_COMPLETE`),
header (Complexity, Status, Roadmap, Branch), Task Description, User Journey
Definition, **Specification** (Feature Type, Primary Persona, Invocation Method,
Success Criteria, Acceptance Criteria, Scope Boundaries), Test Strategy,
Implementation Roadmap (phases), Creative Phases (marked complete), Execution
State (`Build Status: IDLE`, `Current Phase: BUILD`).

### F. Write the creative design doc
Write `memory-bank/creative/<slug>-design.md` capturing the conversational
design: approaches considered, the decision, and rationale (the conversational
equivalent of a `/sparkle:creative` output).

### G. Run the quality gates (must pass before commit)
1. **Concrete-spec validation gate** — load
   `${CLAUDE_PLUGIN_ROOT}/context/acceptance-criteria-requirements.md` and apply
   the same BLOCKING checklist as `/sparkle:plan` Step 6: concrete invocation
   location/element, concrete success message, concrete persistence location,
   and at least `AC-ENTRY-1` + `AC-HAPPY-1`. If anything is vague, return to the
   Conversation to resolve, then re-write the affected sections.
2. **Glossary / naming conventions** — soft loader per `/sparkle:plan`'s Glossary
   Loader: if `git show <metadata_branch>:memory-bank/c4/c4-glossary.md` exists,
   inject the canonical-terms block and surface any `NEW_TERMS_INTRODUCED`;
   otherwise log "ℹ Glossary not built" and skip.
3. **Taxonomy lint gate** — load `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`
   and run it against `memory-bank/tasks/<slug>.md`, forcing acceptance-criteria
   categories into the canonical prefixes in
   `${CLAUDE_PLUGIN_ROOT}/context/canonical-taxonomy.md`. On FAIL, fix the AC
   categories inline (this command authored the spec, so fix directly) and
   re-run until CLEAN, up to 2 retries; if still failing, STOP and show the
   violations without committing.
4. **Test Strategy** — ensure the Test Strategy section is populated (emphasis,
   target count, files to create vs extend, what not to test, per-phase
   guidance) guided by the Testing Patterns in `systemPatterns.md`.

---
````

- [ ] **Step 3: Verify references resolve and gate hooks are present**

Run:
```bash
grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9/_.-]+' commands/_brainstorm.md | sed 's#${CLAUDE_PLUGIN_ROOT}/##' | sort -u | while read -r p; do [ -e "$p" ] && echo "OK $p" || echo "MISSING $p"; done
for marker in 'Artifact Production' 'Concrete-spec validation' 'Taxonomy lint gate' 'Infer complexity' 'creative/<slug>-design.md'; do grep -q "$marker" commands/_brainstorm.md && echo "OK $marker" || echo "MISSING $marker"; done
```
Expected: every line starts `OK` (now also resolving `slug-rules.md`, `complexity-evaluation.md`, `branch-routing.md`, `templates/task-template.md`, `acceptance-criteria-requirements.md`, `taxonomy-linter.md`, `canonical-taxonomy.md`).

- [ ] **Step 4: Commit**

```bash
git add commands/_brainstorm.md
git commit -m "feat(brainstorm): artifact production + complexity inference + gates"
```

---

### Task 6: Git lifecycle finalize & terminal handoff

Append the final section: commit/push the artifacts on the feature branch (no PR), update Execution State, and print the `Next likely` breadcrumb.

**Files:**
- Modify: `commands/_brainstorm.md` (append after Artifact Production)

**Interfaces:**
- Consumes: the `feature/<slug>` branch and artifacts from Task 5.
- Produces: section header `## Finalize & Handoff`; the command's terminal output ends with `Next likely: /sparkle:build <slug>`.

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `grep -q '## Finalize & Handoff' commands/_brainstorm.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Append this section to `commands/_brainstorm.md`**

````markdown
## Finalize & Handoff

1. Set `**Status**: PLANNING_COMPLETE` (and `status: PLANNING_COMPLETE` in
   frontmatter) on the task file; set its Execution State to
   `Build Status: IDLE`, `Current Phase: BUILD`, `Can Resume: NO`.
2. **Commit and push on `feature/<slug>`** per the Auto-Branching Sequence in
   `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`:
   ```bash
   git add memory-bank/roadmap/ memory-bank/tasks/<slug>.md memory-bank/creative/<slug>-design.md
   git commit -m "brainstorm(<slug>): design approved — feature + task + creative (Level <X>, <N> phases)"
   git push origin feature/<slug>
   ```
   **Do NOT open a PR** — the work rides the feature branch; `/sparkle:archive`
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
````

- [ ] **Step 3: Run the validation check to verify it passes**

Run: `grep -q '## Finalize & Handoff' commands/_brainstorm.md && grep -q 'Next likely: /sparkle:build <slug>' commands/_brainstorm.md && ! grep -qi 'gh pr create\|open a PR to\|create the PR' commands/_brainstorm.md && echo OK || echo FAIL`
Expected: `OK` (confirms handoff present and no PR-opening instruction).

- [ ] **Step 4: Commit**

```bash
git add commands/_brainstorm.md
git commit -m "feat(brainstorm): finalize + /sparkle:build handoff"
```

---

### Task 7: Register the command in docs (`CLAUDE.md`, `README.md`)

**Files:**
- Modify: `CLAUDE.md` (Overview command count + the Commands table)
- Modify: `README.md` (the commands table)

**Interfaces:**
- Consumes: nothing.
- Produces: a `/sparkle:_brainstorm` row in both command tables.

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `grep -q '_brainstorm' CLAUDE.md && grep -q '_brainstorm' README.md && echo OK || echo MISSING`
Expected now: `MISSING`

- [ ] **Step 2: Add the command to `CLAUDE.md`**

In the Commands table (the `| Command | Purpose | Complexity |` table), add this row directly under the `/sparkle:sparkle` row:

```markdown
| `/sparkle:_brainstorm` | Brainstorm an idea into a build-ready task (conversational) | All levels |
```

In the Overview bullet that reads `**12 slash commands**`, change `12` to `13` and adjust the parenthetical to mention the brainstorming entrypoint. In the `commands/` file-tree listing, add `│   ├── _brainstorm.md        # Conversational front-end (roadmap+plan+creative)`.

- [ ] **Step 3: Add the command to `README.md`**

Locate the commands table in `README.md` (search for a row containing `/sparkle:plan`) and add, near the top of that table:

```markdown
| `/sparkle:_brainstorm` | Brainstorm an idea into a build-ready task through conversation | All levels |
```

- [ ] **Step 4: Run the validation check to verify it passes**

Run: `grep -q '/sparkle:_brainstorm' CLAUDE.md && grep -q '/sparkle:_brainstorm' README.md && grep -q '13 slash commands' CLAUDE.md && echo OK || echo FAIL`
Expected: `OK`

- [ ] **Step 5: Commit**

```bash
git add CLAUDE.md README.md
git commit -m "docs(brainstorm): register /sparkle:_brainstorm in command tables"
```

---

### Task 8: Release artifacts (version bump, CHANGELOG, migration)

Bump the plugin to 2.1.0 and add the artifacts CI hard-requires for a minor release. Adding a command does not change memory-bank file shapes, so the migration is a no-op note — but a minor bump still requires the section to exist.

**Files:**
- Modify: `.claude-plugin/plugin.json` (`version`)
- Modify: `.claude-plugin/marketplace.json` (`metadata.version` + `plugins[0].version`)
- Modify: `CHANGELOG.md` (new top entry)
- Modify: `commands/upgrade.md` (new migration section)

**Interfaces:**
- Consumes: nothing.
- Produces: synchronized `2.1.0` across all four files.

- [ ] **Step 1: Write the validation check (expected to fail first)**

Run: `[ "$(jq -r .version .claude-plugin/plugin.json)" = "2.1.0" ] && echo OK || echo "STILL $(jq -r .version .claude-plugin/plugin.json)"`
Expected now: `STILL 2.0.0`

- [ ] **Step 2: Bump `.claude-plugin/plugin.json`**

Change `"version": "2.0.0"` to `"version": "2.1.0"`.

- [ ] **Step 3: Bump `.claude-plugin/marketplace.json`**

Change BOTH `metadata.version` and `plugins[0].version` from `"2.0.0"` to `"2.1.0"`.

- [ ] **Step 4: Add the `CHANGELOG.md` entry**

Insert this as the new topmost `## [...]` section (above `## [2.0.0] - 2026-06-11`):

```markdown
## [2.1.0] - 2026-06-18

### Added
- `/sparkle:_brainstorm` — conversational front-end that turns an idea into a build-ready task, combining `/sparkle:roadmap feature create`, `/sparkle:plan`, and `/sparkle:creative` into a single superpowers-style brainstorming dialogue. Complexity is inferred silently (no L1–L4 prompt); all planning-quality gates (concrete-spec, Test Strategy, glossary, taxonomy lint) and git hygiene are retained. Output is identical in standard to running the three commands. Engine factored into `context/brainstorming.md`.
```

- [ ] **Step 5: Add the migration section to `commands/upgrade.md`**

Append, after the `#### Migration: 1.9.0 → 2.0.0` section, this new section (match the existing format):

```markdown
#### Migration: 2.0.0 → 2.1.0

**Context**: Adds the `/sparkle:_brainstorm` command and its `context/brainstorming.md` engine. This is a plugin-only addition.

**Structural**: no

**Steps:**

1. No memory-bank changes are required. The new command consumes the existing v2 file set (roadmap, tasks, creative, productBrief, systemPatterns, techContext, agent-rules) and produces the same artifacts as `/sparkle:plan` + `/sparkle:creative`.
2. Bump `**Sparkle Version**` in `memory-bank/projectConfig.md` to `2.1.0` (carried through the normal upgrade flow).
```

- [ ] **Step 6: Run the full CI-mirror validation**

Run:
```bash
PJ=$(jq -r .version .claude-plugin/plugin.json)
MM=$(jq -r .metadata.version .claude-plugin/marketplace.json)
MP=$(jq -r '.plugins[0].version' .claude-plugin/marketplace.json)
echo "plugin=$PJ marketplace.meta=$MM marketplace.plugin=$MP"
grep -qE '^## \[2\.1\.0\] - [0-9]{4}-[0-9]{2}-[0-9]{2}$' CHANGELOG.md && echo CHANGELOG_OK || echo CHANGELOG_FAIL
[ "$(grep -m1 -E '^## \[[0-9]' CHANGELOG.md | sed -E 's/^## \[([^]]+)\].*/\1/')" = "2.1.0" ] && echo CHANGELOG_TOP_OK || echo CHANGELOG_TOP_FAIL
grep -qE '^#### Migration: .* (→|->) 2\.1\.0([^0-9]|$)' commands/upgrade.md && echo MIGRATION_OK || echo MIGRATION_FAIL
```
Expected: `plugin=2.1.0 marketplace.meta=2.1.0 marketplace.plugin=2.1.0`, then `CHANGELOG_OK`, `CHANGELOG_TOP_OK`, `MIGRATION_OK`.

- [ ] **Step 7: Commit**

```bash
git add .claude-plugin/plugin.json .claude-plugin/marketplace.json CHANGELOG.md commands/upgrade.md
git commit -m "release(2.1.0): /sparkle:_brainstorm command"
```

---

### Task 9: End-to-end smoke check (manual, no automated harness)

Command behavior can't be unit-tested here; this task is a manual gate run by a human before merge.

**Files:** none (verification only)

- [ ] **Step 1: Static cross-file consistency**

Run:
```bash
grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9/_.-]+' commands/_brainstorm.md context/brainstorming.md | sed -E 's#.*\$\{CLAUDE_PLUGIN_ROOT\}/##' | sort -u | while read -r p; do [ -e "$p" ] && echo "OK $p" || echo "MISSING $p"; done
```
Expected: no `MISSING` lines.

- [ ] **Step 2: Manual smoke test in a scratch v2 project**

In a throwaway repo with an initialized v2 memory bank (`/sparkle:init`), run `/sparkle:_brainstorm a small example feature` and confirm, by inspection:
- The dialogue asks one question at a time and never mentions L1–L4.
- It references loaded memory-bank knowledge (persona / patterns / existing roadmap).
- Nothing is written until you approve the design (check `git status` mid-conversation — clean).
- On approval, `feature/<slug>` is created with `memory-bank/roadmap/<feat-slug>.md`, `memory-bank/tasks/<slug>.md` (Specification + Test Strategy + canonical ACs present), `memory-bank/creative/<slug>-design.md`; the branch is pushed; no PR is opened.
- Output ends with `Next likely: /sparkle:build <slug>`.

- [ ] **Step 3: Record the smoke result**

Note pass/fail in the PR description. No commit.
```