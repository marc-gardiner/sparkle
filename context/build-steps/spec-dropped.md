# A task that drops spec: the quality steps

`/sparkle:build` loads this page for a task whose graph drops `spec`. It is that task's version of
build's tests-first step, verifier, standards check and adversarial check. It does not restate those steps. It
names the agent each one dispatches, the page that owns the prompt and the gate, and what differs
because the task has no phases and no human phase approval. It runs in the task's worktree, on
`<type>/<slug>`, like every build.

**The agents are the build agents, dispatched the same way.** Each runs with its own contract
(the verifier only runs and reports; the adversarial verifier returns evidence,
not an opinion), at its own model tier (the TDD agent at the task's, below), and you wait for
each one's completion notification (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`). `/sparkle:build` owns the gate decisions, as the
`/sparkle:build` session does. Nothing here is a lighter copy of an agent, because a copy is a second
contract that can drift from the first.

## Which steps run

Read the task file's frontmatter. `dropped:` is copied there from the task's graph entry
(`commands/build.md` § The task file). A quality step listed in `dropped` with a reason is skipped, and
the run prints `<step>: skipped — <reason>`. A step not listed is run. A task file with no
`dropped:` line (a task with no graph entry) runs all four. `build` dropped with a reason skips
all four, since they are parts of it (`context/scout.md` "Steps").

`scripts/commit-guard.sh`'s `workers-dispatched` check reads the dispatch log (only dispatches since the task file's commit, the
one this commit is built on, count), and the dropped list from Scout's graph itself
rather than from the task file's copy: first the metadata branch, then the `sparkle/admin` tip
(where a graph waits until its admin PR merges), and never the commit under check, which could have
rewritten its own entry. Only when no graph has the task's
entry does it use the task file's `dropped:` line. A step you skip without a reason is a step it demands.

## Order and dispatch

| # | Step | Agent | Prompt and gate: follow this page | What differs when spec is dropped |
|---|---|---|---|---|
| 1 | `tests-first` | `build-tdd-agent` | `build-steps/tdd.md` | One pass for the whole task. Record `BASE=$(git rev-parse HEAD)` first. |
| 2 | `verifier` | `build-verifier-agent` | `build-steps/integration-verification.md`, incl. the test run's coverage command and suite (the one pass is the task's last phase, so a task that also drops verify runs the full suite), the optional checks and CI parity | The verifier runs the spec check itself, so the separate inline spec check in `commands/build.md` § The spec check when the verifier is dropped runs only when this step is dropped. Its `ci_not_run:` lines are shown to the human before `Next likely`, in place of build's phase gate. A test the verifier reports under `known_failures:` (listed in profile.md § Known Failures) does not fail the step; show the list, and a `known_now_passing:` entry means its row can go (`integration-verification.md` § Known failures). |
| 3 | `standards` | `build-standards-agent` | `build-steps/standards-check.md` | — |
| 4 | `adversarial` | `build-adversarial-verifier-agent` | `build-steps/adversarial-verification.md`, incl. its bound check | The log is `.sparkle/.test-logs/adversarial-<slug>.md`. |

Substitutions in every prompt template on those pages:

- **Working directory**: the task's worktree, `git rev-parse --show-toplevel` from inside it.
- **Phase name** (and "phase N of M"): the task's goal; there is one phase.
- **The diff**: nothing is committed yet, so the three-dot form `git diff <base>...HEAD` shows
  nothing. Give the agent `git diff BASE` plus the untracked files from
  `git status --porcelain`, as the files changed. `scripts/adversarial-techniques.sh` takes `BASE`
  as it is (it reads uncommitted and untracked changes itself) and `.sparkle/tasks/<slug>.md`.
- **Acceptance criteria**: the graph entry's goal. Scout writes none for a task that drops spec.
  When the entry names `repro:` tests, add to the first TDD prompt: these tests fail today and
  pass when the task is done; run them first, on their own, as the failing run, before writing
  any new test. Commit-guard's `tests-proven` check needs that failing run on record.
