---
description: Write the failing tests, then the code that passes them — one phase per run. For full tasks; a fast task runs through /sparkle:task instead
argument-hint: <slug> [--offline] [--fresh]
---

# SPARKLE-BUILD Command — Code Implementation (subagent orchestrated)

Implements ONE phase of a task via TDD with batched testing, then STOPS for human review. The phase pipeline (discovery, gates, Steps 0.5–11) runs inside the **`sparkle:build-orchestrator-agent`** so the expensive main-loop model is not spent on mechanical orchestration. This command is a thin dispatcher that owns only the **human gate** between phases.

> **Why this shape:** the orchestration is mechanical glue (dispatch → gate → commit). Running it in a cheaper subagent tier with a fresh per-phase context cuts cost on two axes (lower rate + no cross-phase context accumulation) without changing *what* runs — the gates, TDD RED→GREEN, code review, and integration verification all execute in full inside the agent and its subagents. See `docs/orchestrator-cost-findings.md`.

## Step 1: Context line
Print the one-line context header per `${CLAUDE_PLUGIN_ROOT}/context/context-line.md` — this is `entry.context-check`, and it is the only part of the entry lane this dispatcher runs. The orchestrator agent runs the rest (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`), because the lane resolves the slug and enters the work item's checkout, which is its job and not this command's. Computing the line must never block — on any error, print the short form `[<repo> · <branch>]` and continue.

## Step 2: Validate argument
IF `$ARGUMENTS` is empty: STOP with `Usage: /sparkle:build <slug>`.

## Step 2.4: Earlier phases are approved

A phase starts only when every phase already built has its evidence and a human's
approval. Read the task file off the item's branch (`feature/<slug>`, or `task/<slug>`
for a fast task handed over by `/sparkle:task --full`) and run the check:

```bash
git show <branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.gate.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" "${TMPDIR:-/tmp}/<slug>.gate.md"
```

- **Exit 0** → Step 2.5.
- **Exit 2**, or no such branch → skip to Step 3 and let the orchestrator report it.
- **Exit 1** → act on what each line names, then run the check again:
  - **`pending`** — the human never answered that phase's gate (the session ended
    first). Run **Step 5** for that phase now, with the branch tip standing in for the
    agent's returned `commit` in Step 5.2. Approved → re-run the check; changes requested
    → end as Step 5.6 says.
  - **`changes-requested`** — STOP. Print the phase, its note, and: "Phase `<N>` had
    changes requested. There is no automatic rework yet; make the change, then the
    gate has to be answered again before the next phase can start." Do not re-ask the
    gate here and do not edit the verdict.
  - **no Trust Ledger block** — STOP and tell the human: the phase is ticked built but
    there is no record that its verifier, standards and adversarial steps ran. Do not
    write a block to make the check pass; a block nobody's process produced is a
    fabricated record.

There is no override flag. `context/phase-gates.md` § build check 4 runs the same
script inside the orchestrator, as the backstop for this step.

## Step 2.5: Open the phase's nodes

**Why this step lives here:** `hooks/workflow-transition-guard.sh` refuses to dispatch an
agent the graph attributes to a node while no node is open, and the graph attributes the
orchestrator to `build.build`. So the dispatch in Step 3 needs `build.build` already open,
and the orchestrator cannot be the one to open it. This command is the only actor that
runs before the dispatch, so it opens the phase here and the orchestrator resumes inside it.

1. **Find the checkout.** `git worktree list --porcelain`, and take the path whose branch is
   `refs/heads/feature/<slug>` or `refs/heads/task/<slug>` (a fast task handed over by
   `/sparkle:task --full` is on `task/<slug>`). If no worktree holds either, use the current
   checkout when its branch is one of those two. If neither exists, skip to Step 3 and let
   the orchestrator report the missing branch.
2. **Skip if the phase is already open.** In that checkout, run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" .sparkle/tasks/<slug>.md`. If it
   reports `build.build` entered but not completed, this is a resumption or a
   `DECISION_NEEDED` re-dispatch: go to Step 3 without writing anything.
3. **Open the phase.** Check `--can-enter build.phase-each` and append the first entry below,
   then check `--can-enter build.build` and append the second, using
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md --can-enter <node>`.
   **Obey the exit code** — on a refusal print it, STOP, and do not dispatch: the ledger says
   the item is not at a point where a phase can start (`workflow-position.sh` names where it
   is). There is no override flag.

   ```yaml
     - node: build.phase-each
       entered: [ISO-8601 UTC]
       completed: [ISO-8601 UTC]
       input: {class: observed, result: another_iteration}
       next: build.build
     - node: build.build
       entered: [ISO-8601 UTC]
   ```

   Edit `.sparkle/tasks/<slug>.md` in that checkout. The guard does not judge a write to the
   task file itself, because that file is the ledger — so this write is allowed with nothing
   open. Then run `provenance-validator.sh .sparkle/tasks/<slug>.md` and obey its exit code.
4. **Commit it.** `git -C <checkout> add .sparkle/tasks/<slug>.md` then
   `git -C <checkout> commit -m "build(<slug>): open phase"` with the session's attribution
   trailer. Do not push; the orchestrator pushes at Step 11. The commit is required: the
   orchestrator's entry lane refuses to run over uncommitted Sparkle edits.

## Step 3: Dispatch the build orchestrator
Spawn the orchestrator agent to build the **next incomplete phase**. Pass only the variable context — its methodology is its system prompt; do NOT restate the steps.

```
- subagent_type: "sparkle:build-orchestrator-agent"
- run_in_background: false      # synchronous — blocks; its structured return is the tool result (context/subagent-dispatch.md)
- description: "Build orchestration for <slug>"
- prompt: |
    slug: <$ARGUMENTS, minus flags>
    flags: <--offline / --fresh if present>
    Execute your methodology: run the entry lane (discovery, clean tree,
    sync, phase gate) and the next incomplete phase's pipeline (Steps 0.5–11),
    delegating Step 7 integration verification to sparkle:build-verifier-agent.
    Build exactly ONE phase, commit + push to the item's branch (feature/<slug>, or task/<slug>), and return per
    your Return Contract. Do not stop for a human — I (the calling command) own
    the human gate.
```

## Step 4: Relay + human gate
Read the agent's structured return and act on `status` — **do not re-verify or re-run its work** (the agent and the verifier already did; its return is authoritative for the phase):

- **PHASE_COMPLETE** or **BUILD_COMPLETE** — display `summary`, `trust_ledger`, `checklist`, and the pushed `commit`, then run **Step 5: Capture the phase-gate verdict** below before ending the invocation. Show `trust_ledger` as returned: it is the evidence the human approves the phase against (verifier result, standards result, mutation score and survivors, what was deliberately not tested), so it is shown before the Step 5 question, never summarised away.
- **DECISION_NEEDED** — present the agent's `decision` (question + options + its recommended default) to the human via **AskUserQuestion**, then **re-dispatch Step 3** with the chosen answer appended to the prompt so the agent resumes from disk state.
- **ESCALATION** — surface the failing detail to the human and STOP; do not proceed past the gate.

## Step 5: Capture the phase-gate verdict

**Why this step exists, and why it lives here and not in the orchestrator:** the
orchestrator agent never talks to a human (§ Execution Model in
`agents/build-orchestrator-agent.md`), so it writes this phase's `## Trust
Ledger` block with `phase_gate: {verdict: pending}` and stops. This command is
the one thing in the pipeline that *can* ask a human, so it owns filling that
field — the same way `commands/plan.md` owns closing `spec.plan-gate` itself
rather than delegating it. `graph/workflow-graph.yaml`'s `build.phase-gate`
node (`decided_by: human`) is a sibling of `build.build` in the
`build.phase-each` loop body for exactly this reason: they are meant to be
closed by different actors.

1. **Ask.** `AskUserQuestion` — one question, two options:
   - *"Approve phase `<N>` — `<phase name>` for `<slug>`?"*
   - **Approved** (recommended) — phase meets its acceptance criteria.
   - **Changes requested** — something needs fixing before you move on.

   The tool always offers a free-text "Other" escape. Treat a custom answer as
   the `note`; if it does not clearly read as approval, treat the verdict as
   `changes-requested`. A structured pick carries no note.

2. **Locate the worktree.** `git worktree list --porcelain` and find the path
   whose branch is `refs/heads/feature/<slug>` (or `refs/heads/task/<slug>`, for a
   fast task that `/sparkle:task --full` handed to this command). `cd` into it and confirm
   `git rev-parse HEAD` matches the agent's returned `commit` — a mismatch
   means something else wrote to this worktree since the agent returned;
   surface that to the human and stop rather than writing over it.

3. **Fill the ledger, in place, on this phase's own block.** In
   `.sparkle/tasks/<slug>.md` § Trust Ledger, find the block whose `phase:`
   matches the agent's returned phase number and replace
   `phase_gate: {verdict: pending}` with
   `phase_gate: {verdict: <approved|changes-requested>, by: human, at: <ISO-8601 UTC now>}`
   (add `, note: "<text>"` only when Step 1 captured one). This is filling the
   current phase's still-open field, not editing a prior phase's block — the
   append-only rule (`templates/task-template.md` § Trust Ledger) is about not
   rewriting settled history, and this field was never settled.

4. **Close `build.phase-gate` on `## Workflow Provenance`**, in one write
   (`entered` and `completed` the same timestamp — this is a synchronous
   answer, not a long-running node): `input: {class: human, verdict:
   <verdict>}`, `next: build.phase-each` on approval, or `next: build.build`
   on changes-requested (the graph's own `on_fail` edge for this node —
   `build.phase-each`'s loop body retries `build.build` on a FAIL, the same
   shape `build.batch-gate`/`build.integration-gate` already use elsewhere).
   Then run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md`
   and obey its exit code — there is no override flag.

5. **Commit and push**, on the item's branch (`feature/<slug>` or `task/<slug>`):
   `git add .sparkle/tasks/<slug>.md && git commit -m "build(<slug>): record phase <N> gate verdict (<verdict>)"`
   with the session's attribution trailer, then `git push origin <branch>`.

6. **End the invocation:**
   - **Approved, more phases remain** — `Next likely: /sparkle:build <slug>` (next phase).
   - **Approved, that was the last phase** — `Next likely: /sparkle:reflect <slug>`. Do NOT auto-run reflect/ship.
   - **Changes requested** — state plainly that the verdict and note are
     recorded, but the phase's commit and its Implementation Roadmap checkbox
     stand as-is: **there is no automatic rework yet**, and re-running
     `/sparkle:build <slug>` stops at Step 2.4 rather than starting the next
     phase, because this phase is not approved. Ask what to do now — describe
     the fix here and continue in this session, or address it by hand later.

## Usage

```
/sparkle:build <slug>
```

One invocation builds one phase and stops for review. Re-invoke for the next phase; after the final phase the breadcrumb points to `/sparkle:reflect`.