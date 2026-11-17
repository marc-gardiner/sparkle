# Verify — the capture

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md` as the last step of every verify
run (`e2e.md § The capture`, `entry-point.md § Commit and report`), and on its own when the task's verify was
dropped with a reason. It writes one short record of how the task went, so learning does not
depend on someone remembering to run `/sparkle:reflect` after the details have gone cold.

The record has two parts, in this order of trust:

1. **Numbers** — printed by `scripts/capture-facts.sh` from records that already exist.
   Pasted unchanged.
2. **Questions** — the ones `context/stages/reflection.md` asks that feed learned rules and
   structural observations, answered from those records.

It asks the human nothing. It used to ask for a 1-5 rating of how the task felt; nothing read
the answer, so the question was removed.

It is not a reflection. `/sparkle:reflect` stays as the optional deeper look; this is the
short version that always happens.

## When it runs

| Situation | Do this |
|---|---|
| The verify run ended `PASS` or `PASS_WITH_MAJOR_FINDINGS` | Write the capture. |
| The verify run ended `FAIL` | **Do not write it.** The task is going back to build; say `Capture waits for a passing verify.` then `Fix: run /sparkle:build <slug> to fix what verify found, then /sparkle:verify <slug> again.` and stop. Re-running verify writes it. |
| The approved graph drops `verify` for this task | Verify did not run (`commands/verify.md` § Choose the mode). Write the capture anyway, and say so in its header. |

Running it again replaces the file; there is one capture per task.

## Fill the lines build left pending

A dimension whose cadence is `verify` (latency, by default) was written `pending` at build: only
this command has the running app and the live page (`docs/quality-programme-design.md` § Core Web Vitals, read from the browser walk). Fill
the lines now, in the task's worktree (or checkout), from the task file there:

A browser run ran (`context/verify/e2e.md`): give its run directory.

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --verify --quality "$Q" .sparkle/tasks/<slug>.md .sparkle/e2e/artifacts/<run-id>/
```

An entry-point run, or a dropped verify: no directory.

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --verify --quality "$Q" .sparkle/tasks/<slug>.md
```

`judged-quality.sh` writes the `quality.md` the task is judged by (the metadata branch's, never the
worktree's own); exit 2 from it: stop and show its message.

The script decides each result itself, from readings a script took, never from your reading of the
run. For latency that is the Apdex score from the run `e2e.md § Backend latency` / `entry-point.md § Backend latency`
made (`scripts/latency-apdex.sh`) when the task changed an API, and the run's Core Web Vitals
(`scripts/web-vitals.sh`) when it changed a UI file, the lower of the two when it did both, compared
against the line's threshold. `skipped` is for a task with neither, a dropped verify, or an
entry-point run (the report's `**Mode**:` line) with no page; `not covered` for a half the task owes
and has no reading for (a browser run's report given no directory, no report, no latency record).
It refuses a run directory that is not the one the task's verify report names (exit 1, nothing
written): do not work round that, say so. It changes only lines that read `pending`, once, so
running it twice changes nothing, and with none it says so and exits 0. A line it has no reading
for stays `pending`, and `/sparkle:close` lists it as not covered. Print each of its last lines. A
changed task file goes into the commit (§ Write and commit).

## The numbers

Materialize what the script reads, then run it from the task's worktree (or the checkout):

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-capture.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
TASK="$TASKDIR/<slug>.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/tasks/<slug>.md > "$TASK" || { rm -f "$TASK"; exit 1; }
# Scout's graph lives on the metadata branch; skip --graph when the task has no feature:
GRAPH=$(mktemp "${TMPDIR:-/tmp}/sparkle-graph.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md > "$GRAPH" || { rm -f "$GRAPH"; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/capture-facts.sh --root <working_directory> \
     --graph "$GRAPH" <slug> "$TASK"
```

Paste its lines under `## Numbers` exactly as printed. Do not round, add to them or fill a
gap by hand: `none recorded` and `unknown` are answers.

## The questions

Answer from the records, not from memory of the session. This session ran verify, not the
build, so its evidence is: the Guard & Recovery Log and the `## Trust Ledger` in the task
file, the iteration logs under `.sparkle/.test-logs/` (their `Root Cause:` lines), and the
verify report. Read the format for each answer in `${CLAUDE_PLUGIN_ROOT}/context/stages/reflection.md`,
section only, not the whole file:

| Heading in the capture | Format and test, from `reflection.md` | Source here |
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

`/sparkle:close` reads the last two headings the same way `/sparkle:reflect` reads a reflection's:
the learnings become proposed rules on the learning PR (`context/learning.md`), so the format has to
match, scope hint included.

## Write and commit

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
§ Fill the lines build left pending filled a line in it. Do NOT push; pushing
happens at `/sparkle:close`.

Print: `Capture written: .sparkle/reflection/<slug>-capture.md`.
