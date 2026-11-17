# Verify — running the real entry point

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md` when the project has no browser
run to run: a CLI, a library, an API, a script. It runs the project the way a user would
(the real command, a real request) and checks what comes back against the task's
acceptance criteria. A web app with `.sparkle/e2e-config.md` gets `e2e.md` instead.

`commands/verify.md` has already run the preflight. This flow runs inline in the
command's own session: no runner, no synthesizer, no new agent.

It proves what `/sparkle:build` cannot: build's tests call the code from inside the
project, so they can pass while the real command fails to start, reads the wrong flag, or
prints the wrong thing. Verify does not repeat build's lint, type, build and test run.

## Critical Rules

1. **RUN IT FOR REAL.** Run the project's own entry point as a user would. Do not call
   functions, import modules or run the test suite and call that verification.
2. **NO PROD.** Refuse a command, URL or config that points at production data. There is no
   override flag.
3. **EVIDENCE GATE.** Every finding carries the command that was run and the output (or
   exit code) it produced. A finding with neither is dropped.
4. **A COMMAND THAT CANNOT BE FOUND IS NOT A PASS.** Stop and say what to record (§ Find the command a user would run).
5. **STOP WHAT YOU START.** Kill a server by the PID you captured, never by pattern
   (`context/process-management.md`).

## Where to run

```
IF $ARGUMENTS names a task slug:
    READ the Worktree path from the task file header:
         bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/tasks/<slug>.md
    IF a worktree path exists AND is not "N/A": working_directory = that path
    ELSE: working_directory = project root
    CHECK the task file's `## Implementation Roadmap` has at least one phase. If not, STOP with:
    "<slug> has no implementation to verify. [PHASE GATE FAILED]" and
    "Fix: run /sparkle:spec <slug>, then /sparkle:build <slug>."
ELSE (journey-id, or nothing the preflight could resolve):
    STOP with: "verify needs a task to take its acceptance criteria from. [USAGE]" and
    "Fix: run /sparkle:verify <slug>."
```

## Find the command a user would run

The command comes from the first of these that has one:

1. The task's own `### Invocation Method` in its `## Specification` (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/tasks/<slug>.md`). It names how a user starts this work, and the spec writer and the person approving the spec have both read it, so it is the most specific source and is right even when the profile predates the work.
2. `.sparkle/profile.md` § Commands → `### Run`.

| What is there | Do this |
|---|---|
| A command in either place | Use the first one found. Print which source it came from. |
| Neither | Discover one, in this order, and **say what you found before you run it**: `package.json` (`bin`, then `scripts.start`), `pyproject.toml` (`[project.scripts]`), a `Makefile` `run` or `start` target, the project's main file. Print: `Verify found "<command>" (not recorded in profile.md ### Run).` |
| Nothing found | **STOP** with the block below. Do not write a report. |

```
Verify found no command to run <project> the way a user would. [VERIFY BLOCKED]
Fix: record the command a user types (and anything it needs running first) in .sparkle/profile.md under "## Commands" → "### Run", then run /sparkle:verify <slug> again.
```

Run the command from `working_directory`.

## Choose what to exercise

Read the task's `## Specification` acceptance criteria (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/tasks/<slug>.md`).
Keep the criteria a user could see from outside: output, exit code, a response, a file
written. Leave out internal ones (a function's return value that no command surfaces). Say how many you
kept and how many you left out, and why.

If none can be seen from outside, the change has no user-visible edge to run. Write the
report with `Result: PASS`, `Criteria exercised: 0`, and the reason in the Summary, so the
run is on record and a reader can disagree with it.

## Run each one

For each kept criterion, turn its Given/When into a concrete invocation, run it, and note:
the exact command (or request), the exit code, and the output that bears on the Then.

- **A command that exits:** run it once, with stdout, stderr and the exit code written apart in that one call, so a second run (plain, then `2>/dev/null`) is never needed:
  ```bash
  out=$(mktemp); err=$(mktemp)
  <command> >"$out" 2>"$err"; echo "exit=$?"
  echo '--- stdout'; cat "$out"; echo '--- stderr'; cat "$err"
  ```
  Do this once per bad-input case too. One run answers both questions: what the user sees, and
  whether the error went to stderr.
- **A server or long-running process:** start it in the background and capture its PID, wait
  for it to answer (a readiness poll, never a bare `sleep`), send the request, then
  kill that PID. Follow `${CLAUDE_PLUGIN_ROOT}/context/process-management.md`.
- **A library with no executable:** run the example or smoke command recorded under
  `### Running`. A library with none recorded is the "nothing found" case of § Find the command a user would run.
- **Needs credentials or data it does not have:** record the criterion as `not run` with the
  reason. Do not invent fixtures.

## Backend latency

Latency's cadence is `verify`: build wrote its evidence line `pending`, and this run reads it. The
project's own latency command (`.sparkle/profile.md` § Commands § Latency) starts
its own service, sends its requests and stops it, so first stop any server § Run each one left running
(by its PID), then run, from `working_directory`:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/latency-apdex.sh --verify --task .sparkle/tasks/<slug>.md .
```

The script decides for itself whether the task is API work, from the files the task changed since
it branched; its first line, `surface: api|ui|api, ui|none`, says what it found. A task with no API
surface prints `skipped` and runs nothing. It is not a finding and does not change the result.
Keep the lines it printed for the report's Summary. It keeps a record
(`<git dir>/sparkle-reports/<slug>/latency.txt`) that the capture's `quality-evidence.sh --verify`
reads. Run it whether or not latency is on: with latency off it says so and stops.

## Judge the results

Compare each result with the criterion's Then.

| Observed | Severity (`taxonomy://FINDING_SEVERITY`) |
|---|---|
| Does not match the Then, crashes, hangs, or exits non-zero where the criterion expects success | **Blocker** |
| Matches, but with errors on stderr, a deprecation warning, or a slow response the criterion names | **Major** |
| Matches, with rough wording or formatting | **Minor** |

Set `confidence: low` when you could not tell whether a difference was the bug or the setup,
and cap that finding at Major. A criterion marked `not run` is listed, not judged.

Result: `FAIL` if any Blocker; `PASS_WITH_MAJOR_FINDINGS` if Majors only; otherwise `PASS`.

## Write the report

Use `${CLAUDE_PLUGIN_ROOT}/templates/e2e-report-template.md`, at the same path the browser
run uses: `.sparkle/e2e/e2e-<slug>.md`. That path is what `/sparkle:close` looks for, so one
check covers both modes. Fill the header like this:

- `Mode`: `entry-point`
- `Journey`: `n/a`; `Sections Run`: `n/a`; `Accessibility target`: `n/a` (no browser, no axe)
- `Environment`: the command from § Find the command a user would run
- `Counts` and `Result`: from § Judge the results

In Findings, put the command and output where the template has Step(s) and What happened.
Add a `Criteria exercised: N of M (not run: K)` line under Counts.

## Commit and report

Commit the report on the task's branch the way `e2e.md § Git Commit E2E Artifacts` does (the same worktree rule;
no artifacts directory exists in this mode). Suggested message:

```
verify: <slug> — <PASS | PASS_WITH_MAJOR_FINDINGS | FAIL>

Blocker=N Major=N Minor=N
Criteria exercised: N of M
```

Do NOT push. Unless the result is `FAIL`, load `${CLAUDE_PLUGIN_ROOT}/context/verify/capture.md`
and write the capture. Then print the result, the counts, the report path and the next step:
`FAIL` → `/sparkle:build <slug>` with the report path; otherwise `/sparkle:close <slug>`.
