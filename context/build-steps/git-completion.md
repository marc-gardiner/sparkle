### The phase commit

**Purpose**: Commit phase changes to the **active task branch** (`<type>/<slug>`). No phase branches or PRs - one commit per phase — the PR to `pr_target` is opened by `/sparkle:close`, not by the build.

#### Commit the phase's changes

**In the worktree, with `git -C` (your shell does not stay in the worktree; `commands/build.md` § The worktree):**

1. **Stage all changes:**
   ```bash
   git -C [worktree_path] add -A
   ```

   `.claude-logs/` (the verifier agent's saved command output) is gitignored and needs no action:
   `add -A` skips it, so leave it alone. A project that predates this line shows it as untracked;
   run `/sparkle:doctor` (its `gitignore-entries` check) for the one-line fix.

   Then run the affected tests once more, with the affected-test command the verifier's test run
   used, on its own (no pipe, `;` or `||` after it). The Sparkle-files update and the adversarial verifier can change files after the verifier's run,
   and `tests-proven` (below) needs the last run to have passed on the code being committed.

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

4. **Push to task branch:**
   ```bash
   git -C [worktree_path] push origin [task_branch]
   ```

**Note**: All phases commit directly to the task branch. No phase branches or phase PRs are created. The single PR to `pr_target` is opened (or extended) by `/sparkle:close` after all phases are complete.

#### The commit guard (REQUIRED — the artifact-integrity check)

After the phase commit, the integrity check is a **script, not a judgment**: you do not
decide pass or fail, you run the script and obey its exit code.

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh <worktreePath> HEAD [--expect <file>]
```

Filename-only git checks (no content reads); it prints the offending files and
**exits 0 = PASS, 1 = FAIL, 2 = usage error**:
- **`clean-tree`** — `git status --porcelain` is empty (else files were written outside the
  committed worktree).
- **`workers-dispatched`** — `hooks/dispatch-record.sh` logs every worker dispatch that ran;
  the guard requires a record for the TDD, verifier, standards and adversarial-verifier agents
  on this item, logged since the commit this phase is built on: a dispatch from an earlier phase
  does not count. Doing one of those steps yourself instead of dispatching the agent fails here,
  whatever the task file says. Dispatch the worker.
- **`reported-present`** — write the files the workers reported for this phase to a temp file
  (newline-separated) and pass `--expect <file>`; each must appear in the commit.
- **`tests-proven`** — the hook records every test run you start with Bash (pass or fail, and the
  code it ran on); you need not read it. Where the task keeps `tests-first`, this phase needs a failing run before a
  passing one (RED, then GREEN), and the last run before the commit must have passed on exactly
  the code the commit holds (`.sparkle/` aside). A run piped into another command is not recorded.

**The guard also runs before the commit.** `hooks/task-commit-guard.sh` runs it on every
`git commit` of code to a task branch, on the commit about to be made, and blocks the commit when
it fails ([hooks: exit code 2](https://code.claude.com/docs/en/hooks#exit-code-2-behavior-per-event)).
A blocked commit was never made: fix what the guard names and commit again, without `--amend`.
You still run the guard after the commit, as below: it adds `reported-present`, and its exit code is what the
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
  second commit. `workers-dispatched` counts dispatches from the commit the phase is built on, so a second commit
  would move the phase's start past its own workers and fail it.
- **exit 0 (PASS)** — push.
- **exit 2** — fix the invocation and re-run. Anything the guard cannot use is an error, never
  a weakened run: a bad worktree or ref, a third positional argument, `--expect` with no path,
  a flag where its path should be, or an `--expect` manifest that is not at the path given. If
  you get `--expect file not found`, `reported-present` did **not** run — write the manifest and re-run.

**Never override or second-guess the exit code** — the script is the gate.

#### Determine the next action

**Check if more phases remain:**

Read the Implementation Roadmap in `.sparkle/tasks/<slug>.md` (task-branch checkout — just committed):
- Count total phases
- Count completed phases (including the one just finished)
- Identify if there are unchecked `[ ]` phases remaining

**CASE A: More Phases Remaining (Multi-Phase Task)**

Output:
```
<slug> · build phase [N/TOTAL] done

Phase: [N/TOTAL] - [PHASE NAME]
Task Branch: [task_branch]
Commit: [commit id] "Phase [N]: [phase name]" ([pushed | not pushed])
Phases done: [N/TOTAL]

Next likely: /sparkle:build <slug>   (in a fresh session: earlier steps' context adds cost)
```

**Then go to the phase gate** (`commands/build.md` § The phase gate): it shows the Trust Ledger block and what is left for the human to judge, and asks the human to approve the phase. Never start the next phase in this run. The final display ends with the `Next likely: /sparkle:build <slug>` breadcrumb.

**CASE B: All Phases Complete (or Single-Phase Task)**

Nothing extra to record: every phase in `## Implementation Roadmap` is ticked, and
that is what tells every later command the build is done (`scripts/phase-approval-check.sh
--all-built` at the reflect gate; the plan view's step column).

Output:
```
<slug> · build done

Task Branch: [task_branch]
Commit: [commit id] ([pushed | not pushed])
Phases done: [N/N]

Next likely: /sparkle:verify <slug>   (in a fresh session: earlier steps' context adds cost)
```

**Then go to the phase gate** (`commands/build.md` § The phase gate) for this last phase. Do not run `/sparkle:verify` yourself. The final display ends with the `Next likely: /sparkle:verify <slug>` breadcrumb.