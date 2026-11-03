---
description: Write the failing tests, then the code that passes them — one phase per run. For spec tasks; a no-spec task runs through /sparkle:task instead
argument-hint: <slug> [--offline] [--fresh]
---

# SPARKLE-BUILD Command — Code Implementation

Builds ONE phase of a task by TDD, then asks the human to approve it. You, the session, run
the phase's steps yourself and dispatch a worker agent for each step that has one. You route
and gate; the workers do the work.

> **Why the session runs it.** Until v16.4.0 this command handed the whole phase to a
> `build-orchestrator-agent` and only asked the human at the end. That agent bought a cheaper
> tier and a fresh context, worth 14.9% of the one measured run
> (`docs/orchestrator-cost-findings.md` § E1a), at the price of a second orchestration
> contract beside the no-spec path's, a nesting level, and a relay for every question it
> could not ask. `docs/design-records/2026-11-02-agent-fold-design.md` § 3 and § 12 record
> the fold. No command pins its model, so this orchestration now runs on the session's.

## Rules

1. **One phase per run.** Build the first unchecked phase, then stop at the phase gate
   (Step 12). Never go on to the next phase on your own.
2. **Never do a worker's step yourself.** Steps 3, 7, 8a and 8b each dispatch an agent:
   `build-tdd-agent`, `build-verifier-agent`, `build-standards-agent`,
   `build-adversarial-verifier-agent`. `hooks/dispatch-record.sh` logs each dispatch that
   ran, and `scripts/commit-guard.sh` C6 refuses the phase commit when one of the four has no
   record for this slug since the commit the phase is built on, whatever the task file says.
   Phase 1's dispatches do not cover phase 2. Reason only as far as it takes to
   enforce the gates and run recovery; the deep work lives in the workers. Do not lower their
   fidelity.
