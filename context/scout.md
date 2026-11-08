# Scout — split a request into a graph of session-sized tasks

Scout is the first step for every request (ROADMAP.md Phase 89). It reads the real code, splits
the request into tasks that each fit in one session, measures each one, and writes the result
as a graph in the roadmap feature file. A human reviews, edits and approves the graph; every
later session reads its own task from it. There are no complexity levels: what a task needs is
read off the measurements and fields Scout records.

Three commands run this step, and only these three:

| Command | When | What it hands Scout |
|---|---|---|
| `/sparkle:task "<request>"` | a direct request | the request text |
| `/sparkle:brainstorm` | after the design is approved (HARD GATE) | the approved design |
| `/sparkle:roadmap feature create` | a feature added to the roadmap | the feature description |

A one-file fix is not exempt: it becomes a graph of one task. That is the point — the same
measurement decides that it is small. A graph of one task that drops no quality step and keeps
`verify` has nothing left for a human to approve, so it is saved without a question and the human is shown the steps
(S5); nothing else about it is special.

Scout writes no task file. A task file is written when that task's session starts
(intake, `/sparkle:task <task-slug>`), from its entry in the graph.

## The steps

### S1. Trace (the model half)

Ask for the scouting report first:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-misses.sh --ref <metadata_branch>
```

It prints earlier tasks that missed their budget or their estimate, as numbers with their own
instructions, or nothing. On exit 2 carry on with no report: the report is context, not a gate.

Dispatch the Scout agent (synchronous — `context/subagent-dispatch.md`):

```
- subagent_type: "sparkle:scout-agent"
- run_in_background: false
- description: "Scout <feat-slug>"
- prompt: the request (or approved design / feature description), the feat-slug, the
          discovery projection and, last and unchanged, whatever the script printed. Add
          nothing else: the agent reads the code itself.
```

It returns a proposed split: per task a slug, a one-line goal, the files it touches,
`blocked_by`, the open design questions it found, its estimate of the session's context use, and
the steps it keeps and the steps it drops, each drop with a reason. It writes nothing.

### S2. Measure (the script half)

For every proposed task, run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-measure.sh <file>...
```

Copy the `total` line's three numbers into `measured_tokens`, `dependents` and
`covering_tests`. **Copy, never type.** The gate re-runs the script and fails any number that
does not match.

### S3. Assign

| Field | Rule |
|---|---|
| `model`, `effort` | read them off `context/model-map.md`, using the numbers from S2 and the agent's estimate |
| `steps`, `dropped` | the agent's lists, checked by the gate (S4). Every step starts kept; see "Steps" below |
| `est_context_tokens` | the agent's estimate, never below `measured_tokens` |

There is no `route` field (removed in v15.0.0, ROADMAP.md Phase 100). Which command starts a task
is read from `steps`: a task that keeps `spec` starts at `/sparkle:spec`, and one that drops it
starts at `/sparkle:task`. A graph that still carries a `route` line fails the gate (G3, unknown
field).

An open design question becomes **its own task** ahead of the tasks it blocks. It keeps `spec`
and `design`, and its `files` are the design record it will write
(`.sparkle/design/<slug>-<type>.md`). It starts with `/sparkle:spec <slug>`, whose design fork
sends it on to `/sparkle:design`.
The tasks that depend on the answer list it in `blocked_by`, so none of them can start until the
design task's close-out lands.

#### Steps

The closed set (`taxonomy://SCOUT_TASK_FIELDS`, so the gate and this page cannot disagree):
`spec`, `design`, `build`, `verify`, `close`, and build's four quality steps, `tests-first`,
`verifier`, `standards`, `adversarial`. Each task keeps a step (it is in `steps`) or drops it (it
is in `dropped`, as `step: one-line reason`). A step in neither is a step dropped without a word,
and the gate fails it.

- **Everything stays unless Scout can say why it goes.** A step Scout cannot justify dropping
  stays in. There is no menu of plan patterns: Scout derives the list from the task.
- **The quality steps are the default for every implementation.** They are what proves the work.
  Dropping one is a stated exception, and the human approves it in its own marked row (S5), not
  as a side effect of the task being small. They are parts of `build`: a task that drops `build`
  drops them with it, and `build`'s reason covers them.
