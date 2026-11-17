---
description: Look back at finished work and record what the next task should do differently
argument-hint: <slug>
---

# REFLECT Command - Task Reflection

Writes a reflection document on the finished task, then proposes its learnings as rules on the
rolling learning PR. Run it after all `/sparkle:build` phases are complete, before or after
`/sparkle:close`. It is optional: `/sparkle:verify`'s capture is the short version that always
happens.

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`**, then
reflect. Deltas for this command:

- Slug resolution requires a slug: `Usage: /sparkle:reflect <slug>`. The
  branch is `<type>/<slug>`.
- The branch sync runs — reflection works on an existing branch.
- The phase gate executes the **Phase Gate: /sparkle:reflect** section of
  `phase-gates.md`, plus any Reference Integrity Checks that apply to the task
  file (design-decision references marked complete, for instance —
  `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`).

---

## Architecture Overview

```
/sparkle:reflect <slug> (this session; no agent is dispatched)
    │
    ├─── Preflight (context-line.md → discovery → clean tree → slug →
    │    sync → branch → phase gate → rules index)   [preflight.md]
    │
    ├─── Verify Prerequisites
    │    └── All implementation phases complete; notice a re-run
    │
    ├─── Write the Reflection           [context/stages/reflection.md]
    │    └── Evaluate the task, trace guardrail misses to corrections,
    │        Extractable Learnings, Technical Debt & Future Work
    │
    ├─── Commit it to the task branch
    │
    ├─── The learning step              [context/learning.md]
    │    └── Its Extractable Learnings → proposed rules on sparkle/learning
    │
    └─── Report
