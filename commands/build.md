---
description: Write the failing tests, then the code that passes them. Takes a task slug, or a request that Scout sizes first
argument-hint: <task-slug | "request"> [--slug <slug>] [--ci-repair]
---

# SPARKLE-BUILD Command — Code Implementation

Builds a task by TDD. Two ways in, one command:

- **`/sparkle:build "<request>"`** — a new request. Scout reads the code and splits it into a
  graph of session-sized tasks (`${CLAUDE_PLUGIN_ROOT}/context/scout.md`), saved in the roadmap
  feature file. If the graph is one task that drops `spec` and the gate printed
  `approval  silent`, this command carries straight on and builds it, so a one-file fix is one
  command. Anything else is saved, shown, and the next command is named (§ Scout a new request).
- **`/sparkle:build <task-slug>`** — build a task from an approved graph. Its steps say how:
  - **it keeps `spec`** — one phase per run, then the human approves the phase (from § Earlier
    phases are approved to § The phase gate).
    `/sparkle:spec <task-slug>` comes first; it writes the phases.
  - **it drops `spec`** — one pass, no phases and no phase approval:
    `${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md` runs the quality steps the task
    keeps (§ A task that drops spec: one pass).

There are no complexity levels. Which way a task is built is read from its `steps` and
`dropped` in Scout's graph: Scout set them from the measured size, and the human approved them.
Every build runs in a worktree on `<type>/<slug>` (§ The worktree). You, the session, run the steps
yourself and dispatch a worker agent for each step that has one. You route and gate; the
workers do the work.

The steps, in the order they run (each is a heading below):

1. Read the argument
2. Scout a new request
3. Route by the task's steps
4. Earlier phases are approved
5. The worktree (confirm it, create it)
6. The task file, written at intake
7. Read the task; find the phase
8. Read the task's graph entry
9. The tests-first step
10. The verifier
11. The standards check
12. The adversarial check
13. Update Sparkle's files
14. The phase commit
15. The phase gate

A task that drops `spec` has no phases, so it skips the earlier-phases check, reading the task,
the phase tick and the phase gate: § A task that drops spec: one pass runs its quality steps.

## Rules

1. **One phase per run** for a task that keeps `spec`. Build the first unchecked phase, then
   stop at § The phase gate. Never go on to the next phase on your own. A task that
   drops `spec` has no phases: it is built in one pass and has no phase gate.
2. **Never do a worker's step yourself.** The tests-first, verifier, standards and adversarial
   steps each dispatch an agent:
   `build-tdd-agent`, `build-verifier-agent`, `build-standards-agent`,
   `build-adversarial-verifier-agent`. `hooks/dispatch-record.sh` logs each dispatch that
   ran, and `scripts/commit-guard.sh`'s `workers-dispatched` check refuses the commit when one of the four the task
   keeps has no record for this slug since the commit the work is built on, whatever the task
   file says. One phase's dispatches do not cover the next. Reason only as far as it takes to
   enforce the gates and run recovery; the deep work lives in the workers. Do not lower their
   fidelity.