- **Interim rule for `spec` and `design`.** A task that touches at most 3 files and has no open
  design question drops both, with the reasons "touches at most 3 files" and "no open design
  question" (the old Level 1 line, kept so `/sparkle:task`'s path does not move). Every other
  task keeps both.
- **`steps` is what the task is meant to run, and `/sparkle:task`'s no-spec path runs it.** It
  dispatches the agent for each quality step the task keeps (`context/task-quality-steps.md`), and
  `scripts/commit-guard.sh` C6 refuses the commit when a kept step has no dispatch recorded. It
  reads `dropped` for this, so a quality step is skipped only if it is dropped with a reason. A
  record of dispatches is not a record of what each agent decided; the verifier's verdict, the
  standards findings and the adversarial log are what show that.

### S4. Write the graph and gate it

Write the `tasks:` list into `.sparkle/roadmap/<feat-slug>.md` (shape below), creating the file
if this is a new feature. Then:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-graph-check.sh .sparkle/roadmap/<feat-slug>.md
```

Run it here, when Scout writes or changes `tasks:`, and nowhere else: G10 compares the measured
numbers with the code as it is now, and once a task has started, its files have moved.
`/sparkle:close` sets the file's `status` line and does not run the gate.

Exit 1 means fix and re-run; never show a failing graph to the human, and never save one. Exit 2
is a setup or usage problem the graph cannot fix: print the script's line and stop. When it says
`origin/HEAD is not set`, the fix it names, `git remote set-head origin --auto`, is the human's to
run. The budgets G8 uses come from the default branch's `sparkle-config.md`, not the working tree's
(`docs/quality-programme-design.md` § 39); the gate's `budgets` line says where. An over-budget task (G8)
is split into two tasks and both are re-measured. A dropped step with no reason (G12, G13), a
step in neither list (G14) are fixed the same way. There is no override flag.

G16 is the one failure the graph cannot fix: the project's `.sparkle/quality.md` fails its own
check, most often because it enforces a dimension nothing checks yet (QT8). G16 checks the copy on
the default branch (`origin/HEAD`), not the working tree's (`docs/quality-programme-design.md`
§ 49); the gate's `quality` line says which. Do not edit `quality.md`; print the G16 lines and
stop. The topology is the human's to change, and a change counts once it is merged.

On a pass the gate also prints one `note  DROPPED QUALITY STEP  <task>  <step>  <reason>` line
for every quality step a task drops. Copy those lines into the table in S5; do not retype them.
It then prints one `approval` line, `approval  silent` or `approval  required`, which S5 obeys.

### S5. Approval (the one human gate)

When S1's script printed a report, show it above the graph, unchanged: the human is approving
estimates that were weighed against it.

The gate's last line before the verdict says whether there is anything for a human to approve
(Phase 100, D4). It is the script's answer, not a judgment:

- **`approval  silent`** — the graph is one task, drops no quality step (dropping `build` drops them
  with it, so that does not count as silent) and keeps `verify`. Save it without asking. The human is still shown what
  will run: the same table as below, then `Quality steps dropped: none.` and the line
  `Saved without a question: one task, every quality step kept. Say so if you want a step changed.`
  The steps Scout dropped that are not quality steps (`spec`, `design`, each with its reason) are in
  the table; they are what lets a small fix start at `/sparkle:task`. The human may still edit; an edit
  that drops a quality step or `verify` makes the gate print `approval  required`, and the rest of
  this page applies.
- **`approval  required`** — more than one task, or a quality step is dropped, or `verify` is
  dropped. Ask, as follows.

Show the graph as a table — slug, goal, blocked by, steps dropped (each with its reason), files,
measured tokens, estimate — and ask for approval. Then show the quality steps the graph drops, in
their own block under it, copied from the gate's `note` lines:

```
QUALITY STEPS DROPPED — approving this graph approves each of these

| task          | quality step dropped | reason                           |
|---------------|----------------------|----------------------------------|
| login-form    | adversarial          | a rename, nothing to mutate      |
```

With none, print `Quality steps dropped: none.` so the human can see there are none. The same
approval covers both: one gate, not a second one for quality steps (Phase 100, D3). The marked
block is what keeps a dropped quality step from being approved by accident.

A dropped `verify` gets its own marked line under it, copied from the gate's
`note  DROPPED VERIFY` line, because `/sparkle:close` accepts this reason in place of a verify
report (`scripts/step-dropped.sh`; Phase 101). With none, print nothing:

```
VERIFY DROPPED — approving this graph means /sparkle:close will not ask for a verify report

