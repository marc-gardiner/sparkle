# Verify — the capture

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md` as the last step of every verify
run (`e2e.md` Step 9, `entry-point.md` Step 6), and on its own when the task's verify was
dropped with a reason. It writes one short record of how the task went, so learning does not
depend on someone remembering to run `/sparkle:reflect` after the details have gone cold
(ROADMAP.md Phase 101).

The record has two parts, in this order of trust:

1. **Numbers** — printed by `scripts/capture-facts.sh` from records that already exist.
   Pasted unchanged.
2. **Questions** — the ones `agents/reflection-agent.md` asks that feed learned rules and
   structural observations, answered from those records.

It asks the human nothing. It used to ask for a 1-5 rating of how the task felt; nothing read
the answer, so the question was removed (ROADMAP.md Phase 66 keeps the idea, for when something
reads it).

It is not a reflection. `/sparkle:reflect` stays as the optional deeper look; this is the
short version that always happens.

## When it runs

| Situation | Do this |
|---|---|
| The verify run ended `PASS` or `PASS_WITH_MAJOR_FINDINGS` | Write the capture. |
| The verify run ended `FAIL` | **Do not write it.** The task is going back to build; say `Capture waits for a passing verify.` and stop. Re-running verify writes it. |
| The approved graph drops `verify` for this task | Verify did not run (`commands/verify.md` § Step 0.2). Write the capture anyway, and say so in its header. |

Running it again replaces the file; there is one capture per task.

## Step 0: latency's UI half

A UI phase's `latency` evidence line was written `pending` at build Step 10: a UI's latency is its
Core Web Vitals, and only this command has the live page (`docs/quality-programme-design.md`
§ 69). Fill it now, in the task's worktree (or checkout), from the task file there:

```bash
# A browser walk ran (context/verify/e2e.md): give its run directory.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --web-vitals .sparkle/tasks/<slug>.md .sparkle/e2e/artifacts/<run-id>/
# An entry-point run, or a dropped verify: no directory.
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --web-vitals .sparkle/tasks/<slug>.md
```

The script decides the result itself: the walk's reading from `scripts/web-vitals.sh`, compared
against the line's threshold; `skipped` for a dropped verify or an entry-point run (the
report's `**Mode**:` line); `not covered` when a browser walk's report is given no directory, or
there is no report. It changes only lines
that read `pending`, so running it twice changes nothing, and with none it says so and exits 0.
Print its last line. A changed task file goes into the commit in Step 3.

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
| `### Sparkle Corrections` | § Guardrail Misses & Root-Cause Analysis, and the Sparkle Corrections table | the Guard & Recovery Log entries, read for their cause: one row per cause with its route (`propose a check` when the cause is a missing or too-weak check, else `edit a prose rule`), the exact file + section, the root cause and the correction. Do not list the entries themselves: `/sparkle:close` lists each one from the record (`scripts/sparkle-findings.sh`) |
| `### Extractable Learnings` | § Extractable Learnings — the one-line `- **[category]** ([scope])[ high-stakes]: directive` format. At most 3. | a root cause from an iteration log, a surviving mutant, a verify finding |
| `### Technical Debt & Future Work` | § Technical Debt & Future Work — every item names a **future cost**, not a smell. At most 3. | a surviving mutant, a `deliberately_not_tested` entry, a Major finding |

Two rules that keep this honest:

- **Each item names its source** in brackets at the end: `[iter-log batch-2-iter-3]`,
  `[mutant a.py:3]`, `[finding E2E-MAJ-01]`, `[guard-log phase 2]`. An item with no source is
  dropped.
- **An empty answer is a good answer.** Write `None — <why>` (for example `None — the guard
  passed every phase first try`). Do not invent a lesson to fill the heading. A capture that
  is mostly `None` on a clean task is correct.

`/sparkle:close` reads the last two headings the same way it reads a reflection's, so the
format has to match.

## Step 3: Write and commit

Write `.sparkle/reflection/<slug>-capture.md` in the task's worktree (or checkout):

```markdown
# Capture: <slug>

**Written by**: /sparkle:verify, <ISO 8601 date>
**Verify**: <Mode> — <Result>, report `.sparkle/e2e/e2e-<slug>.md`
             | dropped — <the reason `scripts/step-dropped.sh` printed, verbatim>

## Numbers
<capture-facts.sh output, unchanged>

## Questions

### Sparkle Corrections
<table, or "None — …">

### Extractable Learnings
<up to 3, or "None — …">

### Technical Debt & Future Work
<up to 3, or "None — …">
```

Commit it on the task's branch with the message `capture: <slug>`, with the task file when
Step 0 filled a line in it. Do NOT push; pushing
happens at `/sparkle:close`.

Print: `Capture written: .sparkle/reflection/<slug>-capture.md`.
