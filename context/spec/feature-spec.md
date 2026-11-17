# The Feature Spec — an idea, talked into purpose, success criteria and design

`/sparkle:spec` loads this when it is given an idea: free text describing something to build, or
a feature slug the human chose to rework. The preflight has already run (`commands/spec.md`
§ Entry); this file starts after it. The stage ends with two things written down — the design and
the feature's numbered success criteria — and Scout's graph of the tasks that build them
(`${CLAUDE_PLUGIN_ROOT}/context/scout.md`). No task file is written here: each one is written when
its task starts (`/sparkle:spec <slug>` or `/sparkle:build <slug>`), so nothing is created that
the next session would have to undo if the graph changes.

---

## Knowledge load (before any question)

Read the following from the metadata branch via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> ...`, never from the local working tree.
Use what you load to shape every question, every proposed approach and the final design. A
missing file is skipped with a one-line note; it never blocks the conversation.

| Source | Use |
|--------|-----|
| `.sparkle/profile.md` | Purpose and Personas (pick the Primary Persona); **Principles** — proposed approaches respect these, flag any deviation with its reason; Architecture, Layout, Testing, Stack and External systems — ground approaches in what exists |
| `.sparkle/quality.md` | Quality targets: which dimensions are enforced, and against what standard (absent = the registry's defaults) |
| `.sparkle/agent-rules/*.md` + `.sparkle/agent-rules/_learned/*.md` | User-supplied + auto-learned rules — they shape the design |
| `.sparkle/roadmap/` (features + `versions/`) | Avoid duplicating a feature; offer to relate or link; a new feature lands in `next` |
| `.sparkle/c4/c4-glossary.md` | Canonical vocabulary (`context/glossary-loader.md § Read the glossary`) |
| existing `.sparkle/tasks/` + `.sparkle/completed/` | Similar prior work and patterns to reuse |

**Agent rules are read here, not indexed.** When rule files exist on the metadata branch
(`git ls-tree -r --name-only <metadata_branch> .sparkle/agent-rules/`, `*.md`), read their content
directly. The rules-index check is left to the later command that dispatches agents, because
rebuilding the index commits, and this stage commits nothing before approval. If the index is
missing or stale, note it.

Then tell the user in a line or two what relevant knowledge you found (e.g. "Primary persona: …;
existing related feature: …; relevant learned rule: …"), so the dialogue is visibly informed.

**Reworking an existing feature** (the route chose it for a feature slug): start from the
feature file's name, description, priority and `success_criteria:` rather than creating a new
feature. Scout re-splits it afterwards, and tasks already done stay as they are (as
`/sparkle:roadmap feature scout`).

---

## Conversation principles

- **Ask in rounds.** Put every question whose prerequisites are settled in one numbered round,
  each with your recommended answer, worded so that "yes" accepts it. A question that depends on
  an open one waits for the next round. Count rounds, not questions; there is no cap. The
  conversation is done when no branch is unvisited and nothing is assumed silently.
- **A project's own rule on how to ask wins.** If its CLAUDE.md or agent rules say how to ask (for
  example one question per turn), follow that in place of rounds.
- **Look up facts, ask only decisions.** If the code, the profile or the glossary can answer it,
  read it. If the user's words disagree with the code or with a glossary term, say so and ask
  which is right.
- **Multiple choice** when it fits.
- **YAGNI ruthlessly** — strip what the purpose does not need.
- **Subtract first** — ask what existing code this lands on. If the requirement had been there from
  the start, would that code look different? If so, say what to remove or reshape first; the answer
  goes in the spec.
- **Incremental validation** — present the design in sections and get each approved.
- **Be flexible** — go back and re-clarify when something stops making sense.
- **No sizing talk.** Scope comes out of the conversation; Scout measures size afterwards.
- **Ground every question and approach in the knowledge loaded above** (personas, Guiding
  Principles, tech stack, learned rules, existing roadmap).

## Flow

1. **Assess scope.** If the idea spans several independent subsystems, say so first and agree
   the boundaries. Design all of it: splitting the result into session-sized tasks is Scout's job
   once the spec is approved.
2. **Purpose.** One or two sentences: who this is for and what changes for them.
3. **Success criteria.** Number them `SC-1`, `SC-2`, … Each is one line saying what a user, or a
   check, can observe when the feature works — the outcome, not how it is built. Draw them out
   in rounds. When reworking a feature, an unchanged criterion keeps its id, and a
   new one takes the next free number; ids are never reused or renumbered, because tasks name them.
4. **Approaches.** Propose 2–3 with trade-offs; lead with a recommendation and say why, grounded
   in the profile's Principles, Architecture and Stack.
5. **Design, section by section** — architecture, components, data flow, error handling, testing —
   each scaled to its weight, with a check after each that it looks right. Units with one clear
   purpose, well-defined interfaces, each testable on its own.
6. **The whole spec, once more.** Purpose, the numbered success criteria and the design together,
   for one approval.

## Approval gate

Create no branch, write no Sparkle file and commit nothing until the user has explicitly approved
the whole feature spec — purpose, success criteria and design — so a rejected idea leaves nothing to clean up. This holds for every idea, however
small: the spec may be short, but it is presented and approved first. There is no visual companion;
this is text only.

---

## After approval

### A. The slug

Derive `<feat-slug>` from the feature name per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`
(kebab-case, ≤60 chars). Run its creation-time collision policy against
`git ls-tree <metadata_branch> .sparkle/roadmap/`, the `sparkle/admin` tip and the in-flight
branches from discovery — on conflict offer (a) rework the existing feature, (b) a different
slug, (c) abort. A rework keeps its slug.

### B. The design doc

Write `.sparkle/design/<feat-slug>-design.md`: the purpose, the approaches considered, the
decision and its reason, and the facts already agreed — invocation, success message, persistence,
verification — that the spec writer will need. Refer to success criteria by id; the list itself
lives in the feature file (C). `/sparkle:spec <slug>` pastes this doc into the spec writer's prompt
as its `## Approved Design` block, so what was agreed here is not argued again for each task.

### C. Scout

Run Scout per `${CLAUDE_PLUGIN_ROOT}/context/scout.md`, every step from the trace to the commit, handing it the approved design,
the design doc's path and the numbered success criteria. The feature file carries the criteria in
its frontmatter, ahead of `tasks:`, in exactly this shape:

```yaml
success_criteria:
  - SC-1: A visitor can sign in with email and password
  - SC-2: A wrong password shows one error and keeps the email typed
```

Each task in the graph lists the criteria it covers in `covers:`, and Scout's gate fails a graph
that leaves a criterion uncovered or names one that is not in the list. When the gate names an
uncovered criterion, the split is short of the design: re-split, or bring the criterion back to the
human — the gate's verdict stands either way. The conversation settled the design, so a question
the design doc answers is not an open design question and gets no design-question task.

Scout's commit step commits the feature file and the design doc together through the rolling `sparkle/admin`
PR (`commands/roadmap.md` § Admin Write Path). The design doc rides with the graph rather than a
task branch, because it belongs to the feature and every task's spec reads it. The admin PR carries
the graph; each task's own branch carries its work, and `/sparkle:close` opens that task's PR.

---

## Final display

```
<feat-slug> · feature spec done

Feature:   <feat-slug> (<feature name>)
Design:    design/<feat-slug>-design.md
Criteria:  SC-1 … SC-<n>, each covered by a task
Graph:     roadmap/<feat-slug>.md — <n> task(s), on sparkle/admin
Next task: <slug>

Next likely: /sparkle:spec <slug>     (adds this task's own checklist and phases)
             /sparkle:build <slug>    (the task drops spec)
```
