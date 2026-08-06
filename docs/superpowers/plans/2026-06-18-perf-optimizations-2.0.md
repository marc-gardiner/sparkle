# Sparkle 2.0 Performance Optimizations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement 10 of 11 performance recommendations (P0-1, P0-2, P0-3, P0-4, P1-1, P1-2, P1-4, P2-1, P2-2, P2-3 — P1-3 excluded) from `docs/performance-optimization-2.0.md` as markdown/instruction changes to Sparkle's command-driven architecture.

**Architecture:** Extract three cross-cutting conventions into new `context/` files first, then fold every P-tag into its target files in a single pass per file (avoids re-editing high-overlap files). Two new consolidated agents replace five existing ones (flatten the test tree + fuse TDD). No runtime code — this is a markdown instruction plugin.

**Tech Stack:** Markdown command/agent/context files; `${CLAUDE_PLUGIN_ROOT}/...` path references; git for commits.

## Global Constraints

- **No protected-branch commits; clean-tree gate stays** — every fast path and cached-discovery path re-validates the live branch tip before any write. (verbatim invariants 5/7/8, `discovery.md`)
- **TDD-with-traceability is preserved** — RED must precede GREEN; the fused TDD agent must confirm tests fail before implementing, and self-report it.
- **Crash recovery preserved** — task-file Execution State + `memory-bank/.test-logs/` full-output tee remain; any collapsed agent must still reconstruct an interrupted build.
- **Do not regress "what's already right"** — progressive per-step context loading, Haiku hot-path routing, conflict-free parallel task files, non-overlapping batch parallelism.
- **Path discipline** — all cross-file references use `${CLAUDE_PLUGIN_ROOT}/context/...` or `${CLAUDE_PLUGIN_ROOT}/agents/...`; never bare relative paths in command/agent files.
- **"Test" in this plan = verification** — since there is no runtime, each task's verification step is a grep-based reference-integrity / invariant-presence check, not a unit test.
- Each commit message names the P-tag(s) it implements and ends with the `Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>` trailer.

---

## File Structure

**New files:**
- `context/cacheable-prompt-layout.md` — P0-3 dispatch-ordering convention.
- `context/affected-test-selection.md` — P0-1 impacted-test selection convention.
- `agents/build-batch-test-agent.md` — P0-2 merged run+fix batch agent (replaces orchestrator/runner/fixer).
- `agents/build-tdd-agent.md` — P1-1 fused test-writer+coding agent.

**Modified:** `context/discovery.md`, `context/model-selection-strategy.md`, `commands/build.md`, `commands/task.md`, `context/build-steps/step3-test-writer.md` → renamed `step3-tdd.md`, `step4-coding-agent.md` (removed), `step6-test-execution.md`, `step7-integration-verification.md`, `step8-code-review.md`, `step9-documentation.md`, `context/levels/level1-implementation.md`, `CLAUDE.md`, `README.md`.

**Removed:** `agents/build-test-orchestrator-agent.md`, `agents/build-test-runner-agent.md`, `agents/build-test-fixer-agent.md`, `agents/build-test-writer-agent.md`, `agents/build-coding-agent.md`.

---

## Workstream 1 — Shared convention files

### Task 1: Cache-friendly prompt-layout convention (P0-3)

**Files:**
- Create: `context/cacheable-prompt-layout.md`
- Modify: `context/model-selection-strategy.md` (add a reference section)

**Interfaces:**
- Produces: the file path `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md` and the ordering rule **[stable methodology + tool defs] → [variable task/discovery data LAST]**, referenced by Tasks 4, 6, 7, 9, 10, 11.

- [ ] **Step 1: Create the convention file**

Write `context/cacheable-prompt-layout.md`:

```markdown
# Cacheable Prompt Layout (dispatch convention)

Every sub-agent dispatch prompt MUST be ordered so the byte-stable prefix can be
cached and the varying data never invalidates it. Basis: P0-3 in
`docs/performance-optimization-2.0.md` ([C1] arXiv:2601.06007, [C2] prompt-caching).

## The rule

Order every dispatch prompt as:

1. **STABLE PREFIX (cacheable, byte-identical per agent type):**
   - Role line + methodology pointer (`Read your methodology from ${CLAUDE_PLUGIN_ROOT}/agents/<agent>.md`)
   - Tool/output-format definitions
   - Any NAMING CONVENTIONS block that is constant for the run
2. **VARIABLE SUFFIX (never cached, always LAST):**
   - The task/phase specifics, the minimal discovery projection (see
     `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Minimal Projection),
     file lists, iteration number, prior-fix summaries.

Never interleave variable data into the stable prefix.

## Why ordering, not just "turn caching on"