3. **TDD holds every phase.** Whatever production code a phase produces, its tests ship in
   the same phase commit (RED → GREEN). Never defer a phase's tests to a later phase or to
   `/sparkle:verify`; those are extra coverage, not a substitute. The commit guard does not
   check that code has a paired test (the phase commit's note), so this is held by the TDD agent's
   mandate and the human's review. A genuinely test-free phase (pure docs or config) is
   declared with a reason, not assumed.
4. **Gates are scripts; obey their exit codes.** The entry gate, the verifier (+ the spec
   gate), the standards check, the adversarial check (+ `scripts/adversarial-guard.sh`), every
   fix loop (`scripts/investigation-guard.sh`) and the phase commit's commit guard. None has an
   override flag. A gate that fails past its budget stops the work and goes to the human.
5. **Trust a worker's content; check its plumbing.** Do not re-read its code, re-run the
   tests it already passed, or re-review its diff: the verifier, the standards check and the
   adversarial check cover that. Do confirm
   its files *landed* (§ Artifact Seam Check). A phase that commits the code but silently
   drops the tests that were written is a plumbing bug, not a quality call.
6. **Ask the human yourself.** A genuine human decision — an ambiguous design fork, an
   escalation a step says to surface, the E2E/deploy fork — that you cannot settle from the
   task file and Sparkle files with a sensible senior-engineer default: ask with
   **AskUserQuestion** (the question, 2–4 options, your recommended default first). Do not
   guess and do not abort.
7. **Protected branches.** Route per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`;
   every build commits to `<type>/<slug>`, never to a branch in `protected_branches`.
   `hooks/protected-branch-guard.sh` blocks a violation regardless.
8. **Security by design.** All code is written to prevent the common vulnerabilities (XSS,
   SQL injection, command injection, …). The Standards Agent audits dependencies; a
   significant upgrade is deferred to a `proposed` roadmap item (the standards check).
9. **Little narration.** Between tool calls, emit only a compact state delta
   (`verifier → PASS · 14 affected tests`), a blocker, or the result
   (`${CLAUDE_PLUGIN_ROOT}/context/output-token-discipline.md`). This terseness is for
   bookkeeping only, never for the workers' output.
10. **Tool use.** For commands you compose yourself, follow
    `${CLAUDE_PLUGIN_ROOT}/context/tool-usage-conventions.md`: no chained commands, no heredocs,
    `tee` expensive output to `.claude-logs/`. A snippet in a step file runs as written, even
    when it chains commands or uses a heredoc: it was written and checked that way.

## The pipeline

```
/sparkle:build <task-slug | "<request>">  (this session)
    ├─ Preflight ....................... context line → discovery (may be cached) → version → clean tree
    ├─ read the argument   --ci-repair → context/ci-repair.md, and nothing else runs
    ├─ scout               a request: Scout (context/scout.md § The steps); one silent task that drops spec goes on
    ├─ route               by the task's steps; can it start; slug collisions
    │
    ├─ the task drops spec (one pass)
    │   ├─ branch sync (an existing branch only)
    │   ├─ the worktree    on <type>/<slug> (scripts/worktree-setup.sh; creates the branch)
    │   ├─ the task file   written at intake (first build only)
    │   ├─ entry gate → rules index → the graph entry → Loaders
    │   └─ context/build-steps/spec-dropped.md: the kept quality steps, the Trust Ledger block
    │      (phase -), commit, scripts/commit-guard.sh, push → Next likely: /sparkle:verify
    │
    └─ the task keeps spec (one phase per run)
        ├─ branch sync
        ├─ earlier phases  approved (asks any open phase gate first)
        ├─ entry gate → rules index
        ├─ the worktree    inline; scripts/worktree-setup.sh only to create one
        ├─ read the task   find the first unchecked phase
        ├─ the graph entry the task's model and effort
        ├─ Loaders         Glossary excerpt + SYSTEM PATTERNS, read once
        ├─ tests-first     build-tdd-agent ....................... RED → GREEN
        ├─ verifier        build-verifier-agent (suite + build ∥ lint + spec)
        │                  fix loop ⟲ ceiling 2 (investigation-guard ceiling)
        ├─ standards       build-standards-agent ................ Blocker → fix loop ⟲ ceiling 2 (investigation-guard ceiling)
        ├─ adversarial     scripts/adversarial-techniques.sh → build-adversarial-verifier-agent
        │                  + scripts/adversarial-guard.sh
        ├─ Sparkle's files tick the phase; write its Trust Ledger block (you)
        ├─ phase commit    commit, scripts/commit-guard.sh, push (no PR — /sparkle:close opens it)
        └─ phase gate      show the evidence, ask the human, record the verdict
```

---

## Entry

Flags: --slug <slug>, --ci-repair, --fresh

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`**, with the first three
steps (§ Read the argument, § Scout a new request, § Route by the task's steps) in place of its
slug resolution and § The worktree as its checkout. Deltas:

- **Discovery** may serve from the short-TTL cache (`discovery.md` § Async / Cached
  Discovery); `--fresh` forces a fetch, and **the live branch tip is re-validated before any
  write regardless of cache**. The index supplies the in-flight slugs the routing step's
  collision check needs (§ Slug collisions).
- **Slug resolution** is those first three steps: the argument may be a request, not a slug, and a task
  that drops `spec` has no branch until its first build. Intake is where its work item comes
  into existence, so resolving it is this command's own work.
- **The branch sync** runs on a branch that already exists. A branch this run creates
  (§ Create the worktree) is current already.
- **The checkout** is § The worktree: every build runs in a worktree on `<type>/<slug>`.
- **The phase gate** (called the entry gate here, to tell it from § The phase gate at the end)
  executes the **Phase Gate: /sparkle:build** section of `phase-gates.md`,
  for both routes: a clean taxonomy, a populated Implementation Roadmap (a task that drops
  `spec` has none, and the plan check lets it through), required design decisions complete, a
  universe for a project that opted in, every built phase approved (the phase-approvals check, the backstop
  for § Earlier phases are approved), and fail-fast on broken references
  (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`). For a task that keeps
  `spec`, the earlier-phases check runs just before it. For a task that drops `spec`, it runs
  after the task-file step, so the task file it reads is on the branch.

The order after routing:

| The task | Then |
|---|---|
| keeps `spec` | branch sync → earlier phases are approved → the entry gate → the rules-index check → the worktree → reading the task, and every step after it to the phase gate |
| drops `spec` | branch sync (existing branch only) → the worktree → the task file → the entry gate → the rules-index check → the graph entry → Loaders → § A task that drops spec: one pass |

`metadata_branch`, `protected_branches` and `pr_target` come from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md`. The worktree root does not: it is
`scripts/worktree-root.sh`'s answer (`context/git-operations.md` § Worktree Location). **Reads come from branches, not the working tree**: Scout's graph from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (falling back to the same `show-at.sh` call on
`origin/sparkle/admin`), the task file and design docs from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> …`, baseline
docs (`profile.md`, `c4/c4-glossary.md`, agent rules) from
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> …`. The task file this command creates at the task-file step is the one
exception: it is written in the worktree. The writes this command makes land in the build's
worktree and are committed to `<type>/<slug>` (the phase gate's verdict in its own small commit).

Pass any subagent only its minimal projection of the discovery index
(`discovery.md` § Minimal Projection).

## Read the argument

**Arguments provided**: `$ARGUMENTS`

```
Parse $ARGUMENTS:
    IF it contains `--slug <value>`:
        Extract the value as slug_override
        Validate against ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md
        (charset [a-z0-9-], ≤ 60 chars); invalid → reject with a corrected suggestion
    `--fresh` belongs to discovery (Entry). The remainder is the argument.
    IF it contains `--ci-repair`:
        The argument must be the slug of a task that has a branch and an open pull request
        (otherwise STOP and show: "--ci-repair repairs the failing checks of a task's open
        pull request, and <argument> is not one." then "Fix: pass its slug, as in
        /sparkle:build <slug> --ci-repair"). Follow ${CLAUDE_PLUGIN_ROOT}/context/ci-repair.md and
        nothing else in this command: no step after this one runs, whether the task keeps
        `spec` or drops it.

IF the argument is empty:
    Ask the user: "What would you like to build? A task slug, or the change in your own words."
    Wait for the response

IF the argument is a task slug in an approved graph:
    git grep -l -F "  - slug: <argument>" <metadata_branch> -- .sparkle/roadmap/
    (falling back to the same command on `origin/sparkle/admin`, where a graph waits until its
    admin PR merges — Scout's commit, context/scout.md § Commit)
    → § Route by the task's steps, with that task's graph entry
ELSE IF a task branch for <argument>, <type>/<argument> of any type, carries .sparkle/tasks/<argument>.md (a task started before Scout,
        so it has no graph entry):
    → § Route by the task's steps; it keeps spec
ELSE:
    → § Scout a new request: it is a new request
```

## Scout a new request

Run Scout per `${CLAUDE_PLUGIN_ROOT}/context/scout.md` § The steps, with the request as its input.
A `--slug` override names the feature and, for a one-task graph, the task.

When the graph is committed — approved by the human, or saved without a question because the gate
said `approval  silent` (Scout's approval, `scout.md` § Approval; the steps were shown either way):

```
IF the graph is exactly one task AND the gate printed `approval  silent` AND the task drops `spec`:
    → § Route by the task's steps, with that task
ELSE (several tasks, a task that keeps `spec`, or a graph a human had to approve):
    Print the graph and the first ready task:
      bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
    Next likely: /sparkle:spec <slug>    (the task keeps spec)
                 /sparkle:build <slug>   (the task drops spec)
    STOP — each task is its own session.
```

## Route by the task's steps

Read the graph entry's `steps` and `dropped`. A step is dropped only when `dropped` lists it with
a reason (the gate refuses a graph that drops one without a reason).

- **It drops `build`** (a design question: a decision, no code). There is nothing to build:
  print `<slug> is a design question: there is nothing to build. [drops build]`, its reason,
  and `Fix: /sparkle:spec <slug>`, and STOP. Create nothing.
- **It keeps `spec`.** Its spec comes first, and `/sparkle:spec` is where its `<type>/<slug>`
  branch comes into existence. If there is no `<type>/<slug>` branch (not in discovery, not
  local, not remote), print `<slug> keeps spec, so it gets a specification first. [keeps spec]`
  and `Fix: /sparkle:spec <slug>`, and STOP. Create nothing. Otherwise go on as the order
  table in Entry says: the branch sync, then § Earlier phases are approved.
- **It drops `spec`.** Check it can start and that its slug is free (below), then go on as the
  order table in Entry says: the branch sync if the branch exists, then § The worktree.

### Can it start (a task that drops `spec`)

Run `scripts/scout-ready.sh --ref <metadata_branch>` on the task's feature file. A task whose
state is `blocked` cannot start: print `<slug> waits on <the tasks it waits on>. [blocked]`
and `Fix: /sparkle:go` (it shows which of them is ready), and stop. A task that is `done`
has already landed: print `<slug> has already landed. [done]` and `Fix: /sparkle:go` (it
shows what is next), and stop. A task that is `in-progress` already has a branch: the
collision check below offers to pick it up.

The slug is the graph entry's slug — the canonical identifier and the display label
everywhere. Never derive a second one or invent a numeric ID.

### Slug collisions (a task that drops `spec`)

Check the slug against the discovery index (in-flight `<type>/*` branches) and against
`git ls-tree <metadata_branch> .sparkle/tasks/` (completed tasks).

```
IF a branch for the slug already exists:
    Offer three options (per ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md):
    (a) Continue on the existing branch — show its recent scope:
        git log --oneline -10 <existing-branch>
        On accept: § The worktree finds or makes its worktree, and the task-file step is
        skipped when the task file is already on the branch
    (b) Re-scout — the graph is out of date; run § Scout a new request again for this feature
    (c) Abort — STOP, create nothing
```

**Output to user (no collision, or after resolution):**
```
TASK SLUG: <slug>
Feature: <feat-slug>
Steps: <the graph entry's steps line>
Goal: [the graph entry's goal]

Setting up the worktree on <type>/<slug>...
```

## Earlier phases are approved

*A task that keeps `spec` only.* A phase starts only when every phase already built has its
evidence and a human's approval. Read the task file off the item's branch and run the check:

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-gate.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
GATE="$TASKDIR/<slug>.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md > "$GATE" || { rm -f "$GATE"; exit 1; }
bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" "$GATE"
```

- **Exit 0** → the phase gate.
- **Exit 2** → go on; the phase gate reports it.
- **Exit 1** → act on what each line names, then run the check again:
  - **`pending`** — the human never answered that phase's gate (the session ended first).
    Run **§ The phase gate** for that phase now, from its locate-the-worktree item, with the
    branch tip standing in for the phase commit. Approved → re-run the check; changes requested
    → end as the phase gate's end-the-run item says.
  - **`changes-requested`** — print the phase and its note, then ask the gate again: run
    **§ The phase gate** for that phase, with the branch tip standing in for the phase commit, and the
    question reworded to *"Phase `<N>` had changes requested (`<note>`). Is the change made,
    and is the phase approved now?"*. There is no automatic rework: the human makes the
    change (by hand, or by describing it in this session) before answering. Approved →
    re-run the check; changes requested again → end as the phase gate's end-the-run item says.
  - **no Trust Ledger block** — STOP and tell the human, in two parts. What happened: phase
    `<n>` is ticked built but there is no record that its verifier, standards and adversarial
    steps ran. [build missing-evidence] Then `Fix: build phase <n> again with /sparkle:build
    <slug>, so its steps run and leave their record`. Do not write a block to make the
    check pass; a block nobody's process produced is a fabricated record.

There is no override flag.

---

## The worktree (inline; `scripts/worktree-setup.sh` creates one)

Every build runs in a worktree on the task's branch, `<type>/<slug>`: `<type>` is the `type` in
the task's graph entry (§ Route by the task's steps): `feat`, `fix`, `docs` and the rest. That holds whether the task keeps `spec` or drops
it. All phases commit to that branch; no phase branches. Never check out a protected branch
for writes. No agent runs at this step: confirming a worktree is a read of the discovery map,
and creating one is a single script call.

### Confirm the worktree (the common path)

```
A worktree is found by its branch, never by its path. The script names a new worktree
<worktree_root>/<branch-with-slashes→hyphens> (e.g. ~/sparkle-wt/<repo>/<type>-<slug>/, the root
from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "<repo>" "<metadata_branch>"`, per
context/git-operations.md §Worktree Location), but adds a short suffix when a folder is already
there, so the path on disk can differ from that name.

IF the branch is listed in protected_branches:
    → STOP and show:
        <branch> is a protected branch, and builds run on <type>/<slug> only. [protected branch]
        Fix: /sparkle:build <slug>

ELSE IF the discovery worktree map lists a worktree checked out on the branch
   AND the entry has no `prunable` line (its directory still exists):
    → Worktree confirmed. worktreePath = that entry's path, whatever it is called. Log
      "✓ Worktree present: <path>". Go on.
    → (The steady state for phases 2..N and any re-run of a phase.)

ELSE IF the branch is checked out in the main repository itself (`git worktree add` would
   refuse a branch that is already checked out there):
    → worktreePath = the repository root. Go on.

ELSE IF the branch does not exist at all (not in discovery, not local, not remote):
    → The task drops `spec` (§ Route by the task's steps): § Create the worktree creates the branch and its worktree.
    → The task keeps `spec`: STOP and show:
        There is no <type>/<slug> branch yet. [no task branch]
        Fix: /sparkle:spec <slug>

ELSE (the branch exists but has no worktree yet — the first build on this machine,
      or the worktree was pruned or removed):
    → § Create the worktree.
```

### Create the worktree

Run from the main repository, never from inside a worktree:

```bash
git -C "<repo>" worktree prune     # drop the record of a worktree whose directory was removed;
                                   # without this, `git worktree add` refuses the stale path
bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "<repo>"   "$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "<repo>" "<metadata_branch>")" "<branch>" <base>
```

`<base>` is the fourth argument. Leave it out when the branch already exists: the script finds
it locally or on `origin`. Give `"origin/<pr_target>"` when this build creates the branch (a
task that drops `spec`, built for the first time): a `<type>/<slug>` branch is cut from
`origin/<pr_target>` (`branch-routing.md` § Base Ref by Bucket), and the script refuses a base
that does not start with `origin/`. `worktree-root.sh` has already filled in `~` and the repo
name; `worktree-setup.sh` still resolves a relative root against the directory it runs from.

No fetch first: discovery already ran `git fetch origin --prune`. Act on the exit code;
there is no retry and no override:

| Exit | Meaning | Action |
|---|---|---|
| 0 | Worktree created | Read `WORKTREE_PATH=` from stdout and use **that** as worktreePath (on a name collision the script adds a short suffix). If the task file's `**Worktree**:` header is empty, fill it in the worktree. Go on |
| 1 | `git worktree add` (or `mkdir`) failed | STOP and show the human git's own error from stderr, verbatim, then `Fix: clear what git reports, then run /sparkle:build <slug> again` |
| 2 | Usage error, or a state the script will not guess at (not a task branch, not a repository, branch nowhere and no base given, both the path and its suffixed form exist) | STOP and show the script's stderr, verbatim, then `Fix: resolve what it names by hand, then run /sparkle:build <slug> again`: a bug in this call, or a tangle to resolve by hand |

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

## The task file, written at intake

*A task that drops `spec`, when `.sparkle/tasks/<slug>.md` is not on its branch yet.* A task
that keeps `spec` got its task file from `/sparkle:spec`; a continued branch (§ Slug collisions,
option a) already has one.

Create `<worktreePath>/.sparkle/tasks/<slug>.md` from `${CLAUDE_PLUGIN_ROOT}/templates/task-template.md`.
Fill the frontmatter and header from the task's graph entry and trim the plan-level sections:

```markdown
---
slug: <slug>
feature: <feat-slug>
status: INITIALIZED
steps: <the graph entry's steps line, copied verbatim>
dropped: <the graph entry's dropped line, copied verbatim>
---

# <slug>: [the graph entry's goal]

**Status**: INITIALIZED
**Roadmap**: <feat-slug>
**Branch**: <type>/<slug>
**Worktree**: <worktreePath>

## Task Description

[The graph entry's goal, and the request it came from]

## Implementation Notes

[Any inferred context about the fix]

## Out of Scope

[1-3 bullets: adjacent things this fix deliberately does NOT touch — e.g. other
call sites of the same bug pattern, related cleanup, a broader refactor the
description gestures at. Infer from the task description; if genuinely nothing
is adjacent enough to call out, write "N/A — narrowly scoped fix, no adjacent
work to exclude."]

```

**Copy the `steps` and `dropped` lines, never retype them.** `scripts/commit-guard.sh`'s `workers-dispatched` check
reads which quality steps this task owes from Scout's approved graph, and the task file's copy
only when no graph has the entry, so a copy that disagrees with the approved graph does not
win. Copy exactly what the entry says: a quality step is skipped only if `dropped` lists it
with a reason.

**No `## Implementation Roadmap`.** A task that drops `spec` has no phases, and having none,
with `spec` in the graph's `dropped`, is what marks its record as the one-pass kind: the
phase gate's plan check, `scripts/phase-approval-check.sh`, commit-guard's `workers-dispatched` check and `scripts/quality-evidence.sh`
all read it so. Nothing else goes in the file when it is created. The one block added later is
its single `## Trust Ledger` block, whose `phase` is `-`, written by
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md`. `/sparkle:reflect`'s phase gate lets
such a task in once its branch carries a commit outside `.sparkle/`
(`context/phase-gates.md` § Phase Gate: /sparkle:reflect).

Commit and push, in the worktree (`${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Commit
Operations):

```bash
git -C <worktreePath> add .sparkle/tasks/<slug>.md
git -C <worktreePath> commit -m "build(<slug>): create task file"
git -C <worktreePath> push -u origin <type>/<slug>
```

The pushed branch tip is now the in-flight truth source for this task — other team members'
discovery will surface it.

**If the push fails** (no remote, auth failure):
```
⚠️ Push failed: <error>
The task branch and file exist locally. Push manually when the remote is
reachable — until then, teammates' discovery will not see this task.
```
Carry on: the local branch carries the state.

## Read the task; find the phase

*A task that keeps `spec`.* From the task file (`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md`):

1. The phase to build is the **first unchecked `[ ]` phase** in `## Implementation Roadmap`
   → `### Phases`. With a single implementation and no phase list, build that.
2. Its requirements and **Done when** criteria, and the design decisions in
   `.sparkle/design/<slug>-*.md` if a design task fed this one.
3. How many phases there are, and which number this is.

Log: `Building phase: <name> (Phase <N> of <TOTAL>)`.

**There is no record of where a build stopped, and you write none.** The phase box is
ticked when you update Sparkle's files and committed at the phase commit, so a phase that died before its commit is
simply built again. Within a phase, a worker's step is done iff its
files exist in the worktree; re-dispatch a step whose output is missing. Fix-loop
iterations live in the TDD agent's own logs (`.sparkle/.test-logs/`), which
`scripts/investigation-guard.sh` counts. Do not keep a roster of dispatched agents:
which workers ran to the end is recorded for you by `hooks/dispatch-record.sh`.

## Read the task's graph entry

*Both routes.* The task file's `feature:` names the feature whose graph holds this task. Read
the task's entry from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (fall back to the same `show-at.sh` call on
`origin/sparkle/admin`) — its `files`, `measured_tokens` and `est_context_tokens`. Pass
`files` to the TDD agent as the expected scope, and to the rules selector at the tests-first step
(`tdd.md` § The Rules block). Work that needs files outside
that list is bigger than Scout measured: tell the human in the result rather than
absorbing it, so they can re-scout (`/sparkle:roadmap feature scout <feat-slug>`). A task with
no `feature:` (started before Scout) has no list.

Then read the task's model and effort:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/task-model.sh <worktreePath> <slug>
```

Print each `warning:` line it prints (a user setting that overrides the task's model); it
never stops a build. Exit 0 prints `model:` and `effort:`: pass both on every
`build-tdd-agent` dispatch of this run (the tests-first step and every fix loop of the verifier,
the standards check and the adversarial check). Exit 1
means no usable graph entry: leave both out, and the agent runs at its frontmatter. Exit 2:
fix the invocation.

## Loaders (once per run, before the first dispatch)

*Both routes.* Batch the two reads into one parallel turn. Both blocks go into the
stable prefix of the **TDD, Standards, Adversarial Verifier and Documentation** dispatches,
so those agents do not each cold-read the same files (`context/batched-context-loading.md`).

### Glossary excerpt (skippable when there is no glossary)

Run `${CLAUDE_PLUGIN_ROOT}/context/glossary-loader.md`. For this command:

- **Scope**: component-scoped on the phase's primary component, from the Implementation Roadmap
  (or the C4 component index if the task names a component, or the request names exactly one);
  otherwise system-wide.
- **Inject into**: the stable prefix of the TDD, Standards, Adversarial Verifier and
  Documentation dispatches.
- **New terms**: every worker's return for the run, shown at the phase gate (or, for a task that
  drops `spec`, with the result before `Next likely`).

### SYSTEM PATTERNS

Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print principles,testing,layout --ref <metadata_branch>`
once and paste its output as the block. It reads the profile from the metadata branch, like every
other baseline doc, not from the working tree. The script copies the three sections
verbatim, so you do not trim or reword them. A `STALE <question> <path>` line comes first when a
digest's source doc has changed since ignite; keep it in the block (a warning, never a stop). If
the profile does not exist (exit 2), or prints nothing, log
`ℹ profile.md has no principles, testing or layout — agents will skip the SYSTEM PATTERNS block`
and skip.

```
SYSTEM PATTERNS — authoritative; overrides generic agent defaults. Do NOT re-read
.sparkle/profile.md (this is its current content):

<the output of profile-check.sh --print principles,testing,layout>
```

The block is a read-side copy. The Sparkle-files update edits `profile.md` in the worktree when a command, the
layout or a test pattern changed.

---

## A task that drops spec: one pass

Read `${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md` and follow it. It runs the
quality steps the task keeps, in order — the TDD agent, then the
verifier, standards and adversarial agents — each dispatched as the step files of the
tests-first step, the verifier, the standards check and the adversarial check say, in
`<worktreePath>`, under § How every worker is dispatched, § Artifact Seam
Check and § Recovery Ladder below. It writes the task's one `## Trust Ledger` block
(`phase: -`), commits on `<type>/<slug>` and runs the commit check. There is no earlier-phases
check, no reading of a phase, no phase tick and no phase gate: the task has no phases to approve.

Print what will run before the first dispatch:

```
BUILD <slug> — drops spec: one pass
Worktree: <worktreePath>  (<type>/<slug>; PR to <pr_target> later, via /sparkle:close)
Quality steps this task keeps: <tests-first, verifier, standards, adversarial, less any dropped>
Skipped (reason approved with the graph): <step: reason, or "none">
```

If you got here by continuing on an existing branch (§ Slug collisions, option a), read what the branch
already carries before dispatching, so work already committed is not redone.

### The spec check when the verifier is dropped

When the verifier ran, it ran this check already (`spec:` line in its return, decided per
the spec check, `spec-check.md`) — do not run it twice. When the task dropped `verifier`, run it here yourself, after
the affected tests pass and before the commit:

```bash
CFG=$(mktemp "${TMPDIR:-/tmp}/sparkle-config.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md > "$CFG" || { rm -f "$CFG"; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh \
  --config "$CFG" <worktreePath>
```

Print its last line (`spec: …`) and obey its exit code — the script owns every
decision about the result (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-check.md`
has the table):

- **Exit 0** — `spec: n/a` (no `universe_path`: nothing changes for a project that has not
  opted in) or `spec: PASS`. Commit.
- **Exit 1** — `spec: FAIL`, the spec has a problem. **Do not commit.** Show
  `The Story Complete universe failed its check, so nothing was committed. [spec: FAIL]`, the
  `nsm-validate` `[BLOCK]` lines, and `Fix: correct the universe by hand, then run
  /sparkle:build <slug> again`, and stop: editing the universe to make the check pass is
  not this command's call.
- **Exit 2** — `spec: ERROR`, run wrong or nothing to validate. **Do not commit.** Show
  `The universe check could not run, so nothing was committed. [spec: ERROR]`, the script's
  message — it names the install command, the missing directory, or the empty universe — and
  `Fix: <the thing that message names>`, and stop.

The work is left uncommitted on `<type>/<slug>` in both failure cases, so nothing is lost:
fix the spec or the setup, run the spec check again, and commit once it exits 0.

### The end of the pass

The commit check can fail even when every step passed: it refuses a commit when a kept
quality step has no dispatch recorded. Do not push the commit or print the breadcrumb until it
exits 0. Then push, in the worktree: `git -C <worktreePath> push origin <type>/<slug>`.

That commit is what lets `/sparkle:verify` and `/sparkle:reflect` in (their phase gates want
a commit outside `.sparkle/` on the branch), and what the plan view
(`scripts/scout-ready.sh`, read by `/sparkle:go`) reads to say "verify next".

Show the human the same three things as § The phase gate: this phase's `## Trust Ledger`
block as committed, `Left for you to judge:` with only the items that exist (any
`FLAGGED_FOR_REVIEW:` block, files outside Scout's list (§ Read the task's graph entry), the verifier's `ci_not_run:`
lines (the CI parity report), new glossary terms, any `DOC MISMATCH`), then the pushed commit and the line
`The checks above passed. What is left is whether the decisions match what you meant.` End with
`Next likely: /sparkle:verify <slug>   (in a fresh session: earlier steps' context adds cost)`. Do NOT auto-run verify or close.

If the work outgrows the task while it runs — more files, a design question nobody named —
stop and show `This task has grown past what Scout planned: <what grew>. [task outgrew its plan]`
and `Fix: /sparkle:roadmap feature scout <feat-slug>`, rather than widening the task in place.
The graph is the plan; change it there, where the human approves it.

---

## One step file at a time

*A task that keeps `spec`.* Read ONLY the file for the step you are on; read the next one when
you move on.

| Step | Step file | What it does |
|------|-----------|--------------|
| tests-first | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/tdd.md` | TDD Agent: tests (RED), then the code (GREEN) |
| verifier | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/integration-verification.md` | Integration verification (tests, build, lint); the fix loop |
| standards | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/standards-check.md` | Standards check (rules, security, architecture) |
| adversarial | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/adversarial-verification.md` | Adversarial verification (mutation + edge-case tests) |
| update Sparkle's files | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/update-sparkle-files.md` | Tick the phase; write its Trust Ledger block |
| the phase commit | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/git-completion.md` | Commit, commit guard, push |

An escalation uses the template in
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/error-handling.md` (read only the one triggered),
shown to the human, and the phase stops there.

### How every worker is dispatched

*Both routes.*

- **Wait for it to finish.** A worker runs in the background: dispatch it, then wait for its
  completion notification and act on the report it carries. Never do its step yourself
  meanwhile, poll its output file, or `SendMessage` it
  (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`). Commit-guard's `workers-dispatched` check counts a worker only once the hook
  has its finish on record. One worker at a time; no step runs workers in parallel.
- **Stable prefix first, variable data last** (`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`):
  the step file's template and output contract, then SYSTEM PATTERNS and NAMING CONVENTIONS,
  then the task specifics and the worker's **minimal projection** of the discovery index
  (`discovery.md` § Minimal Projection), last.
- **Every prompt carries** the `WORKTREE (…): <worktreePath>` line and a line that is only
  `slug: <slug>` (§ The worktree's box).
- **The TDD agent's `FLAGGED_FOR_REVIEW:` block**, if it returns one, goes to the human at
  the phase gate (or at the end of the one pass) as returned. Those are judgment calls on ambiguous
  scope or requirements, not code-quality findings, so they do not route through the standards
  check and you never resolve them on your own initiative.

### The verifier runs it; you decide

The verifier's test run, build check and lint check (the phase's tests, build ∥ lint) are heavy
mechanical I/O, so do not run them on this
loop. Dispatch **`sparkle:build-verifier-agent`** with the project's verify commands (from
`profile.md` § Commands), the suite (`affected`, or `full` in the last phase of a task that
drops verify), the worktree path, the spec config path, the quality path (the SBOM check, the
API checks and the evals check), any `skip:` steps whose dimension runs at another cadence, and the task file's path, all as
`integration-verification.md` § The verifier says, and act on
its structured verdict exactly as `integration-verification.md` says (block on FAIL; on
a regression, route the failures back to the TDD agent's fix loop). The agent only runs and
reports; the decision is yours.

```
- subagent_type: "sparkle:build-verifier-agent"
- description: "HM · Integration verify <slug> phase [N]"
- prompt: [verify commands + `suite:` + `WORKTREE (…)` + `slug: <slug>` + spec config path + quality path + `skip:` (if any) + task file path + what the verifier step requires]
```

**The spec gate is yours, not the verifier's.** Before dispatching,
materialize the config the spec check reads —
`CFG=$(mktemp "${TMPDIR:-/tmp}/sparkle-config.XXXXXX"); bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md > "$CFG" || { rm -f "$CFG"; exit 1; }`
— and pass that path (the one `mktemp` printed or `$CFG`). The verifier returns a `spec:` line beside its `verdict`, never inside
it. Per the spec check (`spec-check.md`):

- `spec: n/a` or `spec: PASS…` — no effect; gate on `verdict`.
- `spec: FAIL…` (exit 1) — the spec has a problem. **Stop the phase** and show
  `The Story Complete universe failed its check. [spec: FAIL]`, the `nsm-validate` findings,
  and `Fix: correct the universe by hand, then run /sparkle:build <slug> again`. No fix loop
  — a TDD agent may not edit the spec to turn the gate green.
- `spec: ERROR…` (exit 2) — run wrong, or nothing to validate. **Stop the phase** and show
  `The universe check could not run. [spec: ERROR]`, the gate's own message (it names what to
  install or which path is wrong), and `Fix: <the thing that message names>`.

Never collapse FAIL and ERROR into one message; they send the human to different places.

The verifier's `ci:` line never gates (the CI parity report); its `ci_not_run:` list goes to the human
at the phase gate.

### Artifact Seam Check (after EVERY worker returns)

Before the next step, confirm the files the worker reported writing are in the worktree
(`git -C <worktreePath> status --porcelain` shows them, or `test -f` each). If one is
missing, run the Recovery Ladder now, before a later step builds on a phantom. This is the
cheap plumbing check; the phase commit's commit guard is the backstop.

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
3. **Ask the human.** Still missing: STOP the phase and do not ship it. Show `<the files> the
   worker reported are not in the worktree. [missing worker file]`, what was tried, and
   `Fix: write <the files> by hand in <worktreePath>, then run /sparkle:build <slug> again`.

### Guard & Recovery Log

The one thing the branch does not show on its own, so the task file carries it under its
own heading:

```markdown
## Guard & Recovery Log
- Phase 3: guard FAIL clean-tree (files written outside worktree) → ladder rung 1: located and moved → PASS
```

One line per commit-guard FAIL or ladder firing and the recovery taken; absent if every
phase passed first time. It is an **observed** signal, not a self-report, and it is the
trail `/sparkle:reflect` root-causes (a repeated miss usually means stale guidance, not a
bad agent). It is committed with the phase.

---

## The phase gate (ask the human, record the verdict)

*A task that keeps `spec`.* **Show the evidence first, then ask.** After the phase commit's commit guard
exits 0 and the push lands, show three things and nothing that repeats them:

1. This phase's `## Trust Ledger` block **as committed**. It is what the human approves against;
   never summarise it away. Do not restate its results in a summary or a checklist.
2. `Left for you to judge:` with only the items that exist: any `FLAGGED_FOR_REVIEW:` block,
   files outside Scout's list (§ Read the task's graph entry), the verifier's `ci_not_run:`
   lines (the CI parity report), new glossary terms, any `DOC MISMATCH`. Leave the heading out
   when none exist.
3. The pushed commit, then one closing line: `The checks above passed. What is left is whether
   the decisions match what you meant.`

**The verdict is a second commit.** The Sparkle-files update writes the block with
`phase_gate: {verdict: pending}` and the phase commit carries it, already pushed and past the
guard; the verdict goes in a small commit of its own after the human answers (the verdict
commit, below). Never
write it into the phase commit: that means asking before the guard, or amending a checked
commit. A session that ends before the answer loses nothing; § Earlier phases are approved asks again.

1. **Ask.** `AskUserQuestion` — one question, two options:
   - *"Approve phase `<N>` — `<phase name>` for `<slug>`?"*
   - **Approved** (recommended) — the phase meets its acceptance criteria.
   - **Changes requested** — something needs fixing before you move on.

   The tool always offers a free-text "Other". Treat a custom answer as the `note`; if it
   does not clearly read as approval, the verdict is `changes-requested`. A structured pick
   carries no note.

   With no one to ask (a headless `claude -p` run), end the reply with the evidence and a line
   that starts `DECISION_NEEDED: approve phase <N>`, and stop. The caller answers in the next
   turn (the benchmark harness does this from a declared resolution); carry on from locating
   the worktree with that answer. Never treat silence as approval.

2. **Locate the worktree.** In this run it is worktreePath. From § Earlier phases are approved,
   find it with
   `git worktree list --porcelain` (the path whose branch is `refs/heads/<type>/<slug>`).
   Confirm `git -C <worktreePath> rev-parse HEAD` is the phase
   commit (from the earlier-phases check: the branch tip). A mismatch means something else wrote to the worktree:
   stop rather than writing over it, and show `The worktree is not at the phase commit, so
   something else wrote to it. [worktree HEAD mismatch]` and `Fix: check what changed with
   git -C <worktreePath> log --oneline -5, then run /sparkle:build <slug> again`.

3. **Fill the Trust Ledger, in place, on this phase's own block.** In
   `.sparkle/tasks/<slug>.md` § Trust Ledger, find the block whose `phase:` is this phase and
   replace its `phase_gate:` line with
   `phase_gate: {verdict: <approved|changes-requested>, by: human, at: <ISO-8601 UTC now>}`
   (add `, note: "<text>"` only when the question captured one). This fills the current phase's
   still-open field; the append-only rule (`templates/task-template.md` § Trust Ledger) is
   about not rewriting settled history, and this field was never settled.

   **When the gate is asked again** (§ Earlier phases are approved, after `changes-requested`), keep the earlier
   answer at the end of the new line:
   `phase_gate: {verdict: approved, by: human, at: <now>, earlier: "changes-requested at <its at>: <its note>"}`.
   Keep `verdict:` first: `phase-approval-check.sh` reads the first verdict on the line. A
   second `changes-requested` keeps both earlier answers in `earlier`, oldest first,
   separated by `; `.

   **Fill `process-integrity`'s evidence line** from the phase commit's commit-guard exit code (0, or
   this step would not be running):
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh" --guard-exit 0 <worktreePath>/.sparkle/tasks/<slug>.md <N>`.
   It changes that one line from `pending` to its reading and goes in the same commit (the verdict commit).
   When the gate is asked again its line is already filled: the script says `not pending`,
   and there is nothing to do.

4. **Check it.** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" <worktreePath>/.sparkle/tasks/<slug>.md`.
   On approval it must exit 0. On changes-requested it must fail naming this phase as
   `changes-requested`. Anything else means the line was written wrong: fix the line, not the
   check. There is no override flag.

5. **Commit and push**, in the worktree:
   `git -C <worktreePath> add .sparkle/tasks/<slug>.md`, then
   `git -C <worktreePath> commit -m "build(<slug>): record phase <N> gate verdict (<verdict>)"`
   with the session's attribution trailer, then `git -C <worktreePath> push origin <branch>`.

6. **End the run:**
   - **Approved, more phases remain** — `Next likely: /sparkle:build <slug>   (in a fresh session: earlier steps' context adds cost)` (next phase).
   - **Approved, that was the last phase** — `Next likely: /sparkle:verify <slug>   (in a fresh session: earlier steps' context adds cost)`. Do NOT
     auto-run verify or close.
   - **Changes requested** — say plainly that the verdict and note are recorded, but the
     phase's commit and its Implementation Roadmap box stand: **there is no automatic
     rework**. Re-running `/sparkle:build <slug>` asks this phase's gate again at § Earlier phases are approved
     before it starts the next phase. End with `Fix: describe the change here and I will make
     it, or make it by hand and run /sparkle:build <slug> again`.

## Usage

```
/sparkle:build "<request>" [--slug <slug>] [--fresh]
/sparkle:build <task-slug> [--fresh]
/sparkle:build <task-slug> --ci-repair
```

A task that keeps `spec`: one run builds one phase and stops at its gate. Run it again for the
next phase; after the last one the breadcrumb points to `/sparkle:verify <slug>`. A task that
drops `spec`: one run builds it all, then points to `/sparkle:verify <slug>`. Either way
`/sparkle:close <slug>` then opens the PR from `<type>/<slug>` to `pr_target`.
`/sparkle:reflect` is an optional deeper look; verify and close are required — the close-out is
what marks the task done in the graph.

On a multi-phase task this session carries each phase's worker returns into the next run
unless you start a fresh session per phase (`CHANGELOG.md` 16.4.0).

### Examples

```
User: /sparkle:build "Fix null pointer exception in user service"

→ Scout: 1 task, fix-null-pointer-in-user-service (type fix), 2 files, drops spec; approval  silent
→ The graph is saved and shown; routing reads it: drops spec
→ Worktree: ~/sparkle-wt/<repo>/fix-fix-null-pointer-in-user-service on fix/fix-null-pointer-in-user-service (off origin/<pr_target>)
→ Task file committed and pushed; phase gate passes (no phases)
→ One pass: TDD agent, then verifier, standards and adversarial agents
  (a step the graph dropped with a reason is skipped), commit, commit check passes, push
→ Next likely: /sparkle:verify fix-null-pointer-in-user-service   (in a fresh session: earlier steps' context adds cost)
```

```
User: /sparkle:build "Add user authentication with OAuth"

→ Scout: 4 tasks — oauth-provider-choice (a design question: drops build and verify),
  oauth-callback (keeps spec, blocked by the design), session-store (keeps spec),
  login-button (drops spec, blocked by oauth-callback)
→ Human approves the graph; it is committed
→ Next likely: /sparkle:spec oauth-provider-choice
```

```
User: /sparkle:go
→ fix-null-pointer-in-user-service · close · checks: failing: tests
→ Offers: /sparkle:build fix-null-pointer-in-user-service --ci-repair
User: yes
→ ci-repair-gate.sh: PROCEED attempt 1 of 3; the TDD Agent investigates the failing log (Iron Law),
  one commit with a Sparkle-CI-Repair trailer, a plain push, stop. (context/ci-repair.md)
```

```
User: /sparkle:build update-database-timeout

→ Graph entry: drops spec; fix/update-database-timeout already in flight (@kevin)
→ Options: (a) continue on existing branch (b) re-scout (c) abort
```

## Error Handling

**Not a git repository.**
```
This folder is not a git repository, and Sparkle keeps in-flight work on git branches. [not a git repository]
Fix: git init and add a remote, then run /sparkle:build again
```
STOP. Create nothing.

Sparkle not set up, and uncommitted Sparkle changes, stop the preflight (its version check
and its clean-tree check) before this command does anything.
