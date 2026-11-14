# Subagent Dispatch (control-flow contract)

**A Sparkle dispatch runs in the background, and you wait for it to finish.** Every dispatcher —
the `/sparkle:build` session → its workers, and every other command the same way — starts a
child with the Agent tool, then waits for that child's completion notification and acts on the
report it carries. You never do the child's step yourself while it runs.

## This is the named vendor-coupling seam

This file is `docs/guiding-principles.md` Lens 3's positive example (§ Isolate): the one place a
Claude-Code-specific behaviour — how the Agent tool schedules a subagent and hands its result
back — is written down as a dependency instead of assumed. A port to another harness starts here.
`benchmark/harness.py`'s external-driver design — shelling out to the CLI per phase from outside
the harness — is the reference shape for a host with no subagent tool.

What Claude Code does ([docs](https://code.claude.com/docs/en/sub-agents#run-subagents-in-foreground-or-background)):

- "With nothing configured, a subagent that Claude spawns from your main conversation starts in
  the background." A request to wait is not always honoured (fork mode on starts every one in
  the background), so Sparkle sets no foreground flag and does not depend on one.
- "A background subagent's results reach Claude as a completion notification in a later turn.
  Claude waits for that notification before reporting the subagent's results."

## The rule

1. **Dispatch, then wait for the completion notification.** The report is in the notification,
   or in the agent's hand-back message when it delivers one. Read its `status` and act on it.
   Until the notification arrives, do not start the next step that needs the agent's output,
   and do not do the agent's work yourself.
2. **The finish is proven by a hook, not by you.** `hooks/dispatch-record.sh` writes a
   dispatch's log line when the agent finishes (its `SubagentStop`), not when it starts, and
   files the standards agent's report then. `scripts/commit-guard.sh` C6 counts a dispatch only
   once that line exists, so a phase committed while an agent is still running is refused, and
   the refusal names the launch.
3. **Do not invent another completion signal.** No polling the agent's output file for a
   marker, no `SendMessage` to ask for status, no agent-id bookkeeping of your own: the
   notification is the signal, and the hook is the proof.

## Parallelism

Some steps want several agents at once — `/sparkle:c4`'s walkers, `/sparkle:spec`'s research
lanes, `/sparkle:verify`'s runners; `/sparkle:build` runs one worker at a time.

- Start them in **one assistant message**, then wait until **every** notification has arrived
  before the step that reads their results.
- **Single-writer safety (shared checkout).** Concurrent children write to the same worktree.
  Run together only children whose file sets are **disjoint** (c4's per-directory outputs are
  distinct files). Children that share files run one after another.

## A session that stopped

A background agent stopped before it finished (the session closed, or the agent was killed)
gets no `SubagentStop`, so it leaves no log line and no report. Running the command again never
reattaches to it: it reads what is on the branch (the task file, plus which output files exist)
and **dispatches again the step whose output is missing**, from clean state.

## A command's model pin

A command's `model:` frontmatter holds for the turn it started in. A completion notification
starts a new turn, so after the first one the session runs on its own model again. The commands
that pin a model (`ignite`, `c4`) pay that cost knowingly.

## Applies to

Every dispatch in `commands/` and `context/`: the build workers (`context/build-steps/`, step3
TDD, step7 verifier, step8a standards, step8b adversarial, and the Recovery-Ladder
re-dispatches), Scout, the spec writer, the research lanes, the c4 agents, and verify's runners
and synthesizer. Step 0.5 dispatches nothing: it runs `scripts/worktree-setup.sh` directly.