The unconditional "13–31% faster TTFT" claim was **refuted** in verification:
naive full-context caching can *regress* TTFT (−8.8% on GPT-4o) because dynamic
tool results trigger cache writes that offset read savings. The 41–80% cost win
and any TTFT benefit materialize **only** when the dynamic content is last and
the prefix is byte-stable. Layout matters more than the toggle.

## Applies to

Every dispatch template in `commands/build.md`, `commands/c4.md`,
`commands/uat.md`, and every `agents/*.md` prompt. When editing a dispatch
prompt, structure it stable-first, variable-last, and keep the prefix identical
across invocations of the same agent type.
```

- [ ] **Step 2: Reference it from model-selection-strategy.md**

In `context/model-selection-strategy.md`, under `## Implementation Guidelines` → `### Command Files`, after the Task-tool code block (line ~146), insert:

```markdown
### Cacheable Prompt Layout (MANDATORY)

Structure every dispatch prompt stable-prefix-first, variable-data-last, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`. The methodology
pointer and tool/output definitions form the byte-stable cacheable prefix; the
task specifics and the minimal discovery projection go LAST. Naive caching
without this ordering can *regress* TTFT (P0-3).
```

- [ ] **Step 3: Verify**

Run: `grep -rl "cacheable-prompt-layout.md" context/ && test -f context/cacheable-prompt-layout.md && echo OK`
Expected: prints `context/model-selection-strategy.md` and `OK`.

- [ ] **Step 4: Commit**

```bash
git add context/cacheable-prompt-layout.md context/model-selection-strategy.md
git commit -m "feat(2.0): cache-friendly prompt-layout convention (P0-3)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 2: Affected-test-selection convention (P0-1)

**Files:**
- Create: `context/affected-test-selection.md`

**Interfaces:**
- Produces: `${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md` + the rule "inner loop = impacted tests only; full suite at phase boundary / pre-archive," referenced by Tasks 6, 7, 12.

- [ ] **Step 1: Create the convention file**

Write `context/affected-test-selection.md`:

```markdown
# Affected-Test Selection (inner-loop convention)

In the build inner loop, run ONLY the tests a change impacts — do not re-run the
full suite on every iteration. Basis: P0-1 in `docs/performance-optimization-2.0.md`
([T1] arXiv:2509.10279 — 15% of tests catch >95% of failures, 5.9× test / 5.6× CI;
[T2] pytest-testmon).

## Detect the stack, pick the selector

| Stack | Affected-only command |
|-------|------------------------|
| Python (pytest) | `pytest --testmon` (pytest-testmon) |
| Jest | `jest --onlyChanged` (or `--findRelatedTests <files>`) |
| Vitest | `vitest related <files>` / `--changed` |
| Bazel | `bazel test` with target selection from changed files |
| Gradle | Gradle test task with `--tests` for impacted classes |
| Go | `go test` on impacted packages (dirs of changed files) |
| Other | fall back to the project's documented test command |

If the stack is unknown or no selector is available, fall back to the full suite
and log `note: affected-test selection unavailable, running full suite`.

## Safety net (REQUIRED)

Affected-test selection is a fast-path optimizer, NOT a correctness guarantee
(known false-negative edge cases). Therefore:

- **Inner loop (per fix iteration):** affected tests only.
- **Phase boundary (before Step 7 passes / before `/sparkle:archive`):** run the
  FULL suite once to catch what selection missed.

Document which mode ran in the task file's Execution State.
```

- [ ] **Step 2: Verify**

Run: `test -f context/affected-test-selection.md && grep -q "full suite" context/affected-test-selection.md && echo OK`
Expected: `OK`.

- [ ] **Step 3: Commit**

```bash
git add context/affected-test-selection.md
git commit -m "feat(2.0): affected-test-selection convention (P0-1)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 3: Discovery — minimal projection + cached/async (P0-4, P2-3)

**Files:**
- Modify: `context/discovery.md`

**Interfaces:**
- Produces: `discovery.md § Minimal Projection` (per-agent field subsets) and `§ Async / Cached Discovery` (TTL cache + branch-tip re-validation), referenced by Tasks 4, 6, 7, 9, 10, 11, 12, 13.

- [ ] **Step 1: Add the Minimal Projection section**

In `context/discovery.md`, after the `## Truth Source per Question` table (before `## Fetch Policy`), insert:

```markdown
## Minimal Projection (per-agent field subset) — P0-4

Do NOT ship the full discovery blob to every sub-agent. Pass each agent only the
fields it uses, placed LAST in the dispatch prompt (after the cacheable prefix —
see `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`).

| Agent | Needs |
|-------|-------|
| Git Setup | `worktree_root`, `metadata_branch`, worktree map, target branch |
| TDD agent / Coding | `worktree_path`, active branch |
| Batch test agent | `worktree_path`, active branch |
| Code Reviewer | `worktree_path`, active branch |
| Documentation | `worktree_path`, active branch, `metadata_branch` |

The in-flight team index and stale[] list are orchestrator-only — never project
them into coding/test/review/doc agents. Projecting fewer fields also keeps the
cacheable prefix stable across dispatches.
```

