---
description: Talk a rough idea into a design and a graph of tasks that are ready to build
argument-hint: [idea or feat-slug] [--offline]
---

# SPARKLE-_BRAINSTORM Command — Conversational Front-End

Turns an idea into an approved design through natural, one-question-at-a-time
dialogue, then hands the design to Scout (`${CLAUDE_PLUGIN_ROOT}/context/scout.md`), which
splits it into a graph of session-sized tasks for the human to approve. The conversational
engine is `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md`.

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.**
Brainstorm has no lifecycle node — it ends by handing to `/sparkle:task` or
`/sparkle:plan`, which enter `spec.intake` or `spec.plan` themselves — so it
records no provenance. Deltas:

- `entry.clean-tree-check` checks **the current checkout only**, not every
  worktree. Other worktrees are other people's in-flight branches, read via
  `git show`; halting on their dirty state would block every co-located dev.
- `entry.slug-check` skips — there is no work item until the design is approved.
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner.

---

### Version Gate

Before processing, verify Sparkle compatibility.

1. Use **Glob** to check if `.sparkle/sparkle-config.md` exists.
2. **If sparkle-config.md does not exist:**
   ```
   SPARKLE VERSION UNKNOWN

   No .sparkle/sparkle-config.md found.
   Run /sparkle:ignite to set up or update Sparkle in this project.
   ```
   **STOP** — do not proceed.
3. **If sparkle-config.md exists**: Read it and extract the `**Sparkle Version**` value.
4. Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` and extract the `version` value.
5. **Compare versions** (major.minor only — patch differences are OK):
   - If project major.minor matches plugin major.minor: **Continue**.
   - If project version is older:
     ```
     SPARKLE VERSION MISMATCH

     Run /sparkle:ignite to bring this project's Sparkle files to the latest format.
     ```
     **STOP** — do not proceed until the refresh is complete.

---

## Sparkle Knowledge Load (run before any question)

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
| existing `.sparkle/tasks/` + `.sparkle/completed/` | Surface similar prior work and patterns to reuse |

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

## Conversation

**Load the engine:** read `${CLAUDE_PLUGIN_ROOT}/context/brainstorming.md` and
follow it exactly. In summary:

1. **Argument handling** (`$ARGUMENTS`):
   - Empty or free-text idea → start a fresh brainstorm from the idea.
   - An existing `feat-slug` (resolve against `git show <metadata_branch>:.sparkle/roadmap/<slug>.md`, falling back to the `chore/sparkle-admin` tip) → brainstorm to flesh out that existing feature; reuse its name/description/priority rather than creating a new one. Scout then re-splits it, and tasks already done stay as they are (as `/sparkle:roadmap feature scout`).
2. **Assess scope first** — decompose multi-subsystem ideas before refining.
3. **Ask clarifying questions one at a time**, multiple-choice preferred,
   grounded in the knowledge just loaded. Never ask the user to size the work;
   Scout measures it.
4. **Propose 2–3 approaches** with trade-offs and a lead recommendation.
5. **Present the design section by section** (architecture, components, data
   flow, error handling, testing); get approval after each.

**HARD GATE — do not proceed past this point until the user explicitly approves
the full design.** No branch, no file write, no commit before approval. This is
text-only; there is no visual companion. When the design is approved, continue
to **Artifact Production**.

---

## Artifact Production (after design approval only)

The conversation's output is two things: the design, written down, and Scout's graph of the
tasks that build it. No task file is written here. Each task's file is written when that task
starts (`/sparkle:task <slug>` or `/sparkle:plan <slug>`), so nothing is created that the next
session would have to undo if the graph changes.

### A. Derive the slug
Derive `<feat-slug>` from the feature name per
`${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` (kebab-case, ≤60 chars). Run the
creation-time collision policy against `git ls-tree <metadata_branch> .sparkle/roadmap/`,
the `chore/sparkle-admin` tip, and in-flight branches from discovery — on conflict offer
(a) resume the existing entry, (b) a different slug, (c) abort. For a brainstorm that
started from an existing `feat-slug`, reuse it (no new feature created).

### B. Write the design doc
Write `.sparkle/creative/<feat-slug>-design.md` capturing the conversational design:
approaches considered, the decision, and rationale (the conversational equivalent of a
`/sparkle:design` output), plus the facts already agreed — invocation, success message,
persistence, verification — that the Spec Writer will need later. `/sparkle:plan` passes this
file to the Spec Writer as its `## Approved Design` block, so the agreement reached here is not
re-litigated when each task is planned.

### C. Run Scout
Run Scout per `${CLAUDE_PLUGIN_ROOT}/context/scout.md`, S1 to S6, with the approved design and
the path of the design doc as its input. The conversation already settled the design, so a
question the design doc answers is not an open design question and gets no design task.

S6 commits the graph and the design doc together through the rolling `chore/sparkle-admin` PR
(`commands/roadmap.md` § Admin Write Path). The design doc rides with the graph rather than a
task branch, because it belongs to the feature and every task's plan reads it.

**Do NOT open a feature PR** — the admin PR carries the graph; each task's own branch carries
its work, and `/sparkle:ship` opens that task's PR (invariant 5).

---

## Finalize & Handoff

**Final display:**
```
BRAINSTORM COMPLETE

Feature:   <feat-slug> (<feature name>)
Design:    creative/<feat-slug>-design.md
Graph:     roadmap/<feat-slug>.md — <n> task(s), on chore/sparkle-admin
Next task: <slug> (route <fast|full>)

Next likely: /sparkle:task <slug>     (route fast)
             /sparkle:plan <slug>     (route full)
```
