---
description: Hunt the whole repo for bugs and prove each with a failing test. Writes the fix plan, never the fix
argument-hint: [ceiling] [scope] [--plan]
disable-model-invocation: true
---

# SPARKLE-BUG-HUNT Command

Reads the highest-blast-radius code for the checks nobody wrote, proves each suspected bug with a test
that fails today and is skipped by default, and writes one remediation document a fix session can work
straight through. A hunt finds and proves bugs. It never fixes them: fixing is
`/sparkle:build "<the remediation document>"`.

## Entry

Flags: --plan, --no-mutation

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** The hunt reads the repo and not
Sparkle's state, and it makes its own branch, so most of the preflight does not apply: the version check
(it runs with no `.sparkle/`), discovery (it runs `git fetch origin --prune` itself), slug resolution,
the branch sync, the checkout and the phase gate.

**The model.** This command is recommended on Sonnet, not pinned: a pin holds only until the first agent
reports back (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md` § A command's model). When the model you
run on is not a Sonnet model, print one line and carry on:
`Sparkle: /sparkle:bug-hunt is recommended on sonnet, and this session is on <family>. Switch with /model sonnet and run it again, or carry on.`
The hunters it dispatches run on Opus, from their own file.

**Arguments.**
- `ceiling`: a whole number, the most findings the hunt reports. It is a ceiling on effort, not a quota:
  the hunt reports what it finds. None given means no ceiling.
- `scope`: a folder, a glob, or a short list of areas. None given means the whole repo.
- `--plan`: stop after the charter and the area measure. It runs no mutation, dispatches nothing and
  writes nothing.
- `--no-mutation`: skip the mutation run in the aim step. The record says `not run: --no-mutation`.

## Usage

```
/sparkle:bug-hunt                     # the whole repo, no ceiling
/sparkle:bug-hunt 10 src/billing      # at most 10 findings, one folder
/sparkle:bug-hunt --plan              # what would be swept, and nothing else
```

It will:
1. Charter the hunt: the ceiling, the scope, whether tests can run and a run can be recorded, the
   project's rules, and the last hunt's lists of what it did not sweep and what it rejected
2. Aim: split the repo into areas sized to fit one session, rank them by blast radius, and read the
   files close-outs marked as strained, and the mutation survivors, first
3. Hunt: one `bug-hunt-agent` per area, three at a time, each writing a gated failing test per bug
4. Prove: run the merged tests with the gate on (they must fail) and off (the suite must pass)
5. Check: `scripts/bug-hunt-guard.sh` reads the record; the hunt is done only when it exits 0
6. Hand off: one PR of the gated tests and the remediation document, and the `/sparkle:build` request
   that fixes them

## Flow

Read `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/flow.md` and follow it from Charter to Hand off. It names
the branch, the worktrees and the document, and each step's script. These load only at the step that
needs them:

- `${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md`: the rules every finding follows, shared with
  `/sparkle:docs-review`.
- `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/bug-classes.md`: the defect classes, their probes and tells, and
  severity by impact.
- `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/repro-gating.md`: how to write a repro that survives any correct
  fix, and the gate for each test framework. Read it when the gate file is written.
- `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/tooling.md`: which tools serve a hunt and the ratchet. Read it in the
  aim step.
- `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/remediation-template.md`: the document and its record format. Read it
  when the document is written.

Dispatches follow `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`: each runs in the background, you
wait for its completion notification, and you never do the hunter's reading while it runs.