- [ ] **Step 2: Add the Async / Cached Discovery section**

In `context/discovery.md`, replace the `## Fetch Policy` "Mutating commands" bullet's `~500ms tax, mandatory in v2.` clause by appending a cached-window option, and add a new section after `## Fetch Policy`:

```markdown
## Async / Cached Discovery with Freshness Window — P2-3

Mutating commands may serve discovery from a short-TTL cache instead of paying a
synchronous fetch every invocation.

- Cache the discovery blob in `memory-bank/.local/feature-index.json` with
  `generated_at`.
- **Default:** if the cache is younger than the freshness window (TTL = 90s),
  use it without fetching; otherwise fetch and refresh.
- `--fresh` forces a fetch regardless of TTL. `--offline` uses cache/local refs
  only with the `WARNING: cached refs only` banner.
- **HARD GUARD (non-negotiable):** before ANY write (branch checkout, commit,
  push, PR), re-validate the LIVE branch tip with a targeted
  `git ls-remote origin <branch>` / `git rev-parse`. A stale cache must NEVER
  route a write to the wrong branch. The TTL governs only the read-side index;
  it never authorizes a write against unverified state.

This is advisory cache only (`.local/` is gitignored, never a truth source).
```

- [ ] **Step 3: Verify**

Run: `grep -q "Minimal Projection" context/discovery.md && grep -q "re-validate the LIVE branch tip" context/discovery.md && echo OK`
Expected: `OK`.

- [ ] **Step 4: Commit**

