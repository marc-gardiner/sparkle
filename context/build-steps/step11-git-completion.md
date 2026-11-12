### Step 11: Phase Git Completion

**Purpose**: Commit phase changes to the **active feature branch** (`<type>/<slug>`). No phase branches or PRs - one commit per phase (invariant 5) — the PR to `pr_target` is opened by `/sparkle:close`, not by the build.

#### Step 11.1: Commit Phase Changes

**In the worktree, with `git -C` (your shell does not stay in the worktree; `commands/build.md` Step 0.5):**

1. **Stage all changes:**
   ```bash
   git -C [worktree_path] add -A
   ```

   Then run the affected tests once more, with Step 7.0's command on its own (no pipe, `;` or
   `||` after it). Step 10 and the adversarial verifier can change files after Step 7's run,
   and C10 (below) needs the last run to have passed on the code being committed.

2. **Create commit with phase-labeled message:**
   ```bash
   git -C [worktree_path] commit -m "$(cat <<'EOF'
   Phase [N]: [Phase Name]

   ## Changes
   - [Key change 1]
   - [Key change 2]
   - [Key change 3]

   ## Test Results
   - Tests: [count] passing
   - Affected tests: [count] run, [F] fixes
   - Standards: [status]
   - Adversarial: mutation [K]/[M] killed, [S] survivor(s) logged

   Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
   EOF
   )"
   ```

   Fill `<executing model name>` with whichever model is actually running this
   session (e.g. `Claude Sonnet 5`) — never hardcode a specific model name here,
   since this template outlives any one model generation.

3. **Run the commit guard** (below) on the commit. Push only once it exits 0.

4. **Push to feature branch:**
   ```bash
   git -C [worktree_path] push origin [feature_branch]
   ```

**Note**: All phases commit directly to the feature branch. No phase branches or phase PRs are created. The single PR to `pr_target` is opened (or extended) by `/sparkle:close` after all phases are complete.

#### The commit guard (REQUIRED — the artifact-integrity check)

After the phase commit, the integrity check is a **script, not a judgment**: you do not
decide pass or fail, you run the script and obey its exit code.

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh <worktreePath> HEAD [--expect <file>]
```

Filename-only git checks (no content reads); it prints the offending files and
**exits 0 = PASS, 1 = FAIL, 2 = usage error**:
- **C1 clean-tree** — `git status --porcelain` is empty (else files were written outside the
  committed worktree).
- **C6 workers-dispatched** — `hooks/dispatch-record.sh` logs every worker dispatch that ran;
  the guard requires a record for the TDD, verifier, standards and adversarial-verifier agents
  on this item, logged since the commit this phase is built on: a dispatch from an earlier phase
  does not count. Doing one of those steps yourself instead of dispatching the agent fails here,
  whatever the task file says. Dispatch the worker.
- **C3 reported-present** — write the files the workers reported for this phase to a temp file
  (newline-separated) and pass `--expect <file>`; each must appear in the commit.
- **C10 tests-proven** — `hooks/test-run-record.sh` records every test run's pass or fail and the
  code it ran on. Where the task keeps `tests-first`, this phase needs a failing run before a
  passing one (RED, then GREEN), and the last run before the commit must have passed on exactly
  the code the commit holds (`.sparkle/` aside). A run piped into another command is not recorded.

**The guard also runs before the commit.** `hooks/task-commit-guard.sh` runs it on every
`git commit` of code to a task branch, on the commit about to be made, and blocks the commit when
it fails ([hooks: exit code 2](https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event)).
A blocked commit was never made: fix what the guard names and commit again, without `--amend`.
You still run the guard after the commit, as below: it adds C3, and its exit code is what the
Trust Ledger records.

**Note (2026-08-08, Marc):** the guard does not check that production code has a paired test,
and never classifies files by type. That is a deliberate trust decision, not a gap — see the
TDD mandate and `docs/quality-engineering-strategy.md`. Test coverage is held by the TDD agent
and the human's review, not by this script.

Act on the **exit code** mechanically:
- **exit 1 (FAIL)** — run the Recovery Ladder (`commands/build.md`) against the printed files,
  then **re-run the script**. Do not ship the phase until it exits 0 or the ladder reaches the
  human. **Record the FAIL and the recovery taken** (which check, which files, which rung) in
  the task file's `## Guard & Recovery Log`, committed with the phase. **Every repair amends the
  phase commit** (`git -C <worktreePath> commit --amend --no-edit` after staging); never add a
  second commit. C6 counts dispatches from the commit the phase is built on, so a second commit
  would move the phase's start past its own workers and fail it.
- **exit 0 (PASS)** — push.
- **exit 2** — fix the invocation and re-run. Anything the guard cannot use is an error, never
  a weakened run: a bad worktree or ref, a third positional argument, `--expect` with no path,
  a flag where its path should be, or an `--expect` manifest that is not at the path given. If
  you get `--expect file not found`, C3 did **not** run — write the manifest and re-run.

**Never override or second-guess the exit code** — the script is the gate.

#### Step 11.2: Determine Next Action

**Check if more phases remain:**

Read the Implementation Roadmap in `.sparkle/tasks/<slug>.md` (feature-branch checkout — just committed):
- Count total phases
- Count completed phases (including the one just finished)
- Identify if there are unchecked `[ ]` phases remaining

**CASE A: More Phases Remaining (Multi-Phase Task)**

Output:
```
PHASE COMPLETE - BUILD PAUSED

Phase: [N/TOTAL] - [PHASE NAME]
Status: COMPLETE

Affected Tests: [N] PASS, [F] fixes
Integration Verification: PASS
Standards Check: [PASS / PASS WITH NOTES]
Adversarial Verification: [CLEAN] — mutation [K]/[M] killed, [N] edge-case tests added, [S] survivor(s) logged
Trust Ledger: this phase's block written

Git Status:
  Feature Branch: [feature_branch]
  Commit: "Phase [N]: [phase name]"

Implementation Progress: [N/TOTAL] phases complete
Next Phase: Phase [N+1]: [next phase name]

READY FOR NEXT PHASE — review the commit, then run /sparkle:build for next phase

Next likely: /sparkle:build <slug>
```

**Then go to the phase gate** (`commands/build.md` Step 12): it shows this result with the Trust Ledger block and asks the human to approve the phase. Never start the next phase in this run. The final display ends with the `Next likely: /sparkle:build <slug>` breadcrumb.

**CASE B: All Phases Complete (or Single-Phase Task)**

Nothing extra to record: every phase in `## Implementation Roadmap` is ticked, and
that is what tells every later command the build is done (`scripts/phase-approval-check.sh
--all-built` at the reflect gate; the plan view's step column).

Output:
```
ALL IMPLEMENTATION PHASES COMPLETE

Final Phase: Phase [N/N] - [PHASE NAME]
Status: COMPLETE

Implementation Progress: [N/N] phases complete
Total Tests: [count] passing
Total Files: [count] created/modified

Git Status:
  Feature Branch: [feature_branch]
  All phase commits on feature branch

Next Steps:
  1. Run /sparkle:verify to run it the way a user would (/sparkle:reflect is an optional deeper look)
  2. Then run /sparkle:close to open the PR to pr_target

Next likely: /sparkle:verify <slug>
```

**Then go to the phase gate** (`commands/build.md` Step 12) for this last phase. Do not run `/sparkle:verify` yourself. The final display ends with the `Next likely: /sparkle:verify <slug>` breadcrumb.