### The adversarial check: spawn the adversarial verifier

Adversarial verification. Runs after the standards check is clean, on the final
phase code.

> The *"are the tests any good?"* step,
> and the home of the per-phase mutation check (an independent grader, not the agent that
> wrote the code). Its output is **evidence**, not an opinion.

**Purpose**: Attack the finished phase. Mutation-test the diff; write edge-case tests
that must prove they catch something. Report what the tests fail to catch.

**Resolve the techniques first.** Which attacks run is a fact about the diff and the task
file, not the agent's call (`scripts/adversarial-techniques.sh` says which attack runs and why), so you run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/adversarial-techniques.sh [WORKTREE_PATH] <base> \
  [WORKTREE_PATH]/.sparkle/tasks/<slug>.md
```

It prints a `TECHNIQUES:` line and one `why:` line per technique, fired or not. `mutation`
and `edge-case` always run; `fault-injection` runs when a changed production line (not a
test, not prose) carries an error-handling keyword; `contract` runs when the task crosses a
service boundary (a changed client, adapter, gateway or interface schema file, or a task
file that flags `REST API: Yes` or names one); `characterization` runs when the task file's
Work Item Type is `Technology`, a value no task file carries yet, so it never fires today. It reads
committed, uncommitted and untracked changes since `<base>`. Paste its output into the prompt below as it is. Exit 2
is a usage error; fix the invocation.

**Task tool call** (wait for its completion notification — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-adversarial-verifier-agent"  # methodology = system prompt (cached)
- description: "OH · Adversarial verify <slug> phase [N]"
- prompt: [variable task context only — see template below]
```

**Agent Prompt Template:**
```
You are the Adversarial Verifier attacking a finished build phase.

## Your Task
Attack: [PHASE NAME] (phase [N] of [TOTAL])

## Working Directory
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]
slug: <slug>

## Phase diff
Base ref: [the commit this phase started from — diff with `git diff <base>...HEAD`]

## Techniques
[the output of scripts/adversarial-techniques.sh, as it is]

## Test commands
Full: [test command from profile.md § Commands § Test]
Single test: [how to run one test in this project]

## Acceptance criteria (a task that keeps spec)
[paste the phase's `MUST` criteria]

## Deliberately NOT Tested (from the TDD Agent)
[paste the TDD Agent's block, or "none reported"]

[SYSTEM PATTERNS block here — do NOT re-read profile.md]
```

**GATE LOGIC (you own the decision, the agent only reports):**

1. **`verdict: DEFECT_FOUND`** (a candidate test failed against unmodified production
   code — a real bug) → route the `defects` list into the standards fix loop, exactly
   like a standards Blocker finding. Name the defect class in the dispatch (for example "a name
   check that accepts an empty or `.` value"), not only the instance the test showed, and ask for
   the fix to cover the class: a fix for one instance gets its next sibling found by the next
   adversarial run, one more fix loop later. The TDD Agent's fix runs at the task's `model` and
   `effort`, with a fresh Rules block (`scripts/agent-rules-select.sh --inject`, as the tests-first step), under
   `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md`; its records are gated by
   `scripts/investigation-guard.sh`. After the fix, the standards check re-runs, then this step.
2. **`verdict: CLEAN`** (including with survivors) → **do not block**. Survivors and a
   weak mutation score are recorded, not fixed. Equivalent mutants make a zero-survivor
   gate unshippable, and the first false block is the day the mechanism is switched off
   (same reasoning as `commands/close.md` § Futures Ledger). Proceed to updating Sparkle's files.

**BOUND CHECK (the agent's kept tests must earn their place):**

After the agent returns, run the guard over its log:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/adversarial-guard.sh \
  [WORKTREE_PATH]/.sparkle/.test-logs/adversarial-<phase-slug>.md
```

**You run this, not the agent** — same placement and doctrine as `commit-guard.sh` and
`investigation-guard.sh`. Exit 0 proceeds. Exit 1 means a test the agent marked *kept*
has no recorded clean-pass / variant-fail proof: re-dispatch once with the guard output
in the prompt (the agent either proves the test or discards it), then escalate. Exit 2
is a usage error — fix the invocation. There is no override flag.

**Record for the trust ledger.** Note for the phase's `## Trust Ledger` block (when you update Sparkle's files):

```
adversarial:
  techniques_resolved: "<the script's why: lines, joined with '; '>"
  techniques_run: [<the agent's techniques_run line>]
  mutation: "<killed>/<total> killed on phase diff"   # or "n/a — <reason>"
  characterization: "<the agent's characterization line>"   # only when it ran
  survivors: [<file:line> — <what no test asserts>]    # [] if none
  adversarial_tests_kept: <N>
  adversarial_tests_discarded: <N>
  defects_found: <N>
  guard: pass   # scripts/adversarial-guard.sh exited 0 above; the test-effectiveness evidence line reads it
```
