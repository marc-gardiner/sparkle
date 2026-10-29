### Step 8b: Spawn Adversarial Verifier

Graph position: `build.adversarial-run` → `build.adversarial-gate` —
`docs/workflow-graph-design.md` §9d. Runs after Step 8a's standards gate is clean, on
the final phase code.

> ROADMAP.md Phase 61 — the *"are the tests any good?"* half of the old code reviewer,
> and the home for Phase 25's mutation check (an independent grader, not the agent that
> wrote the code). Its output is **evidence**, not an opinion.

**Purpose**: Attack the finished phase. Mutation-test the diff; write edge-case tests
that must prove they catch something. Report what the tests fail to catch.

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-adversarial-verifier-agent"  # methodology = system prompt (cached)
- run_in_background: false      # blocks; the structured verdict returns as the tool result
- description: "Adversarial verify <slug> phase [N]"
- prompt: [variable task context only — see template below]
```

**Agent Prompt Template:**
```
You are the Adversarial Verifier attacking a finished build phase.

## Your Task
Attack: [PHASE NAME] (phase [N] of [TOTAL])

## Working Directory
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]

## Phase diff
Base ref: [the commit this phase started from — diff with `git diff <base>...HEAD`]

## Test commands
Full: [test command from standards.md § Test Execution Strategy]
Single test: [how to run one test in this project]

## Acceptance criteria (route full)
[paste the phase's MUST criteria]

## Deliberately NOT Tested (from the TDD Agent)
[paste the TDD Agent's block, or "none reported"]

[SYSTEM PATTERNS block here — do NOT re-read standards.md]
```

**GATE LOGIC (`build.adversarial-gate` — you own the decision, the agent only reports):**

1. **`verdict: DEFECT_FOUND`** (a candidate test failed against unmodified production
   code — a real bug) → route the `defects` list into `build.review-fix-each`, exactly
   like a Step 8a Blocker finding. The TDD Agent's fix runs under
   `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md`; its records are gated by
   `scripts/investigation-guard.sh`. After the fix, Step 8a re-runs, then this step.
2. **`verdict: CLEAN`** (including with survivors) → **do not block**. Survivors and a
   weak mutation score are recorded, not fixed. Equivalent mutants make a zero-survivor
   gate unshippable, and the first false block is the day the mechanism is switched off
   (same reasoning as `commands/ship.md` § Futures Ledger). Proceed to Step 9.

**BOUND CHECK (the agent's kept tests must earn their place — ROADMAP.md Phase 61):**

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

**Record for the trust ledger.** Note for the phase's `## Trust Ledger` block (Step 10):

```
adversarial:
  mutation: "<killed>/<total> killed on phase diff"   # or "n/a — <reason>"
  survivors: [<file:line> — <what no test asserts>]    # [] if none
  adversarial_tests_kept: <N>
  adversarial_tests_discarded: <N>
  defects_found: <N>
```
