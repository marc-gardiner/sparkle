# Repairing a failing pull-request check

**The one place the repair is written down.** `/sparkle:go` shows `checks: failing: <names>` on
an in-progress task's row and offers this; `/sparkle:build <slug> --ci-repair` runs it
(`commands/build.md` § Read the argument). There is no repair command, no repair agent, no watcher and no
polling (`context/subagent-dispatch.md`): the human runs `go`, says yes, and later runs `go`
again to see what CI said about the push (`docs/quality-programme-design.md` § Repairing a failing pull-request check).

**It is the verifier's fix loop, entered with a different failure.** Same discipline
(`context/iron-law.md`), same worker (the TDD Agent), same gate
(`scripts/investigation-guard.sh`, all its checks), same dispatch rules as
`context/build-steps/integration-verification.md` § The fix-loop investigation gate. What
is different is only the failure to investigate: a failing check's name and its log, where the verifier's
is a failing test run. Nothing below restates the loop; it says how to enter and leave it.

The cap is **three attempts per pull request**, counted in git (below), and each attempt records
a root cause first.

## The steps

1. **Preflight.** Run `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`. The branch is the task's
   `<type>/<slug>`, already pushed, with an open pull request. Slug
   resolution is the argument; the branch sync and the phase gate do not apply (a repair is not a
   phase, and a finished task has none left to gate).

2. **Ask the gate.** From the task's checkout:

   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-repair-gate.sh --base origin/<pr_target>
   ```

   It reads the pull request's checks through `gh` and fetches each failing check's log with
   `gh run view <run> --log-failed`
   ([gh run view](https://cli.github.com/manual/gh_run_view),
   [gh pr checks](https://cli.github.com/manual/gh_pr_checks)). **Obey its exit code.** There is
   no override flag, and the attempt counter is not something you keep: it is the number of
   commits on the branch carrying a `Sparkle-CI-Repair:` trailer, so the same number is read in
   any clone.

   | Exit | First line | What you do |
   |---|---|---|
   | 0 | `PROCEED attempt <n> of 3` | Go on to the investigation. Its `failing:` lines name each check, its run and the log file to investigate. |
   | 1 | `BLOCKED <kind> — you: <what the human has to do>` | Stop. Report it (below). |
   | 2 | `ci-repair-gate: <why it could not run>` | Stop and say why (gh missing or not logged in, base ref absent). An unreadable state is never permission. |
   | 3 | `NOTHING-TO-REPAIR <why>` | Say so and stop: nothing failed, or only a cancelled run, which needs a re-run on GitHub, not a code change. |

   Record the branch tip now (`git rev-parse HEAD`): the second gate call needs it.

3. **Investigate, as the verifier's fix loop does.** Dispatch the TDD Agent (wait for it to finish; the task's
   `model` and `effort`, a fresh Rules block, as the verifier's fix loop dispatches it) with:

   - `PHASE_SLUG: ci-repair-<slug>`, so its record is
     `.sparkle/.test-logs/tdd-ci-repair-<slug>-iter-<N>.md`;
   - `Trigger: CI repair <check names>`. `scripts/investigation-guard.sh`'s `ceiling` check reads it: 3 fixes
     for this loop, counted apart from the verifier's loop and the review-finding loop;
   - the failure: each failing check's name, workflow and run, and the path of its log file from
     the gate's `failing:` line. The agent reads the log (it is the last 2000 lines of the
     failed steps; GitHub masks secrets in it, and the agent still redacts anything
     credential-shaped before quoting it into the record, `iron-law.md` phase 1);
   - the instruction to **reproduce the check locally first**: the command the failing CI step
     ran, narrowed to the smallest case. A check it cannot reproduce locally is an
     `evidence unavailable` escalation, not a guess at a fix (`iron-law.md` § Escalate).

   Then run the guard yourself, as the verifier's fix loop does:

   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/investigation-guard.sh \
     .sparkle/.test-logs/tdd-ci-repair-<slug>-iter-*.md
   ```

   Exit 1 on the field checks (fix-declared to reproduced): re-dispatch once with the output, then escalate. `same-failure` or `ceiling`: escalate at once.
   Escalating here means a **block report** (below), not a further attempt.

