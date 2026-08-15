---
description: Autonomously build all remaining phases of a planned Sparkle task — orchestrated by a sub-agent that dispatches a fresh build per phase
argument-hint: <slug> [--offline] [--fresh]
---

# SPARKLE-AUTO-BUILD Command — Autonomous Multi-Phase Build (sub-agent orchestrated)

Drives **all remaining** unchecked phases of a planned task to completion in one
continuous run, proceeding automatically after a thin per-phase compliance review —
the way superpowers' subagent-driven-development executes a plan without pausing
between tasks. The whole run (discovery, gates, pre-flight scan, the phase loop, halt
logic, deviation ledger) executes inside **`sparkle:auto-build-orchestrator-agent`**,
which dispatches a **fresh `sparkle:build-orchestrator-agent` per phase** — the
exact same engine `/sparkle:build` uses. This command is a thin dispatcher that owns only
the **human gate** (the pre-flight clarification and any bubbled-up decision).

> **Why this shape:** the orchestration is mechanical glue (loop → gate → proceed).
> Running it in a cheaper sub-agent tier, with each phase's build in its own fresh
> sub-agent context, cuts cost (lower rate + no cross-phase context accumulation)
> and keeps your main session clean — without changing *what* runs: TDD RED→GREEN,
> code review, integration verification, and the compliance/whole-branch reviews all
> execute in full inside the agents. Two orchestration tiers, max 3 sub-agent levels
> deep (command → orchestrator → build-orchestrator → workers).

This is **not** a planner. It consumes an already-planned task (a `tasks/<slug>.md`
with a populated Implementation Roadmap from `/sparkle:plan`, `/sparkle:task`, or
`/sparkle:brainstorm`) and builds it.

## Step 1: Context line
Print the one-line context header per `${CLAUDE_PLUGIN_ROOT}/context/context-line.md` —
this is `entry.context-check`, and it is the only part of the entry lane this dispatcher
runs. The orchestrator agent runs the rest
(`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`). Computing the line must never block —
on any error, print the short form `[<repo> · <branch>]` and continue.

## Step 2: Validate argument
IF `$ARGUMENTS` is empty: STOP with `Usage: /sparkle:auto-build <slug>`.

## Step 3: Dispatch the auto-build orchestrator
Spawn the orchestrator to drive every remaining phase. Pass only the variable context —
its methodology is its system prompt; do NOT restate the loop, gates, or halt rules.

```
- subagent_type: "sparkle:auto-build-orchestrator-agent"
- run_in_background: false      # synchronous — blocks; its structured return is the tool result (context/subagent-dispatch.md)
- description: "Auto-build orchestration for <slug>"
- prompt: |
    slug: <$ARGUMENTS, minus flags>
    flags: <--offline / --fresh if present>
    Execute your methodology: run discovery + gates, the pre-flight plan scan, and the
    autonomous phase loop (dispatch sparkle:build-orchestrator-agent once per phase, gate
    each with sparkle:auto-build-phase-reviewer-agent, then sparkle:auto-build-final-reviewer-agent
    at the end). Halt only on a halt trigger. Do not stop for a human mid-run — return
    DECISION_NEEDED and I (the calling command) will ask and re-dispatch you.
```

## Step 4: Relay + human gate
Read the orchestrator's structured return and act on `status` — **do not re-verify or
re-run its work** (the agents already did; its return is authoritative):

- **AUTO_BUILD_COMPLETE** — display the run summary, then the `deviation_report` and the
  full `final_review`. If the final review lists Critical/Important findings, surface
  them prominently with `⚠ ACTION REQUIRED: human review before merging — not addressed
  autonomously.` End with `Next likely: /sparkle:reflect <slug>` then `/sparkle:archive <slug>`
  (no PR is opened by this command). Do NOT auto-run reflect/archive.
- **DECISION_NEEDED** — present the orchestrator's `decision` (question + options +
  recommended default) to the human via **AskUserQuestion**, then **re-dispatch Step 3**
  with the chosen answers appended as `resolutions:` so the orchestrator resumes from
  disk state (it skips the pre-flight scan on resume).
- **HALTED** — surface the `halt:` detail (trigger, phase, step, reason) and STOP. End
  with the resume hint: `To resume: /sparkle:auto-build <slug>` · `To investigate:
  /sparkle:build <slug>` (manual, single-phase).
- **ESCALATION** — surface the failing detail to the human and STOP.

## Usage

```
/sparkle:auto-build <slug>
```

One invocation builds **all** remaining phases and stops only on completion, a halt
trigger, or a decision that needs you. A prior halt is a resumption point — re-invoke
to continue. No PR is opened — `/sparkle:archive` opens it.