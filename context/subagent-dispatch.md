# Subagent Dispatch Discipline (control-flow contract)

**All Sparkle orchestration is synchronous.** Every dispatcher — the `/sparkle:build`
session → its workers, and every other command the same way — dispatches a child, the dispatch call **blocks**, and
the child's structured **Return Contract comes back as the tool result**. You consume
that return value directly. There is no other completion signal, and you never
stop-and-wait for one.

This is the single most important control-flow rule in the plugin. Getting it wrong
deadlocks the whole chain silently — no error, no forward progress (see § Why below).

## This is the named vendor-coupling seam

This file is `docs/guiding-principles.md` Lens 3's positive example (§ Isolate): the
one place a Claude-Code-specific behavior — the Agent/Task tool's background-by-default
scheduling — is written down as a dependency instead of assumed. It is also the single
largest surface a port to another harness would have to rebuild: the blocking-dispatch
+ structured-Return-Contract pattern this file specifies threads through
`commands/build.md` and every `context/build-steps/*.md` worker
dispatch (§ Applies to below). A future audit or port starts here instead of
rediscovering the pattern site-by-site.
`benchmark/harness.py`'s external-driver design — shelling out to the CLI per phase
from outside the harness — is the reference shape for what a host with no native
blocking-subagent primitive would need to hand-build in place of this contract.

## The rule

1. **Pin `run_in_background: false` on EVERY orchestration dispatch.** The Agent/Task
   tool **backgrounds by default**; a backgrounded child does NOT return to its
   dispatcher. Every dispatch block in this plugin therefore sets
   `run_in_background: false` explicitly. The blocking call returns the subagent's
   final message (its Return Contract) as the tool result — that IS the handoff.

2. **The return value is the ONLY completion signal.** Read the returned Return
   Contract and act on its `status`. Do not look anywhere else to learn the child
   finished.

3. **Never stop the dispatcher to "wait for a notification."** There is nothing to
   wait for out-of-band — the dispatch already blocked and already returned. A parent
   that dispatches-then-stops is unrecoverable (see § Why).

## Forbidden completion signals (each one deadlocks)

Do **NOT** use any of these to detect or await a child's completion:

- **Background-notification wait.** Dispatching in the background, then stopping with
  "I'll resume when the child notifies me." The Agent tool backgrounds by default and
  the documented way to *get a result before continuing* is `run_in_background: false`
  (a blocking call) — there is **no documented guarantee** that a background child's
  completion re-invokes a *stopped* dispatcher. Observed behavior: the parent never
  wakes (the completion surfaces at the top-active leaf / main session instead), and
  one external nudge buys exactly one more delegate-then-stop step — infinite
  ping-pong. Do not build control flow on the undocumented wake path; block instead.
- **Output-file / log / marker polling.** Watching a child's `.output`/`.log`/temp
  file for a sentinel or "DONE" marker string. The child may finish all its work
  (tests green, lint clean) and **never write the marker** — the poller waits forever
  on a condition that cannot become true.
- **`SendMessage`-by-name for status.** Having a worker report back to its dispatcher
  by agent name. The name may not be registered/reachable ("No agent named … is
  reachable"), so the worker relays to main instead — **bypassing the tier that was
  blocked waiting** — and the control signal never arrives.
- **Agent-ID capture + `TaskOutput` polling.** Storing a child's agent ID to poll its
  status later. With synchronous dispatch there is no window in which to poll: the
  call has either returned (you have the result) or the process died (see § A session that stopped).

## Parallelism — foreground-concurrent only

Some steps genuinely want concurrency — `/sparkle:c4`'s walkers and `/sparkle:spec`'s research
lane fan-out today; `/sparkle:build` has none since its test batches went in v16.3.4. Get
it **without** backgrounding:

- Issue **multiple `run_in_background: false` dispatches in ONE assistant message.**
  The harness runs them concurrently and returns **all** their results in that same
  turn. This is a true barrier — no notification routing, no polling, no rejoin.
- **Never** background children and try to rejoin them later. Backgrounding to get
  parallelism reintroduces every failure mode above.
- **Single-writer safety (shared checkout).** Concurrently-dispatched children write
  to the same worktree. Only co-schedule children whose file sets are **disjoint**
  (c4's per-directory outputs are distinct files). Children that share files run in
  **separate, sequential** messages, not the same concurrent batch. (If a future step
  needs concurrent writers over overlapping files, give each its own worktree — but
  that is not the case today.)

## A session that stopped

Because dispatch is synchronous, **a subagent is never "RUNNING" across sessions.**
Either the dispatch returned (its work is captured, and — for build workers — its
artifacts were committed at the phase boundary) or the dispatching session was killed
mid-dispatch, in which case the child died with it and left **no committed
artifacts**. Running the command again therefore never reattaches to a live child and
never polls an agent ID: it reads what is on the branch (the task file, plus which
output files exist) and **re-dispatches the step whose output is missing** from clean
state. There are no live agent handles to recover.

## Why (the deadlock mechanism, for context)

Sparkle's dispatchers were authored against an older synchronous model ("dispatch →
wait for the return → act on it"). The Agent/Task tool later became **background by
default**. Under that default, "wait for the return" is a contract the harness no
longer honors on its own: the child runs detached, and re-invoking a *stopped*
dispatcher on the child's completion is not a documented contract (observed: the
completion surfaces at the active leaf, not the stopped parent). A model holding a backgrounded child
and a prompt that says "wait" fills the gap by inventing fragile bridges —
stop-for-notification, poll-a-file, `SendMessage`-by-name — every one of which fails
in a way that presents as a silent hang. Pinning `run_in_background: false` restores
the original contract and removes every fragile bridge at once.

## Applies to

Every dispatch in `commands/build.md` and every
`context/build-steps/*.md` worker dispatch (step3 TDD, step7
verifier, step8 code review, step9 documentation, plus the Recovery-Ladder
re-dispatches). Step 0.5 dispatches nothing: it runs `scripts/worktree-setup.sh`
directly. When
editing or adding any dispatch block, set `run_in_background: false` and consume the
structured return — never introduce a forbidden completion signal above. `scripts/agent-registry-guard.sh` A5 fails a dispatch
anywhere in `commands/`, `agents/` or `context/` that does not pin it.