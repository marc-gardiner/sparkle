---
description: TDD implementation workflow — orchestrated by a sub-agent (one phase per invocation)
argument-hint: <slug> [--offline] [--fresh]
---

# SPARKLE-BUILD Command — Code Implementation (sub-agent orchestrated)

Implements ONE phase of a task via TDD with batched testing, then STOPS for human review. The phase pipeline (discovery, gates, Steps 0.5–11) runs inside the **`sparkle:build-orchestrator-agent`** so the expensive main-loop model is not spent on mechanical orchestration. This command is a thin dispatcher that owns only the **human gate** between phases.

> **Why this shape:** the orchestration is mechanical glue (dispatch → gate → commit). Running it in a cheaper sub-agent tier with a fresh per-phase context cuts cost on two axes (lower rate + no cross-phase context accumulation) without changing *what* runs — the gates, TDD RED→GREEN, code review, and integration verification all execute in full inside the agent and its sub-agents. See `docs/performance-optimization-2.0.md` Part 8.

## Step 1: Context line
Print the one-line context header per `${CLAUDE_PLUGIN_ROOT}/context/context-line.md` — this is `entry.context-check`, and it is the only part of the entry lane this dispatcher runs. The orchestrator agent runs the rest (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`), because the lane resolves the slug and enters the work item's checkout, which is its job and not this command's. Computing the line must never block — on any error, print the short form `[<repo> · <branch>]` and continue.

## Step 2: Validate argument
IF `$ARGUMENTS` is empty: STOP with `Usage: /sparkle:build <slug>`.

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
    Build exactly ONE phase, commit + push to feature/<slug>, and return per
    your Return Contract. Do not stop for a human — I (the calling command) own
    the human gate.
```

## Step 4: Relay + human gate
Read the agent's structured return and act on `status` — **do not re-verify or re-run its work** (the agent and the verifier already did; its return is authoritative for the phase):

- **PHASE_COMPLETE** — display `summary`, `checklist`, and the pushed `commit`. STOP for human review. End with `Next likely: /sparkle:build <slug>` (next phase).
- **BUILD_COMPLETE** — display the final checklist. End with `Next likely: /sparkle:reflect <slug>`. Do NOT auto-run reflect/archive.
- **DECISION_NEEDED** — present the agent's `decision` (question + options + its recommended default) to the human via **AskUserQuestion**, then **re-dispatch Step 3** with the chosen answer appended to the prompt so the agent resumes from disk state.
- **ESCALATION** — surface the failing detail to the human and STOP; do not proceed past the gate.

## Usage

```
/sparkle:build <slug>
```

One invocation builds one phase and stops for review. Re-invoke for the next phase; after the final phase the breadcrumb points to `/sparkle:reflect`.