| task          | reason                           |
|---------------|----------------------------------|
| docs-only-fix | docs only, nothing to run        |
```

The human may edit any field, and dropping or restoring a step is an edit like any other. After
an edit, re-run S2 for any task whose `files` changed, then S4. Do not continue until the human
approves and the gate passes.

With no one to ask (a headless `claude -p` run) and `approval  required`, end the reply with the table, the marked block,
and a line that starts `DECISION_NEEDED: approve Scout graph` (add
` — includes dropped quality steps: <task>:<step>, ...` when there are any, and
` — drops verify: <task>` for each task that does), and stop. The caller
answers in the next turn — the benchmark harness does this from a declared resolution. Never
treat silence as approval.

A wrong split costs every task after it, which is why this is the gate and there is no second
one per task.

### S6. Commit

The feature file is Core State, and it belongs to no one task: every task in the graph reads it,
and each task has its own branch. So it is written through the rolling `chore/sparkle-admin` PR
(`commands/roadmap.md` § Admin Write Path), whichever command ran Scout, along with the
feature's line in `.sparkle/roadmap/versions/next.md` for a new feature. One commit:

```
roadmap(<feat-slug>): Scout graph — <n> task(s)
```

Until that admin PR merges, the graph is on the `chore/sparkle-admin` tip and not yet on
`<metadata_branch>`. Every reader falls back to that tip, the way `/sparkle:brainstorm` already
resolves a feature slug.

Then tell the human what is next — the first task with nothing blocking it — and the command
that starts it (`/sparkle:go` prints the same thing later):

- the task drops `spec` → `/sparkle:task <task-slug>`
- the task keeps `spec` → `/sparkle:spec <task-slug>`

`/sparkle:task "<request>"` whose graph is a single task that drops `spec` carries straight on
into that task, so a one-file fix is still one command.

## The graph file

```yaml
---
version: next
status: planned
priority: medium
created: 2026-10-29
tasks:
  - slug: add-login-form
    goal: A visitor can sign in with email and password
    blocked_by: []
    steps: [spec, design, build, tests-first, verifier, standards, adversarial, verify, close]
    dropped: []
    model: sonnet
    effort: medium
    est_context_tokens: 180000
    files: [src/auth/login.ts, src/auth/login.test.ts]
    measured_tokens: 4200
    dependents: 7
    covering_tests: 2
    design_questions: 0
---

# Sign in

<description>
```

Every field is required and its closed set is `taxonomy://SCOUT_TASK_FIELDS`. Lists are inline
`[a, b]`; values may not span lines.

`dropped` is a list of `step: reason` entries joined by `;`, not `,`, because a reason may
contain commas (it may not contain `;` or end in `]`). A task that drops steps looks like this:

```yaml
    steps: [build, tests-first, verifier, standards, verify, close]
    dropped: [spec: touches 1 file, no new behaviour; design: no open design question; adversarial: a rename, nothing to mutate]
```

A one-task graph that keeps every step (`dropped: []`) is valid, and so is one that drops only `spec` and
`design`. Either one gets `approval  silent` from the gate and is saved without a question (S5).

## Which task is next

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
```

A task is `done` when its close-out document (`.sparkle/completed/<task-slug>-closeout.md`) is on the
metadata branch — that is what `/sparkle:close` writes. It is `in-progress` when a `task/<slug>`
or `feature/<slug>` branch exists for it; that row also names the branch, its owner and the
step it is at. Otherwise it is `ready` when every task it is blocked by is done, and `blocked`
when one is not. Git answers all of it; nothing records it. The script's header lists the rules
for the step.

## What Scout does not do

- **Write acceptance criteria.** They are Sparkle's definition of done and get their own home in
  Phase 98. Until then the criteria of a task that drops `spec` are written when it starts (`/sparkle:task`),
  and those of a task that keeps it by `/sparkle:spec`.
- **Pick a level.** There are none.
- **Pick a plan pattern from a menu.** It derives the steps from the task. The closed set is the
  vocabulary, not a catalogue of shapes.
- **Run tasks in parallel.** The graph gives an order, not a scheduler.