- **Add a `slug: <slug>` line** to each prompt, so `hooks/dispatch-record.sh` can attribute the
  dispatch even if the agent's working directory is not on `<type>/<slug>`.
- **The standards prompt's Lenses block**: write the `=== FILL LENSES` line as
  `build-steps/standards-check.md` § The Lenses block says, with the task's worktree as
  `dir` and the same files as the diff above; `hooks/dispatch-fill.sh` runs `quality-lenses.sh
  --inject` there and puts its whole output in place of the line. `scripts/commit-guard.sh`'s `lenses-delivered` check
  checks the task commit for it, as it checks a build phase.
- **The Rules block** in every TDD and standards prompt: run `agent-rules-select.sh --inject` as
  `build-steps/tdd.md` § The Rules block says, from the task's worktree (where commit-guard's
  `rules-delivered` check runs it again, so a run from another checkout pastes a rule set that check refuses), with the same task file,
  and paste its whole output. The files: at the first TDD dispatch, the `files` of the task's
  graph entry; at every later dispatch, the same files as the diff above. A refusal is handled
  there too: rebuild the index once and run it again; a second refusal stops the step, with the
  work left uncommitted on `<type>/<slug>`, and the dispatch does not go out. In the standards
  prompt, write the `=== FILL RULES` line of `build-steps/standards-check.md` § The Rules
  block instead, and the hook runs the selector there.
- **The standards report check**: when the agent returns, run
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/standards-report-check.sh "$(git rev-parse --show-toplevel)" <slug>`
  as `build-steps/standards-check.md` § The report check says: one re-dispatch on exit 1,
  then stop and tell the human "The standards report still disagrees with itself. [REPORT DISAGREES]", show the failure lines, and end with "Fix: tell me to re-run the standards agent, or fix those lines yourself". The `report-agrees` check checks the task commit's last standards report the same way.
- **Where the Trust Ledger note goes**: the one `## Trust Ledger` block below. There is no phase, so its `phase` is `-`.

**The task's model and effort.** Before the first dispatch, run
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/task-model.sh "$(git rev-parse --show-toplevel)" <slug>` and print
each `warning:` line. Exit 0: pass its `model` and `effort` on every `build-tdd-agent` dispatch,
fix loop included. Exit 1: leave both out, and the agent runs at its frontmatter.

Run the steps in the order above, one at a time. A step runs on the final code, so any fix
re-runs every step after it, and the one that found the problem.

## A step finds something

Each page's gate logic decides, not the agent. A verifier FAIL, a Blocker from standards, or an
adversarial `DEFECT_FOUND` goes to the same fix loop the build uses: re-dispatch
`build-tdd-agent` under `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md`, run
`scripts/investigation-guard.sh` over its iteration logs (the ceiling is 2 fixes per loop, its `ceiling` check),
re-run the affected tests, then the step that failed and the ones after it. An `Escalation Trigger:`
of `hypotheses exhausted` or `root cause outside your scope` gets the rescue in
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue. At the ceiling, or on
a guard exit 1 that a re-dispatch does not clear, **stop**: leave the work uncommitted on
`<type>/<slug>`. Tell the human "<the failing check> still fails after the fixes. [INVESTIGATION LIMIT]", show what failed and the assumption the failed fixes shared (`model-map.md` § The rescue), and end with "Fix: tell me which approach to try next, or fix it yourself and run /sparkle:build <slug> again". A survived mutant is recorded and does
not block, as in build.

Run `scripts/adversarial-guard.sh` over the adversarial log, as the adversarial check says. You run it; the
agent does not.

## What gets written

After the steps, append one `## Trust Ledger` block to the task file and commit it with the work. The
task has no Implementation Roadmap and one pass, so the block's `phase` is `-`. It is a reading aid
for the human, for `/sparkle:verify`'s capture and for the trust package.
`scripts/commit-guard.sh`'s `workers-dispatched` check never reads it; it reads the dispatch log.