4. **Prove it locally.** The affected tests (`context/affected-test-selection.md`),
   and the agent's own `Reproduction:` command, must now pass. Do not push a repair that has
   not.

5. **Commit once, normally.** A new commit on the branch: never `--amend`, never a rebase, never
   a squash. Its message ends with the trailer, numbered by the gate:

   ```
   Sparkle-CI-Repair: attempt <n> of 3 (<check names>)
   ```

6. **Ask the gate again, before pushing.**

   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-repair-gate.sh --base origin/<pr_target> --after <tip from the first gate call>
   ```

   Exit 0 only if the commit sits on top of that tip (`grew`), carries exactly the next trailer (`trailer`),
   and `origin/<branch>` is an ancestor of HEAD, so that a plain push works (`pushable`). Exit 1: do not
   push; a repair that would need `--force` is a block (below).

7. **Push with a plain `git push`**, and say what happened: the attempt number, the root cause,
   the fix, and that CI re-runs on the push. Then stop. **Do not wait for the checks.** The human
   runs `/sparkle:go` later and sees `checks: passing`, `pending` or `failing` again; a failure
   again is the next attempt, up to the cap.

## Blocks

A block ends the run. **The report's first line says what the human has to do**, then why, then
what was tried. The gate's `BLOCKED` line already leads that way; print it first, word for word.

| Block | When | What the human does |
|---|---|---|
| `cap-spent` | The gate counts 3 repair commits on the branch, or the guard's `ceiling` or `same-failure` check fired. Detected before anything is fetched. | Read the repair commits (`git log <base>..HEAD --grep='^Sparkle-CI-Repair'`), and fix the check by hand or close the PR. A fourth attempt is not offered. |
| `outside-repo` | Every failing check is one a code change cannot fix: not a GitHub Actions run of this repository, a log that names a runner, network or credentials failure (a missing secret, an outage), or a log that names no file the repository tracks. Also the agent's escalation `root cause outside your scope`. | Look at the check on GitHub: re-run it, fix the secret or the service, or tell Sparkle the real cause. |
| `red-on-base` | The failing check's workflow also failed on its latest run on the base branch. | Fix the base branch first. |
| `no-log`, `no-pr`, `stale` | The log cannot be fetched; there is no open pull request; the local HEAD is not the PR's head. | The line says. |
| **destructive step** | The fix the root cause calls for would delete data, history or a branch, drop or migrate a datastore, change a secret or a permission, or edit files outside the repository. This one is **judged by you**, not by the script, so stop *before* acting: write the root cause, say what step it would need, and hand it to the human. | Do that step themselves, or decide to. |

**Never force-push and never rewrite the pull request's history.** A repair is a new commit pushed
normally. The second gate call's `grew` and `pushable` checks are the script's half of that; the rest is this instruction.

A pull request with checks mixed between repairable and outside the repo is repaired for the
first and reported for the second (`outside:` lines): the report lists them, and names what the
human has to do about them, ahead of what was fixed.

## What this does not do

- **No merge-conflict repair.** A branch that conflicts with its base is the human's.
- **No autonomous polling or watching.** One run, one push, then stop. `/loop` is the human's
  to start if they want the checks watched.
- **No repair of a check that failed before the pull request existed.** A workflow already red
  on the base branch is `red-on-base`, not this PR's.
- **No new quality pass on the repair.** It gets the verifier's fix loop and the local proof
  (§ The steps, Prove it locally); the standards and adversarial steps are not re-run, and the pull request's own CI and
  its review are what check the repair. Say so in the report.
- **No spend accounting.** Repair attempts are not counted against a budget: there is no spend
  circuit breaker yet. When there is, they go in the same ledger.