```bash
git add context/discovery.md
git commit -m "feat(2.0): minimal discovery projection + cached/async discovery (P0-4, P2-3)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Workstream 2 — Build pipeline collapse & overlap

### Task 4: Fused TDD agent (P1-1)

**Files:**
- Create: `agents/build-tdd-agent.md` (fold in content from `agents/build-test-writer-agent.md` + `agents/build-coding-agent.md`)
- Create: `context/build-steps/step3-tdd.md` (replaces `step3-test-writer.md`)
- Remove: `context/build-steps/step4-coding-agent.md`, `agents/build-test-writer-agent.md`, `agents/build-coding-agent.md`
- Remove: `context/build-steps/step3-test-writer.md`

**Interfaces:**
- Consumes: cacheable-prompt-layout (Task 1), minimal projection (Task 3).
- Produces: agent path `${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`, step file `step3-tdd.md`; the build step table key "Step 3 = TDD agent (write tests → confirm RED → implement GREEN)". Consumed by Task 8 (build.md rewiring).

- [ ] **Step 1: Read the two source agent files to preserve their content**

Run: `cat agents/build-test-writer-agent.md agents/build-coding-agent.md`
Expected: full TDD philosophy, test categories, acceptance-criteria testing requirements (writer) + security requirements, code-quality standards, output format (coding). Preserve ALL of: acceptance-criteria "MUST" E2E testing, security-by-design (XSS/SQLi/command-injection), output completion signal.

- [ ] **Step 2: Write the fused agent methodology**

Create `agents/build-tdd-agent.md` merging both, with this structure (fill the body from the two source files read in Step 1 — do not drop any requirement):

```markdown
# Build TDD Agent (fused test-writer + coding)

You write tests FIRST, confirm they fail (RED), then implement to make them pass
(GREEN) — all in one warm context. Replaces the former separate Test Writer and
Coding agents (P1-1, `docs/performance-optimization-2.0.md`).

## TDD gate (MANDATORY, self-reported)

1. **RED:** Write comprehensive tests for the phase (all "MUST" acceptance
   criteria from the user-journey doc as E2E tests; success criteria; happy
   path; edge/error cases; integration points). Group related tests.
2. **Confirm RED:** Run the new tests and CONFIRM they fail (no implementation
   yet). Report the failing run explicitly in output as `RED CONFIRMED: <n> tests
   failing`. You MUST NOT write implementation before this line is true.
3. **GREEN:** Implement minimal code to make the tests pass, secure by design.
4. **Confirm GREEN:** Re-run; report `GREEN: <n>/<n> passing`.

## Test-writing requirements
[Fold in full content from the former build-test-writer-agent.md: TDD philosophy,
test categories, the mandatory acceptance-criteria testing block, quality checklist.]

## Implementation requirements
[Fold in full content from the former build-coding-agent.md: code-quality standards,
MANDATORY security requirements (XSS, SQL injection, command injection prevention),
library usage guidelines.]

## Working directory & paths
All work in [WORKTREE_PATH]; use tool flags (`git -C`, `-chdir=`) not `cd && ...`.

## Output format
- `RED CONFIRMED: ...`, then `GREEN: ...`
- Test files created (+ component & acceptance-criteria mappings)
- Source files created/modified (+ test mappings)
- NEW_TERMS_INTRODUCED block if any (glossary loader)
- Completion signal
```

- [ ] **Step 3: Write the new step file**

Create `context/build-steps/step3-tdd.md` — one orchestrator step that spawns the fused agent. Base the Execution-State update blocks on the former `step3-test-writer.md`, but: single dispatch, `model: "sonnet"`, methodology pointer `${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`, prompt ordered stable-first / variable-last (Task 1), discovery projection = minimal (Task 3). The dispatch prompt instructs the agent to do RED→GREEN and report both. Keep the glossary-loader NAMING CONVENTIONS injection.

- [ ] **Step 4: Remove the superseded files**

```bash
git rm context/build-steps/step3-test-writer.md context/build-steps/step4-coding-agent.md agents/build-test-writer-agent.md agents/build-coding-agent.md
```

- [ ] **Step 5: Verify content preservation + no dangling refs introduced yet**

Run: `grep -q "RED CONFIRMED" agents/build-tdd-agent.md && grep -qi "SQL injection" agents/build-tdd-agent.md && grep -qi "acceptance criteria" agents/build-tdd-agent.md && echo OK`
Expected: `OK` (TDD gate + security + acceptance-criteria all survived the merge).

- [ ] **Step 6: Commit**

```bash
git add agents/build-tdd-agent.md context/build-steps/step3-tdd.md
git commit -m "feat(2.0): fuse test-writer + coding into one TDD agent (P1-1)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 5: Merged batch test agent (P0-2), with masking (P1-4) + pre-gen routing (P2-1) + affected-tests (P0-1)

**Files:**
- Create: `agents/build-batch-test-agent.md` (fold in `build-test-orchestrator/runner/fixer-agent.md`)
- Remove: `agents/build-test-orchestrator-agent.md`, `agents/build-test-runner-agent.md`, `agents/build-test-fixer-agent.md`

**Interfaces:**
- Consumes: affected-test-selection (Task 2), cacheable layout (Task 1), minimal projection (Task 3).
- Produces: `${CLAUDE_PLUGIN_ROOT}/agents/build-batch-test-agent.md` — one agent per batch that runs + fixes in a warm context. Consumed by Task 6 (step6 rewrite).

- [ ] **Step 1: Read the three source agent files**

Run: `cat agents/build-test-orchestrator-agent.md agents/build-test-runner-agent.md agents/build-test-fixer-agent.md`
Expected: orchestration/looping logic, test-run + log-tee behavior, fixer escalation + circular-debugging prevention. Preserve: log-tee to `memory-bank/.test-logs/`, max-5-iterations escalation, fix-summary tracking.

- [ ] **Step 2: Write the merged agent**

Create `agents/build-batch-test-agent.md`:

```markdown
# Build Batch Test Agent (run + fix in one warm context)

You own ONE test batch end-to-end: run its tests and fix failures within a single
context, looping until pass or escalation. Replaces the former 3-deep tree
(Test Orchestrator → Runner → Fixer) (P0-2, `docs/performance-optimization-2.0.md`).

## Loop
1. **Run** the batch's tests using affected-test selection
   (`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`). Tee FULL output
   to `memory-bank/.test-logs/<batch>-iter<N>.log` (crash recovery — never skip).
2. If passing → report SUCCESS and stop.
3. If failing → fix in this same context (you already hold the batch's files).
4. **Observation masking (P1-4):** after each failed iteration, do NOT keep raw
   logs in context. Replace prior raw output with a short extract + a pointer to
   the `.test-logs/` file; keep your reasoning and the running fix-summary. Full
   output stays on disk.
5. Track fix summaries across iterations to prevent circular debugging.
6. Max 5 iterations, then escalate to human with the fix history.

## Model / pre-generation routing (P2-1)
Choose the fix model UP FRONT from observable difficulty, not a blind cascade:
- Small failing diff, few/localized failures, no prior escalation on this task → Sonnet.
- Large diff, many or cross-file failures, OR this task already escalated → start on Opus.
- Unknown difficulty → Sonnet, escalate to Opus after iteration 3 (legacy cascade).

## Working directory & paths
All work in [WORKTREE_PATH]; tool flags not `cd && ...`.

## Output
Per-iteration result (from masked summaries), fix history, final SUCCESS/ESCALATE,
files modified.
```

- [ ] **Step 3: Remove the three superseded agent files**

```bash
git rm agents/build-test-orchestrator-agent.md agents/build-test-runner-agent.md agents/build-test-fixer-agent.md
```

- [ ] **Step 4: Verify**

Run: `grep -q "\.test-logs" agents/build-batch-test-agent.md && grep -qi "observation masking" agents/build-batch-test-agent.md && grep -qi "pre-generation\|UP FRONT" agents/build-batch-test-agent.md && grep -qi "affected-test" agents/build-batch-test-agent.md && echo OK`
Expected: `OK` (log-tee + masking + routing + affected-tests all present).

- [ ] **Step 5: Commit**

```bash
git add agents/build-batch-test-agent.md
git commit -m "feat(2.0): flatten 3-deep test tree into one batch agent w/ masking, pre-gen routing, affected-tests (P0-2, P1-4, P2-1, P0-1)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 6: Rewrite step6 to dispatch the merged batch agent (P0-2, P1-4, P0-1)

**Files:**
- Modify: `context/build-steps/step6-test-execution.md`

**Interfaces:**
- Consumes: `build-batch-test-agent.md` (Task 5), affected-test-selection (Task 2).
- Produces: step6 that spawns one batch agent per batch (no orchestrator/runner/fixer sub-tree). Consumed by Task 8.

- [ ] **Step 1: Replace the "3-Agent Test Architecture" block**

In `step6-test-execution.md`, replace the `**IMPORTANT - 3-Agent Test Architecture:**` block (the ASCII tree + "Model Selection" list + "Test Orchestrator Prompt Template") with a single-agent dispatch:

```markdown
**Batch Test Agent (one per batch, runs AND fixes in a warm context):**

Each batch is handled by ONE `build-batch-test-agent` — no separate orchestrator,
runner, or fixer spawns (P0-2). The agent runs affected tests, fixes failures in
its own context, masks raw output between iterations (P1-4), and escalates by
pre-generation routing (P2-1). Full output is tee'd to `memory-bank/.test-logs/`
for recovery.

Task tool call (per batch, in a single message for parallel groups):
- subagent_type: "general-purpose"
- model: "sonnet"   # the agent self-escalates to Opus per P2-1 routing
- description: "Test batch: [component]"
- prompt: ordered stable-first / variable-last per
  ${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md —
  STABLE: role + "Read ${CLAUDE_PLUGIN_ROOT}/agents/build-batch-test-agent.md";
  VARIABLE (last): batch ID, component, test files, source files, worktree_path,
  active branch (minimal projection per ${CLAUDE_PLUGIN_ROOT}/context/discovery.md).
```

- [ ] **Step 2: Update the Model Selection lines**

Remove the "Test Orchestrator / Test Runner / Test Fixer" model bullets; replace with: `**Batch Test Agent**: Sonnet, self-escalating to Opus on hard failures (P2-1).`

- [ ] **Step 3: Verify no orphaned references remain in step6**

Run: `grep -ic "Test Orchestrator\|Test Runner\|Test Fixer" context/build-steps/step6-test-execution.md`
Expected: `0`.

- [ ] **Step 4: Commit**

```bash
git add context/build-steps/step6-test-execution.md
git commit -m "feat(2.0): step6 dispatches one merged batch agent per batch (P0-2, P1-4, P0-1)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 7: step7 — affected-tests + build∥lint + speculative review/docs (P0-1, P1-2)

**Files:**
- Modify: `context/build-steps/step7-integration-verification.md`
- Modify: `context/build-steps/step8-code-review.md`, `context/build-steps/step9-documentation.md` (speculation hooks)

**Interfaces:**
- Consumes: affected-test-selection (Task 2).
- Produces: step7 with parallel build/lint + a "full suite at phase boundary" rule + a read-only speculation hook for step8/step9.

- [ ] **Step 1: Replace Step 7.1 full-suite re-run with phase-boundary policy (P0-1)**

In `step7-integration-verification.md` Step 7.1, change the unconditional "Run all unit tests" to:

```markdown
#### Step 7.1: Run Tests (affected in-loop, full suite at phase boundary)

Per `${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`:
- During fix iterations: run affected tests only.
- **At this phase boundary (entering Step 7): run the FULL suite ONCE** to catch
  cross-batch regressions and selection false-negatives. This is the single
  authoritative full run — do not also re-run it per batch (batches already ran
  their affected tests in Step 6).
```

- [ ] **Step 2: Make build ∥ lint concurrent (P1-2)**

Replace Step 7.2/7.3 serial ordering with: run **Build verification and Lint verification concurrently** (they are independent; only the test gate precedes them). Update the prose: "Build and Lint are independent — run them in parallel (single message, two Task calls or two concurrent bash invocations); both must pass."

- [ ] **Step 3: Add the speculation hook (P1-2)**

After Step 7.5, add:

```markdown
#### Step 7.6: Speculative read-only review/docs (P1-2)

While remaining batches still fix in Step 6, you MAY speculatively start Code
Review (Step 8) and Documentation (Step 9) on batches that are ALREADY GREEN —
these are read-only. Discard and re-run the speculative result if a later fix
touches a file it covered. NEVER speculate on the write path (do not pre-apply
fixes). Wasted speculation is the only cost.
```

- [ ] **Step 4: Note speculation entry in step8 & step9**

In `step8-code-review.md` and `step9-documentation.md`, add one line near the top: `> May be invoked speculatively on already-green batches (P1-2, read-only). If a covered file changes afterward, this step re-runs.`

- [ ] **Step 5: Verify**

Run: `grep -qi "full suite\|FULL suite" context/build-steps/step7-integration-verification.md && grep -qi "parallel\|concurrent" context/build-steps/step7-integration-verification.md && grep -q "Speculative" context/build-steps/step7-integration-verification.md && grep -qi "speculativ" context/build-steps/step8-code-review.md && echo OK`
Expected: `OK`.

- [ ] **Step 6: Commit**

```bash
git add context/build-steps/step7-integration-verification.md context/build-steps/step8-code-review.md context/build-steps/step9-documentation.md
git commit -m "feat(2.0): affected-tests at phase boundary, build∥lint, speculative read-only review/docs (P0-1, P1-2)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 8: Rewire build.md orchestrator to the new agent topology (P0-2, P1-1, P1-2)

**Files:**
- Modify: `commands/build.md`

**Interfaces:**
- Consumes: step3-tdd (Task 4), merged batch agent (Tasks 5/6), step7 changes (Task 7), discovery cache (Task 3).
- Produces: a build.md whose Architecture Overview, step table, and Parallel/Sequential table match the new topology.

- [ ] **Step 1: Update the Architecture Overview ASCII (lines ~92-119)**

Replace `Step 3: Test Writer Agent (Sonnet)` + `Step 4: Coding Agent (Sonnet)` with a single `Step 3: TDD Agent (Sonnet) — writes tests (RED) → implements (GREEN) in one context`. Remove Step 4. Replace the Step 6 sub-tree (Test Orchestrator → Runner → Fixer) with `Test Batch Agent [Batch N] (Sonnet→Opus) — runs + fixes in a warm context`. Update Step 7 to note build∥lint parallel.

- [ ] **Step 2: Update the "Steps 3-11: Progressive Step Loading" table (lines ~619-629)**

Change the Step 3 row to `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step3-tdd.md | Spawn TDD Agent (RED→GREEN)`. Delete the Step 4 row. Renumber nothing else (keep Step 5-11 keys; the orchestrator now goes Step 3 → Step 5).

- [ ] **Step 3: Update the Glossary Loader injection list**

In the Glossary Loader section, change "test-writer, coding-agent, code-reviewer, documentation" to "tdd-agent, code-reviewer, documentation"; remove the "test-orchestrator, test-runner, test-fixer" exclusion note's stale names and replace with "batch-test-agent and git-setup do not need it".

- [ ] **Step 4: Update the Parallel vs Sequential table (lines ~680-691)**

Replace the `Test Writer` + `Coding Agent` rows with one `TDD Agent | Sequential | RED→GREEN in one context`. Change `Integration Verify (Build)` and `Integration Verify (Lint)` rows from "Sequential" to "Parallel (build ∥ lint, independent)". Update the Code Reviewer/Documentation rows to note "(may run speculatively on green batches — P1-2)".

- [ ] **Step 5: Update the Phase Completion Checklist**

In both checklists, replace the `Test Writer` + `Coding Agent` bullets with `TDD Agent: [N] tests (RED→GREEN), initial implementation`. Replace batch bullets' implied 3-agent wording if present.

- [ ] **Step 6: Point discovery at the cached default (P2-3)**

In the `## Discovery (mandatory)` section, change "synchronous fetch — build is a mutating command" to reference the freshness window: "discovery may serve from the short-TTL cache per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Async / Cached Discovery; `--fresh` forces a fetch. The branch tip is re-validated before any write regardless of cache."

- [ ] **Step 7: Verify build.md has no dangling step/agent references**

Run: `grep -ic "step4-coding-agent\|build-test-writer\|build-coding-agent\|build-test-orchestrator\|build-test-runner\|build-test-fixer\|step3-test-writer" commands/build.md`
Expected: `0`.

- [ ] **Step 8: Commit**

```bash
git add commands/build.md
git commit -m "feat(2.0): rewire build orchestrator to fused TDD + merged batch agent + build∥lint + cached discovery (P0-2, P1-1, P1-2, P2-3)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 9: model-selection-strategy.md — new agent roster + pre-gen routing (P0-2, P1-1, P2-1)

**Files:**
- Modify: `context/model-selection-strategy.md`

**Interfaces:**
- Consumes: new agents (Tasks 4, 5).
- Produces: a Build-phase model table matching the new topology + a pre-generation routing subsection.

- [ ] **Step 1: Replace the "Build Phase Sub-Agents" table (lines ~44-52)**

```markdown
| Sub-Agent | Model | Routing |
|-----------|-------|---------|
| **TDD Agent** (tests+code) | **Sonnet** | Opus if Code Reviewer flags complex refactoring |
| **Batch Test Agent** (run+fix) | **Sonnet** | Pre-generation routing → Opus on hard failures (see below) |
| **Code Reviewer** | **Sonnet** | - |
| **Documentation Agent** | **Haiku** | - |
```

- [ ] **Step 2: Replace the "Test Runner Escalation Logic" block with pre-generation routing (P2-1)**

```markdown
**Batch Test Agent — pre-generation routing (P2-1):**

Choose the fix model UP FRONT from observable difficulty rather than always
starting cheap and waiting for failed iterations:
- Small failing diff, few/localized failures, no prior escalation → Sonnet.
- Large diff, many or cross-file failures, OR task already escalated → Opus from iteration 1.
- Unknown difficulty → Sonnet, escalate to Opus after iteration 3 (legacy cascade fallback).

This removes the structural cost/latency ceiling of a blind cascade
([R1] arXiv:2605.06350) while keeping the cascade as the unknown-difficulty default.
```

- [ ] **Step 3: Verify**

Run: `grep -q "TDD Agent" context/model-selection-strategy.md && grep -q "Batch Test Agent" context/model-selection-strategy.md && grep -qi "pre-generation routing" context/model-selection-strategy.md && grep -ic "Test Writer\|Test Runner\|Test Fixer\|Coding Agent" context/model-selection-strategy.md`
Expected: prints the new agent names then `0` for the old ones.

- [ ] **Step 4: Commit**

```bash
git add context/model-selection-strategy.md
git commit -m "feat(2.0): model strategy — new agent roster + pre-generation routing (P0-2, P1-1, P2-1)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Workstream 3 — Fast path

### Task 10: L1 fast path default in task.md + level1 (P2-2)

**Files:**
- Modify: `commands/task.md`, `context/levels/level1-implementation.md`

**Interfaces:**
- Consumes: cached discovery (Task 3), affected-tests (Task 2), TDD agent (Task 4).
- Produces: an L1 fast path (default) + a `--full` opt-out, with invariants preserved.

- [ ] **Step 1: Read task.md to find its build hand-off / level routing**

Run: `cat commands/task.md`
Expected: understand where `/sparkle:task` routes to build and how Level 1 is handled.

- [ ] **Step 2: Add the fast-path default**

In `commands/task.md`, add a `## Fast Path (default for Level 1) — P2-2` section stating: Level 1 tasks run a collapsed pipeline by default — lazy/cached discovery (TTL per discovery.md), a single TDD agent, a single affected-test run (no test batching, no creative, no phase-gate machinery), then commit. The `--full` flag runs the complete `/sparkle:build` pipeline instead. **Invariant:** the fast path STILL runs the clean-tree gate + protected-branch routing + branch-tip re-validation before writes (safety, not ceremony).

- [ ] **Step 3: Mirror in level1-implementation.md**

In `context/levels/level1-implementation.md`, add a note that Level 1 implementation uses the fused TDD agent + affected-test run directly (fast path), referencing `${CLAUDE_PLUGIN_ROOT}/commands/task.md` § Fast Path and the invariant preservation.

- [ ] **Step 4: Verify**

Run: `grep -qi "fast path" commands/task.md && grep -qi "clean-tree\|protected-branch" commands/task.md && grep -q -- "--full" commands/task.md && echo OK`
Expected: `OK` (fast path present AND invariants explicitly preserved AND opt-out flag documented).

- [ ] **Step 5: Commit**

```bash
git add commands/task.md context/levels/level1-implementation.md
git commit -m "feat(2.0): L1 fast path default with --full opt-out, invariants preserved (P2-2)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Workstream 4 — Consistency sweep & verification

### Task 11: Cache-friendly layout applied to remaining dispatch templates (P0-3)

**Files:**
- Modify: `commands/build.md` (TDD + batch dispatch prompts), `commands/c4.md`, `commands/uat.md` (where dispatch prompts exist)

**Interfaces:**
- Consumes: Task 1 convention.
- Produces: dispatch prompts ordered stable-first / variable-last with a one-line pointer to the convention.

- [ ] **Step 1: Find dispatch prompts that interleave variable data**

Run: `grep -rln "Task tool call\|subagent_type" commands/`
Expected: list including build.md, c4.md, uat.md.

- [ ] **Step 2: Add the layout pointer to each dispatch site**

In each dispatch template in `commands/build.md`, `commands/c4.md`, `commands/uat.md`, ensure the prompt puts the methodology pointer + role first and the variable task/discovery data last, and add the line: `# Prompt ordered per ${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md (stable first, variable last).` Do not restructure agent behavior — ordering only.

- [ ] **Step 3: Verify**

Run: `grep -rl "cacheable-prompt-layout.md" commands/ | sort -u`
Expected: includes `commands/build.md`, `commands/c4.md`, `commands/uat.md`.

- [ ] **Step 4: Commit**

```bash
git add commands/build.md commands/c4.md commands/uat.md
git commit -m "feat(2.0): apply cache-friendly prompt layout to dispatch templates (P0-3)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 12: Reference-integrity + roster consistency sweep (verification)

**Files:**
- Modify: `CLAUDE.md`, `README.md`, and any file still referencing removed agents/steps.

**Interfaces:**
- Consumes: all prior tasks.
- Produces: a repo with zero dangling references to the 5 removed agents / 2 removed step files, and accurate agent counts.

- [ ] **Step 1: Global grep for every removed filename**

Run:
```bash
grep -rn "build-test-writer-agent\|build-coding-agent\|build-test-orchestrator-agent\|build-test-runner-agent\|build-test-fixer-agent\|step3-test-writer\|step4-coding-agent" \
  commands/ context/ agents/ templates/ CLAUDE.md README.md
```
Expected: NO matches. Any match is a dangling reference — fix it in place (point to `build-tdd-agent.md` / `build-batch-test-agent.md` / `step3-tdd.md` as appropriate).

- [ ] **Step 2: Update CLAUDE.md agent roster**

In `CLAUDE.md`: the agent list under `agents/` and the "27 specialized agents" count both change (5 removed, 2 added → 24). Update the count everywhere it appears, replace the five removed entries with `build-tdd-agent.md` and `build-batch-test-agent.md`, and update the "Build Agents" bullet list (Test Writer/Coding/Orchestrator/Runner/Fixer → TDD Agent, Batch Test Agent).

- [ ] **Step 3: Update README.md if it enumerates agents/counts**

Run: `grep -n "27\|Test Writer\|Test Runner\|Test Fixer\|Coding Agent\|Test Orchestrator" README.md`
For each hit, update to the new roster/count.

- [ ] **Step 4: Verify invariants still present across rewritten files**

Run:
```bash
grep -ql "clean-tree\|Clean-Tree" commands/build.md && \
grep -ql "protected" commands/build.md && \
grep -ql "RED CONFIRMED" agents/build-tdd-agent.md && \
grep -ql "\.test-logs" agents/build-batch-test-agent.md && \
grep -ql "re-validate the LIVE branch tip" context/discovery.md && echo "INVARIANTS OK"
```
Expected: `INVARIANTS OK`.

- [ ] **Step 5: Verify agent count**

Run: `ls agents/*.md | wc -l`
Expected: `24` (was 27, −5 +2). Confirm CLAUDE.md states 24.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "chore(2.0): reference-integrity + agent-roster sweep for new topology

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Self-Review

**1. Spec coverage** — every design workstream maps to a task:
- P0-1 affected tests → Tasks 2, 6, 7. P0-2 flatten tree → Tasks 5, 6, 8, 9. P0-3 cache layout → Tasks 1, 11. P0-4 minimal projection → Task 3. P1-1 fuse TDD → Tasks 4, 8, 9. P1-2 overlap/speculation → Tasks 7, 8. P1-4 masking → Tasks 5, 6. P2-1 pre-gen routing → Tasks 5, 9. P2-2 fast path → Task 10. P2-3 cached discovery → Tasks 3, 8, 10. Verification → Task 12. **No gaps.** P1-3 intentionally absent.
- Invariants (clean-tree, protected-branch, RED-before-GREEN, log-tee, branch-tip re-validation) each have an explicit verification grep in Task 12.

**2. Placeholder scan** — the only "fill from source" steps (Tasks 4/5 Step 2) are deliberate content-merges with explicit lists of what must be preserved + a verification grep that fails if a required element is missing; not open-ended TODOs.

**3. Type/name consistency** — new artifact names used consistently everywhere: `build-tdd-agent.md`, `build-batch-test-agent.md`, `step3-tdd.md`, `cacheable-prompt-layout.md`, `affected-test-selection.md`. Removed names enumerated identically in Tasks 4, 5, 12. Agent count math (27−5+2=24) consistent in Task 12 Steps 2 and 5.