```yaml
- phase: -
  verifier: {tests: 12/12, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}
  runner_summary: "12 passed, 0 failed"
  standards: {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}
  adversarial:
    techniques_resolved: "mutation, edge-case: always; fault-injection: not run — no changed production line handles an error"
    techniques_run: [mutation, edge-case]
    mutation: "4/5 killed on phase diff"
    survivors: [src/rates.py:41 — no test asserts the rounding]
    adversarial_tests_kept: 2
    adversarial_tests_discarded: 0
    defects_found: 0
    guard: pass
  deliberately_not_tested: []
  doc_mismatch: [README.md: says tabs; the code uses 4 spaces]
  quality:
    - <one line per dimension>
  phase_gate: {verdict: n/a — spec dropped}
```

The fields are the ones build's verifier, standards check and adversarial check record in a Trust Ledger
(`build-steps/update-sparkle-files.md` § The Trust Ledger block), copied from the same returns, and the
block has the same shape. Two things differ: `phase` is `-`, and `phase_gate` is
`{verdict: n/a — spec dropped}`, because no human approves a phase. A quality step that was
skipped has its field read `skipped — <reason>`, for example `adversarial: skipped — a rename,
nothing to mutate`. No lens value is copied: the script reads each lens dimension's value from the
standards report the hook kept, once `scripts/standards-report-check.sh` passes it
(`docs/quality-programme-design.md` § Lens values are read from the kept report).
Then add the evidence lines with the script, never by hand. It appends them to this block, one
per quality dimension, and reads every other measured value from those fields. It tells this case
from a phase by the block's `phase: -`; its phase argument is `-`, not a flag:

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --quality "$Q" .sparkle/tasks/<slug>.md -
```

A dimension whose step was skipped reads `skipped — <step> dropped: <reason>` only when Scout's
approved graph dropped that step (or `build`), read the way the commit guard's `workers-dispatched` check reads it: the graph
first, the task file's `dropped:` line only when no graph has the task. A step you mark skipped that
the graph did not drop reads `not covered — <step> was not run and Scout did not drop it`.

## Then the commit is checked

When the task keeps `tests-first`, run the affected tests once more right before the commit, with
the affected-test command (`affected-test-selection.md`) on its own (no pipe, `;` or `||` after it): the guard's `tests-proven` check needs a failing run
before a passing one in this pass, and the last run passed on exactly the code being committed,
and the adversarial verifier changes files after the earlier runs. `hooks/task-commit-guard.sh`
runs the same guard on the commit before it is made and blocks it on a FAIL; a blocked commit was
never made, so fix what it names and commit again, without `--amend`.

Commit, then run the guard before anything else uses the commit:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh "$(git rev-parse --show-toplevel)" HEAD
```

Exit 0: the task is committed. Fill `process-integrity`'s evidence line from that exit code,
and commit the one-line change on its own:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --guard-exit 0 .sparkle/tasks/<slug>.md -
git add .sparkle/tasks/<slug>.md && git commit -m "build(<slug>): record the commit guard's result"
```

Exit 1: the guard names each step with no recorded dispatch. The
commit does not count. Do not push it and do not print `Next likely`. Run each named step
(a dropped step with no reason in `dropped` is demanded, so either run it or have the human
approve the drop by editing the graph), amend the commit, and run the guard again. A `lenses-delivered`, `report-agrees` or `rules-delivered`
line names the standards (or, for `rules-delivered`, the TDD) dispatch instead: dispatch that agent again, as its line says. A `tests-proven` line
about the last run: run the affected tests again, then amend. A `tests-proven` line saying no failing run came
before a passing one is not fixed by running the tests again: show it to the human. Exit 2: fix
the invocation. There is no override.