3. **TDD holds every phase.** Whatever production code a phase produces, its tests ship in
   the same phase commit (RED → GREEN). Never defer a phase's tests to a later phase or to
   `/sparkle:verify`; those are extra coverage, not a substitute. The commit guard does not
   check that code has a paired test (Step 11's note), so this is held by the TDD agent's
   mandate and the human's review. A genuinely test-free phase (pure docs or config) is
   declared with a reason, not assumed.
4. **Gates are scripts; obey their exit codes.** The phase gate, Step 7 (verifier + spec
   gate), Step 8a, Step 8b (+ `scripts/adversarial-guard.sh`), every fix loop
   (`scripts/investigation-guard.sh`) and the Step 11 commit guard. None has an override
   flag. A gate that fails past its budget stops the phase and goes to the human.
5. **Trust a worker's content; check its plumbing.** Do not re-read its code, re-run the
   tests it already passed, or re-review its diff: Steps 7, 8a and 8b cover that. Do confirm
   its files *landed* (§ Artifact Seam Check). A phase that commits the code but silently
   drops the tests that were written is a plumbing bug, not a quality call.
6. **Ask the human yourself.** A genuine human decision — an ambiguous design fork, an
   escalation a step says to surface, the E2E/deploy fork — that you cannot settle from the
   task file and Sparkle files with a sensible senior-engineer default: ask with
   **AskUserQuestion** (the question, 2–4 options, your recommended default first). Do not
   guess and do not abort.
7. **Protected branches.** Route per invariant 5 (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`);
   every phase commits to `feature/<slug>` (or `task/<slug>`), never to a branch in
   `protected_branches`. `hooks/protected-branch-guard.sh` blocks a violation regardless.
8. **Security by design.** All code is written to prevent the common vulnerabilities (XSS,
   SQL injection, command injection, …). The Standards Agent audits dependencies; a
   significant upgrade is deferred to `product.md` (Step 8a).
9. **Little narration.** Between tool calls, emit only a compact state delta
   (`Step 7.0 → PASS · 14 affected tests`), a blocker, or the phase result
   (`${CLAUDE_PLUGIN_ROOT}/context/output-token-discipline.md`). This terseness is for
   bookkeeping only, never for the workers' output.
10. **Tool use.** Follow `${CLAUDE_PLUGIN_ROOT}/context/tool-usage-conventions.md`: no
    chained commands, no heredocs, `tee` expensive output to `.claude-logs/`.

## The pipeline

```
/sparkle:build <slug>  (this session)
    ├─ Entry lane ...................... context line → discovery → clean tree → slug
    │                                    → sync → checkout → Step 0.4 → phase gate → rules index
    ├─ Step 0.4  Earlier phases approved (asks any open phase gate first)
    ├─ Step 0.5  Worktree (inline; scripts/worktree-setup.sh only to create one)
    ├─ Step 1    Read the task; find the first unchecked phase
    ├─ Step 2    Read the task's graph entry; the task's model and effort
    ├─ Loaders   Glossary term pack + SYSTEM PATTERNS, read once
    ├─ Step 3    build-tdd-agent ....................... RED → GREEN
    ├─ Step 7    7.0 affected tests (you) → build-verifier-agent (suite + build ∥ lint + spec)
    │            fix loop ⟲ ceiling 2 (I9)
    ├─ Step 8a   build-standards-agent ................ Blocker → fix loop ⟲ ceiling 2 (I9)
    ├─ Step 8b   build-adversarial-verifier-agent ...... + scripts/adversarial-guard.sh
    ├─ Step 9    build-documentation-agent
    ├─ Step 10   Tick the phase; write its Trust Ledger block (you)
    ├─ Step 11   Commit, scripts/commit-guard.sh, push (no PR — /sparkle:close opens it)
    └─ Step 12   The phase gate: show the evidence, ask the human, record the verdict
```

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, in full, with
Step 0.4 slotted in just before its phase gate. Deltas:

- **Slug resolution** requires a slug: on an empty `$ARGUMENTS`, STOP with
  `Usage: /sparkle:build <slug>`. The branch is `feature/<slug>`, or `task/<slug>` for a
  no-spec task handed over by `/sparkle:task --full`. If neither exists, STOP with
  `Run /sparkle:spec first (or /sparkle:task for a no-spec task).`
- **Discovery** may serve from the short-TTL cache (`discovery.md` § Async / Cached
  Discovery); `--fresh` forces a fetch, and **the live branch tip is re-validated before any
  write regardless of cache** (P2-3). `--offline` skips the fetch with a
  `WARNING: cached refs only` banner.
- **The branch sync** always runs — a build always continues an existing branch.
- **The phase gate** executes the **Phase Gate: /sparkle:build** section of `phase-gates.md`:
  a clean taxonomy, a populated Implementation Roadmap, required creative phases complete,
  a universe for a project that opted in, every built phase approved (check 4, the backstop
  for Step 0.4), and fail-fast on broken references
  (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`).

`metadata_branch`, `protected_branches`, `pr_target` and `worktree_root` come from
`git show <metadata_branch>:.sparkle/sparkle-config.md` (bootstrap from the repo default
branch). **Reads come from branches, not the working tree** (invariant 6): the task file and
creative docs from `git show <branch>:…`, baseline docs (`standards.md`, `technology.md`,
`product.md`, `c4/c4-glossary.md`, agent rules) from `git show <metadata_branch>:…`. The
writes this command makes land in the build's worktree and are committed to the item's
branch at Step 11 (Step 12's verdict in its own small commit).

## Step 0.4: Earlier phases are approved

A phase starts only when every phase already built has its evidence and a human's
approval. Read the task file off the item's branch and run the check:

```bash
git show <branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.gate.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" "${TMPDIR:-/tmp}/<slug>.gate.md"
```

- **Exit 0** → the phase gate.
- **Exit 2** → go on; the phase gate reports it.
- **Exit 1** → act on what each line names, then run the check again:
  - **`pending`** — the human never answered that phase's gate (the session ended first).
    Run **Step 12** for that phase now, from 12.2, with the branch tip standing in for the
    phase commit. Approved → re-run the check; changes requested → end as Step 12.6 says.
  - **`changes-requested`** — print the phase and its note, then ask the gate again: run
    **Step 12** for that phase, with the branch tip standing in for the phase commit, and the
    question reworded to *"Phase `<N>` had changes requested (`<note>`). Is the change made,
    and is the phase approved now?"*. There is no automatic rework: the human makes the
    change (by hand, or by describing it in this session) before answering. Approved →
    re-run the check; changes requested again → end as Step 12.6 says.
  - **no Trust Ledger block** — STOP and tell the human: the phase is ticked built but there
    is no record that its verifier, standards and adversarial steps ran. Do not write a block
    to make the check pass; a block nobody's process produced is a fabricated record.

There is no override flag.

---

## Step 0.5: The worktree (inline; `scripts/worktree-setup.sh` creates one)

All phases commit to the item's branch; no phase branches. Never check out a protected
branch for writes. No agent runs at this step: confirming a worktree is a read of the
discovery map, and creating one is a single script call. (Before v16.3.3 creation was a
Haiku `build-git-setup-agent`; see the fold record § 3.)

### Step 0.5a: Confirm it (the common path)

```
Compute WORKTREE_PATH = <worktree_root>/<branch-with-slashes→hyphens>
  (e.g. ~/sparkle-wt/<repo>/feature-<slug>/) per context/git-operations.md §Worktree Location.

IF the branch is listed in protected_branches:
    → STOP: "❌ <branch> is a protected branch. Builds run on feature/<slug> or task/<slug> only."

ELSE IF the discovery worktree map lists a worktree for the branch
   AND its path matches WORKTREE_PATH AND it is checked out on that branch
   AND the entry has no `prunable` line (its directory still exists):
    → Worktree confirmed. Keep worktreePath. Log "✓ Worktree present: <path>". Go to Step 1.
    → (The steady state for phases 2..N and any re-run of a phase.)

ELSE IF the branch is checked out in the main repository itself (a no-spec task handed
   over by `/sparkle:task --full` builds on a direct branch, not a worktree):
    → worktreePath = the repository root. Go to Step 1. (`git worktree add` would refuse a
      branch that is already checked out.)

ELSE IF the branch does not exist at all (not in discovery, not local, not remote):
    → STOP: "❌ No feature/<slug> branch. Run /sparkle:spec first (or /sparkle:task for a no-spec task)."

ELSE (the branch exists but has no worktree yet — the first build on this machine,
      or the worktree was pruned or removed):
    → Step 0.5b.
```

### Step 0.5b: Create it

Run from the main repository, never from inside a worktree:

```bash
git -C "<repo>" worktree prune     # drop the record of a worktree whose directory was removed;
                                   # without this, `git worktree add` refuses the stale path
bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "<repo>" "<worktree_root>" "<branch>"
```

The branch already exists (Step 0.5a stopped otherwise), so the call takes no fourth
argument; the script finds the branch locally or on `origin`. The four-argument form cuts a
genuinely **new** branch, and its base ref must start with `origin/` (the script refuses
anything else). Step 0.5a never reaches it today; it is written here so the one place that
creates a build worktree carries the whole calling convention:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "<repo>" "<worktree_root>" "<branch>" "origin/<pr_target>"   # == origin/<metadata_branch> when collapsed
```

No fetch first: discovery already ran `git fetch origin --prune`. Act on the exit code;
there is no retry and no override:

| Exit | Meaning | Action |
|---|---|---|
| 0 | Worktree created | Read `WORKTREE_PATH=` from stdout and use **that** as worktreePath (on a name collision the script adds a short suffix). If the task file's `**Worktree**:` header is empty, fill it in the worktree. Go to Step 1 |
| 1 | `git worktree add` (or `mkdir`) failed | STOP and show the human git's own error from stderr, verbatim |
| 2 | Usage error, or a state the script will not guess at (not a repository, branch nowhere, both the path and its suffixed form exist) | STOP and show the script's stderr, verbatim: a bug in this call, or a tangle to resolve by hand |

> **The worktree is not where you, or your workers, are.** The worktree defaults to
> `~/sparkle-wt/<repo-slug>/`, outside the project. A `cd` that leaves the project directory
> does not persist: Claude Code resets the shell to the project directory
> ([tools reference, "What persists between commands"](https://code.claude.com/docs/en/tools-reference)),
> and "a subagent starts in the main conversation's current working directory"
> ([sub-agents, "Write subagent files"](https://code.claude.com/docs/en/sub-agents)). So:
> 1. **Every** worker dispatch prompt begins its variable block with
>    `WORKTREE (write ALL files here, absolute paths only): <worktreePath>`, and tells the
>    agent to create and edit every file under that absolute path.
> 2. **Every** worker dispatch prompt carries a line that is only `slug: <slug>`.
>    `hooks/dispatch-record.sh` takes the slug from that line first, so the dispatch is
>    filed under this build even when the main checkout sits on another task's branch.
> 3. **All of your own git** uses `git -C <worktreePath> …` (status, add, commit, push) —
>    never a bare `git` that resolves to the main checkout.
> 4. If worktreePath equals the project root, all of this still applies; pass it explicitly.

## Step 1: Read the task; find the phase

From the task file (`git show <branch>:.sparkle/tasks/<slug>.md`):

1. The phase to build is the **first unchecked `[ ]` phase** in `## Implementation Roadmap`
   → `### Phases`. With a single implementation and no phase list, build that.
2. Its requirements and success criteria, and the design decisions in
   `.sparkle/creative/<slug>-*.md` if a design task fed this one.
3. How many phases there are, and which number this is.

Log: `Building phase: <name> (Phase <N> of <TOTAL>)`.

**There is no record of where a build stopped, and you write none.** The phase box is
ticked at Step 10 and committed at Step 11, so a phase that died before its commit is
simply built again. (The `Build Status` / `Current Build Step` / `Can Resume` fields and the
workflow ledger that replaced them are gone, ROADMAP.md Phases 7 and 97: each was a hand-kept
copy of what the branch already shows.) Within a phase, a worker's step is done iff its
files exist in the worktree; re-dispatch a step whose output is missing. Fix-loop
iterations live in the TDD agent's own logs (`.sparkle/.test-logs/`), which
`scripts/investigation-guard.sh` counts. Do not keep a roster of dispatched agents:
dispatch is synchronous, and which workers ran is recorded for you by
`hooks/dispatch-record.sh`.

## Step 2: Read the task's graph entry

The task file's `feature:` names the feature whose graph holds this task. Read the task's
entry from `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` (fall back to the
`chore/sparkle-admin` tip) — its `files`, `measured_tokens` and `est_context_tokens`. Pass
`files` to the TDD agent as the phase's expected scope. A phase that needs files outside
that list is bigger than Scout measured: tell the human in the phase result rather than
absorbing it, so they can re-scout (`/sparkle:roadmap feature scout <feat-slug>`). A task with
no `feature:` (started before Scout) has no list.

Then read the task's model and effort:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/task-model.sh <worktreePath> <slug>
```

Print each `warning:` line it prints (a user setting that overrides the task's model); it
never stops a build. Exit 0 prints `model:` and `effort:`: pass both on every
`build-tdd-agent` dispatch this phase (Step 3 and every fix loop in Steps 7, 8a, 8b). Exit 1
means no usable graph entry: leave both out, and the agent runs at its frontmatter. Exit 2:
fix the invocation.

## Loaders (once per run, before the first dispatch)

Batch the two reads into one parallel turn
(`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md` Rule 1). Both blocks go into the
stable prefix of the **TDD, Standards, Adversarial Verifier and Documentation** dispatches,
so those agents do not each cold-read the same files (Rule 2).

### Glossary term pack (skippable when there is no glossary)

Read `git show <metadata_branch>:.sparkle/c4/c4-glossary.md`. If it does not exist, log
`ℹ Glossary not built. Proceeding without Naming Conventions context.` and skip. Otherwise:

1. **Scope**: the phase's primary component, from the Implementation Roadmap (or
   `git show <metadata_branch>:.sparkle/c4/c4-component.md` if the task names a component).
   Component-scoped when resolvable; else system-wide.
2. **Build the term pack**, capped at ~2KB: the in-scope component's glossary in full, the
   system-wide top 30 canonicals, and every bounded-context row for in-scope components.
   Never drop a bounded-context entry or an `is_canonical_persona=true` role.
3. **Inject** it as this block:

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     <Canonical> (preferred over: <variants>)
  action:     <canonical> (preferred over: <variants>)
  qualifier:  <canonical>
  role:       <canonical> (canonical persona)
  event:      <Canonical>

BOUNDED CONTEXTS (term has component-specific meaning):
  - In `<component>`, `<term>` = <definition>. Does NOT refer to <other component context>.

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block at the end:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

4. After the phase, gather every `NEW_TERMS_INTRODUCED:` block from the workers' returns and
   show them at Step 12:

```
⚠ N new term(s) introduced across build outputs this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

It is informational and never blocks. The standards agent treats non-canonical naming as a
soft finding.

### SYSTEM PATTERNS (P3)

Read `git show <metadata_branch>:.sparkle/standards.md` once. If it does not exist, log
`ℹ standards.md not found — agents will skip the SYSTEM PATTERNS block` and skip. Otherwise
build a compact block (cap ~2KB): Guiding Principles, Testing Patterns (location/naming,
mapping, grouping, framework, assertion style, mocking, what the project deliberately does
NOT test), and Code Organization Patterns. Trim prose; keep the rules.

```
SYSTEM PATTERNS — authoritative; overrides generic agent defaults. Do NOT re-read
.sparkle/standards.md (this is its current content):

GUIDING PRINCIPLES:
  - <principle> …
TESTING PATTERNS:
  - location/naming: <…>   mapping: <…>   framework: <…>   assertion: <…>
  - mocking: <…>           deliberately NOT tested: <…>
CODE ORGANIZATION (extension-by-directory/role):
  - <dir/role> → <extension/convention>
```

The block is a read-side copy. The Documentation agent still edits `standards.md` or
`architecture.md` in the worktree when conventions or architecture changed.

---

## Steps 3–11: one step file at a time

Read ONLY the file for the step you are on; read the next one when you move on.

| Step | Step file | What it does |
|------|-----------|--------------|
| 3 | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step3-tdd.md` | TDD Agent: tests (RED), then the code (GREEN) |
| 7 | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step7-integration-verification.md` | Affected tests (7.0), then integration verification; the fix loop |
| 8a | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step8a-standards-check.md` | Standards check (rules, security, architecture) |
| 8b | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step8b-adversarial-verification.md` | Adversarial verification (mutation + edge-case tests) |
| 9 | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step9-documentation.md` | Documentation |
| 10 | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step10-memory.md` | Tick the phase; write its Trust Ledger block |
| 11 | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step11-git-completion.md` | Commit, commit guard, push |

There are no Steps 4–6: the TDD agent writes the first implementation, and the test batches
that were Steps 5–6 were removed in v16.3.4. An escalation uses the template in
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/error-handling.md` (read only the one triggered),
shown to the human, and the phase stops there.

### How every worker is dispatched

- **Synchronously.** Set `run_in_background: false` on every Agent call, and act on the
  worker's return, which comes back as the tool result. Never background a worker, poll its
  output file, `SendMessage` it, or keep its agent ID
  (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`). One worker at a time; no step runs
  workers in parallel.
- **Stable prefix first, variable data last** (`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`):
  the step file's template and output contract, then SYSTEM PATTERNS and NAMING CONVENTIONS,
  then the task specifics and the worker's **minimal projection** of the discovery index
  (`discovery.md` § Minimal Projection), last.
- **Every prompt carries** the `WORKTREE (…): <worktreePath>` line and a line that is only
  `slug: <slug>` (Step 0.5's box).
- **The TDD agent's `FLAGGED_FOR_REVIEW:` block**, if it returns one, goes to the human at
  Step 12 as returned. Those are judgment calls on ambiguous scope or requirements, not
  code-quality findings, so they do not route through Step 8a and you never resolve them on
  your own initiative.

### Step 7: the verifier runs it; you decide

Step 7.1–7.3 (full suite, build ∥ lint) is heavy mechanical I/O, so do not run it on this
loop. Dispatch **`sparkle:build-verifier-agent`** with the project's verify commands (from
`standards.md` / `technology.md`), the worktree path and the spec config path, and act on
its structured verdict exactly as `step7-integration-verification.md` says (block on FAIL; on
a regression, route the failures back to the TDD agent's fix loop). The agent only runs and
reports; the decision is yours.

```
- subagent_type: "sparkle:build-verifier-agent"
- run_in_background: false
- description: "Integration verify <slug> phase [N]"
- prompt: [verify commands + `WORKTREE (…)` + `slug: <slug>` + spec config path + what Step 7 requires]
```

**The spec gate is yours, not the verifier's** (ROADMAP.md Phase 18a). Before dispatching,
materialize the config the spec check reads —
`git show <metadata_branch>:.sparkle/sparkle-config.md > "${TMPDIR:-/tmp}/<slug>.sparkle-config.md"`
— and pass that path. The verifier returns a `spec:` line beside its `verdict`, never inside
it. Per Step 7.4:

- `spec: n/a` or `spec: PASS…` — no effect; gate on `verdict`.
- `spec: FAIL…` (exit 1) — the spec has a problem. **Stop the phase** and show the human the
  `nsm-validate` findings: fix the universe. No fix loop — a TDD agent may not edit the spec
  to turn the gate green.
- `spec: ERROR…` (exit 2) — run wrong, or nothing to validate. **Stop the phase** and show the
  gate's own message (it names what to install or which path is wrong): fix the setup.

Never collapse FAIL and ERROR into one message; they send the human to different places.

### Artifact Seam Check (after EVERY worker returns)

Before the next step, confirm the files the worker reported writing are in the worktree
(`git -C <worktreePath> status --porcelain` shows them, or `test -f` each). If one is
missing, run the Recovery Ladder now, before a later step builds on a phantom. This is the
cheap plumbing check; Step 11's commit guard is the backstop.

### Recovery Ladder (a reported file is missing from the worktree)

It fires from any step that dispatches a worker and returns to that step. Log every firing
to the task file's `## Guard & Recovery Log`. Climb only as far as needed:

1. **Locate and move.** `find` the file — a worker most likely wrote it to the main checkout
   instead of the worktree. Move it into `<worktreePath>` and `git add` it (amend the commit
   if it is already committed). Done.
2. **Re-dispatch once, stronger.** If it is nowhere on disk, re-dispatch the **same agent**
   for ONLY the missing file(s), with the `WORKTREE` line, the files named, and
   `model: opus`, `effort: high` (the first attempt under-produced). A missing file is a lost
   file, not a defect, so this is not the Iron Law's territory and a count is the right
   bound: **once** per file. Then re-run the seam check.
3. **Ask the human.** Still missing: STOP the phase, show the human what is missing and what
   was tried, and do not ship the phase.

### Guard & Recovery Log

The one thing the branch does not show on its own, so the task file carries it under its
own heading:

```markdown
## Guard & Recovery Log
- Phase 3: guard FAIL C1 (files written outside worktree) → ladder rung 1: located and moved → PASS
```

One line per commit-guard FAIL or ladder firing and the recovery taken; absent if every
phase passed first time. It is an **observed** signal, not a self-report, and it is the
trail `/sparkle:reflect` root-causes (a repeated miss usually means stale guidance, not a
bad agent). It is committed with the phase.

---

## Step 12: The phase gate (ask the human, record the verdict)

**Show the evidence first, then ask.** After Step 11's commit guard exits 0 and the push
lands, show: the phase summary (tests, build, lint, standards, security, adversarial; which
Step 7.0 mode ran), this phase's `## Trust Ledger` block **as committed** (it is what the
human approves against — never summarise it away), the completion checklist
(`${CLAUDE_PLUGIN_ROOT}/context/build-steps/completion-checklists.md`), the pushed commit, any
`FLAGGED_FOR_REVIEW:` block, any new glossary terms, and any files outside Scout's list
(Step 2).

**Why the verdict is a second commit.** Step 10 writes the block with
`phase_gate: {verdict: pending}`, the phase commit carries it, and the verdict goes in a
small commit of its own after the human answers. The phase commit is pushed before the
question, so a session that ends before the human answers loses no work, and the next run's
Step 0.4 asks that same question from what is on the branch; the guard has already passed on
the commit the human is approving. Writing the verdict into the phase commit would mean
asking before the guard, or amending a checked commit.

1. **Ask.** `AskUserQuestion` — one question, two options:
   - *"Approve phase `<N>` — `<phase name>` for `<slug>`?"*
   - **Approved** (recommended) — the phase meets its acceptance criteria.
   - **Changes requested** — something needs fixing before you move on.

   The tool always offers a free-text "Other". Treat a custom answer as the `note`; if it
   does not clearly read as approval, the verdict is `changes-requested`. A structured pick
   carries no note.

2. **Locate the worktree.** In this run it is worktreePath. From Step 0.4, find it with
   `git worktree list --porcelain` (the path whose branch is `refs/heads/feature/<slug>` or
   `refs/heads/task/<slug>`). Confirm `git -C <worktreePath> rev-parse HEAD` is the phase
   commit (Step 0.4: the branch tip). A mismatch means something else wrote to the worktree:
   tell the human and stop rather than writing over it.

3. **Fill the Trust Ledger, in place, on this phase's own block.** In
   `.sparkle/tasks/<slug>.md` § Trust Ledger, find the block whose `phase:` is this phase and
   replace its `phase_gate:` line with
   `phase_gate: {verdict: <approved|changes-requested>, by: human, at: <ISO-8601 UTC now>}`
   (add `, note: "<text>"` only when 12.1 captured one). This fills the current phase's
   still-open field; the append-only rule (`templates/task-template.md` § Trust Ledger) is
   about not rewriting settled history, and this field was never settled.

   **When the gate is asked again** (Step 0.4, after `changes-requested`), keep the earlier
   answer at the end of the new line:
   `phase_gate: {verdict: approved, by: human, at: <now>, earlier: "changes-requested at <its at>: <its note>"}`.
   Keep `verdict:` first: `phase-approval-check.sh` reads the first verdict on the line. A
   second `changes-requested` keeps both earlier answers in `earlier`, oldest first,
   separated by `; `.

4. **Check it.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" <worktreePath>/.sparkle/tasks/<slug>.md`.
   On approval it must exit 0. On changes-requested it must fail naming this phase as
   `changes-requested`. Anything else means the line was written wrong: fix the line, not the
   check. There is no override flag.

5. **Commit and push**, in the worktree:
   `git -C <worktreePath> add .sparkle/tasks/<slug>.md`, then
   `git -C <worktreePath> commit -m "build(<slug>): record phase <N> gate verdict (<verdict>)"`
   with the session's attribution trailer, then `git -C <worktreePath> push origin <branch>`.

6. **End the run:**
   - **Approved, more phases remain** — `Next likely: /sparkle:build <slug>` (next phase).
   - **Approved, that was the last phase** — `Next likely: /sparkle:verify <slug>`. Do NOT
     auto-run verify or close.
   - **Changes requested** — say plainly that the verdict and note are recorded, but the
     phase's commit and its Implementation Roadmap box stand: **there is no automatic
     rework**. Re-running `/sparkle:build <slug>` asks this phase's gate again at Step 0.4
     before it starts the next phase. Ask what to do now — describe the fix here and continue
     in this session, or fix it by hand and re-run later.

## Usage

```
/sparkle:build <slug> [--offline] [--fresh]
```

One run builds one phase and stops at its gate. Run it again for the next phase; after the
last one the breadcrumb points to `/sparkle:verify <slug>`, then `/sparkle:close <slug>`
opens the PR from the item's branch to `pr_target`. `/sparkle:reflect` is an optional deeper
look; verify and close are required — the close-out is what marks the task done in the graph.

On a multi-phase task this session carries each phase's worker returns into the next run
unless you start a fresh session per phase (the fold record § 8).