```

## Rules for this command

1. **All implementation phases are complete** before reflection.
2. **Corrections are recorded, not applied.** The Sparkle Corrections the reflection proposes are
   for a person to read in the PR.
3. **Rules go on the learning PR, never the task branch.** The learning step writes `_learned/` rules on
   `sparkle/learning` through `context/learning.md`; nothing else here touches
   `.sparkle/agent-rules/`.
4. **No roadmap edits.** Structural observations stay in the reflection's Technical Debt & Future
   Work section; `/sparkle:close`'s close-out § Promote Structural Observations promotes them when
   it runs after this reflection.

## Sparkle Integration

**Reads (via `git show`: reads come from branches, never from a working tree other than files this command writes):**
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/tasks/<slug>.md` - Task details, implementation roadmap, steps, the `## Trust Ledger` and `## Guard & Recovery Log` (post-rebase tip)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/design/<slug>-*.md` - Design decisions (when a design task fed this one; list via `git ls-tree <type>/<slug> .sparkle/design/`)
- `git log <pr_target>..<type>/<slug>` - Phase completion timeline, commit history (the task's base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, == `<metadata_branch>..<type>/<slug>`)
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/e2e/e2e-<slug>.md` - E2E report, if one exists (`git ls-tree <type>/<slug> .sparkle/e2e/` first — a task whose verify was dropped with a reason has no report, so absence is not an error). The most grounded signal Sparkle produces — real Chromium, real DOM, real axe-core violations — and a source the Extractable Learnings can draw on (`context/verify/e2e.md` § Never touches)
- `.sparkle/reflection/<slug>-capture.md` - Verify's capture of the task (on the task branch, once verify has run), and Claude Code's own session transcripts for what went wrong and how it was recovered (`~/.claude/projects/<project>/<session-id>.jsonl`, [where transcripts are stored](https://code.claude.com/docs/en/sessions#where-transcripts-are-stored); local files, not Sparkle files; if available)

**Creates (in the task's checkout):**
- `.sparkle/reflection/<slug>-reflection.md`

**Updates (in the task's checkout):**
- `.sparkle/tasks/<slug>.md` - the `**Reflection**:` header line

**Branch routing**: the reflection rides the active `<type>/<slug>` branch (see
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`); `/sparkle:close` opens or extends its PR, or a
push extends a PR close already opened. The learning step's rules go on the rolling
`sparkle/learning` PR to `metadata_branch`.

---

## Orchestration Workflow

### Verify Prerequisites

From the task state read at the checkout, verify:

1. **Check Implementation Roadmap**: every implementation phase is marked `[x]`. If any is `[ ]`,
   display the error below and stop.
2. **Check for an earlier reflection**: the phase gate has already checked that the build is
   finished; the point here is to notice a re-run. If `.sparkle/reflection/<slug>-reflection.md`
   already exists on the branch, warn and ask the human to confirm before writing it again.

**If Prerequisites NOT Met:**
```
Reflection has to wait: these phases are not built yet: [list]. [reflection prerequisites unmet]

Implementation Roadmap Status:
- Phase 1: [status]
- Phase 2: [status]
- ...

Fix: /sparkle:build <slug>
```
Stop here.

---

### Write the Reflection

Read `${CLAUDE_PLUGIN_ROOT}/context/stages/reflection.md` and write the reflection yourself, in
this session, from it: what to evaluate, the guardrail-miss analysis, and the document template
with its Extractable Learnings and Technical Debt & Future Work sections. Reading the task's
records once here costs less than handing them to an agent, which would read them all again.

Gather the evidence in one parallel turn: the task file, the commit
history (`git log --oneline <pr_target>..<task_branch>`), the design docs, the E2E report if one
exists, the capture, and the session transcripts if available.

Write `.sparkle/reflection/<slug>-reflection.md` in the task's checkout (the **Worktree** path in
the task file header, or the repository root when the task has none).

---

### Commit the Reflection

Per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, the reflection rides the task branch.

**If NOT a git repository:** skip the commit and the learning step, log
`ℹ️  Not a git repository - skipping commit and the learning step`, and go to Report Completion.

**If git repository:**

1. Update the `tasks/<slug>.md` header:
   ```markdown
   **Reflection**: .sparkle/reflection/<slug>-reflection.md
   ```
2. In the task's checkout, stage both files:
   ```bash
   git add .sparkle/reflection/<slug>-reflection.md .sparkle/tasks/<slug>.md
   ```
3. Commit, with the key insights from the reflection in the body:
   ```bash
   git commit -m "$(cat <<'EOF'
   <slug>: Add task reflection

   ## Summary
   - [Key insight 1 from reflection]
   - [Key insight 2 from reflection]

   ## Evaluation
   - Task Quality: [rating from reflection]

   Reflection: .sparkle/reflection/<slug>-reflection.md

   Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
   EOF
   )"
   ```
   Fill `<executing model name>` with whichever model is running this session (e.g.
   `Claude Sonnet 5`); the template outlives any one model generation.
4. Push: `git push origin <type>/<slug>`. Keep the short commit id for the report.

If the commit fails, stop before the learning step: it reads the reflection from the task
branch. Say why it failed, in plain words, with the commit's own error in brackets at the end of
that line, then `Fix: git add .sparkle/reflection/ && git commit -m "<slug>: Add task
reflection"`.

---

### The Learning Step

Read and run `${CLAUDE_PLUGIN_ROOT}/context/learning.md` with the **reflection** as its document.
It turns the reflection's Extractable Learnings into proposed `_learned/` rules and commits them,
with the rebuilt rules index, on the rolling `sparkle/learning` PR to `metadata_branch`.
When every learning reads `None — …` it does nothing. Keep the lines its `context/learning.md § What the command gets back` hands back for the
report.

---

### Report Completion

```
<slug> · reflect done

Reflection: .sparkle/reflection/<slug>-reflection.md
Task Quality: [rating]
Commit: [short sha] on <type>/<slug>
[The lines the learning step handed back, verbatim: the learning PR, and when its rules reach
other tasks. Or: "No learnings to propose."]

Next likely: /sparkle:close <slug>   (in a fresh session: earlier steps' context adds cost)   [omit when the task is already closed out]
```

Stop here; do not run `/sparkle:close` automatically.

---

## Usage

```
/sparkle:reflect <slug>
```

This will:
1. Run the preflight (preflight.md): discovery, the clean-tree check, the slug, sync and the phase gate
2. Verify all implementation phases are complete
3. Write the reflection from `context/stages/reflection.md`
4. Commit it to the task branch
5. Propose its learnings as rules on the learning PR (`context/learning.md`)
6. Suggest /sparkle:close <slug>, when the task is not closed out yet
