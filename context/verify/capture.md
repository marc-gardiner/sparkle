# Verify — the capture

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md` as the last step of every verify
run (`e2e.md` Step 8, `entry-point.md` Step 6), and on its own when the task's verify was
dropped with a reason. It writes one short record of how the task went, so learning does not
depend on someone remembering to run `/sparkle:reflect` after the details have gone cold
(ROADMAP.md Phase 101).

The record has three parts, in this order of trust:

1. **Numbers** — printed by `scripts/capture-facts.sh` from records that already exist.
   Pasted unchanged.
2. **Questions** — the ones `agents/reflection-agent.md` asks that feed learned rules and
   structural observations, answered from those records.
3. **Satisfaction** — what the human says. Nothing in the logs can say it for them.

It is not a reflection. `/sparkle:reflect` stays as the optional deeper look; this is the
short version that always happens.

## When it runs

| Situation | Do this |
|---|---|
| The verify run ended `PASS` or `PASS_WITH_MAJOR_FINDINGS` | Write the capture. |
| The verify run ended `FAIL` | **Do not write it.** The task is going back to build; say `Capture waits for a passing verify.` and stop. Re-running verify writes it. |
| The approved graph drops `verify` for this task | Verify did not run (`commands/verify.md` § Step 0.2). Write the capture anyway, and say so in its header. |

Running it again replaces the file; there is one capture per task.

## Step 1: The numbers

Materialize what the script reads, then run it from the task's worktree (or the checkout):

```bash
git show <task-branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.capture.md"
# Scout's graph lives on the metadata branch; skip --graph when the task has no feature:
git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md > "${TMPDIR:-/tmp}/<feat-slug>.graph.md"
bash ${CLAUDE_PLUGIN_ROOT}/scripts/capture-facts.sh --root <working_directory> \
     --graph "${TMPDIR:-/tmp}/<feat-slug>.graph.md" <slug> "${TMPDIR:-/tmp}/<slug>.capture.md"
```

Paste its lines under `## Numbers` exactly as printed. Do not round, add to them or fill a
gap by hand: `none recorded` and `unknown` are answers.

## Step 2: The questions

Answer from the records, not from memory of the session. This session ran verify, not the
build, so its evidence is: the Guard & Recovery Log and the `## Trust Ledger` in the task
file, the iteration logs under `.sparkle/.test-logs/` (their `Root Cause:` lines), and the
verify report. Read the format for each answer in `agents/reflection-agent.md`, section
only, not the whole file:

| Heading in the capture | Format and test, from `reflection-agent.md` | Source here |
|---|---|---|
| `### Guardrail Misses` | § Guardrail Misses & Root-Cause Analysis, and the Sparkle Corrections table | each Guard & Recovery Log entry: what the agent got wrong, the systemic cause, the route (`propose a check` when the cause is a missing or too-weak check, else `edit a prose rule`), and the exact file + section to correct |
| `### Extractable Learnings` | § Extractable Learnings — the one-line `- **[category]** ([scope])[ high-stakes]: directive` format. At most 3. | a root cause from an iteration log, a surviving mutant, a verify finding |
| `### Technical Debt & Future Work` | § Technical Debt & Future Work — every item names a **future cost**, not a smell. At most 3. | a surviving mutant, a `deliberately_not_tested` entry, a Major finding |

Two rules that keep this honest:

- **Each item names its source** in brackets at the end: `[iter-log batch-2-iter-3]`,
  `[mutant a.py:3]`, `[finding E2E-MAJ-01]`. An item with no source is dropped.
- **An empty answer is a good answer.** Write `None — <why>` (for example `None — the guard
  passed every phase first try`). Do not invent a lesson to fill the heading. A capture that
  is mostly `None` on a clean task is correct.

`/sparkle:close` reads the last two headings the same way it reads a reflection's, so the
format has to match.

## Step 3: The satisfaction question

Ask the human once, in one message, and wait:

```
One question before this closes out (skip it by saying "skip"):
  1-5, did <slug> feel like flow or overhead?  And where did it drag, if it did?
```

Record the number and their words as given. `skip`, or no answer, is recorded as
`not given`. Do not infer a rating from the logs or the tone of the session, and do not ask
twice.

## Step 4: Write and commit

Write `.sparkle/reflection/<slug>-capture.md` in the task's worktree (or checkout):

```markdown
# Capture: <slug>

**Written by**: /sparkle:verify, <ISO 8601 date>
**Verify**: <Mode> — <Result>, report `.sparkle/e2e/e2e-<slug>.md`
             | dropped — <the reason `scripts/step-dropped.sh` printed, verbatim>

## Numbers
<capture-facts.sh output, unchanged>

## Questions

### Guardrail Misses
<table, or "None — …">

### Extractable Learnings
<up to 3, or "None — …">

### Technical Debt & Future Work
<up to 3, or "None — …">

## Satisfaction
**Rating**: <1-5 | not given>
**Flow or overhead, and where**: <their words | not given>
```

Commit it on the task's branch with the message `capture: <slug>`. Do NOT push; pushing
happens at `/sparkle:close`.

Print: `Capture written: .sparkle/reflection/<slug>-capture.md`.
