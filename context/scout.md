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
measurement decides that it is small.

Scout writes no task file. A task file is written when that task's session starts
(`spec.intake`, `/sparkle:task <task-slug>`), from its entry in the graph. Scout records nothing
on a ledger: no task file exists yet, the same reason `/sparkle:research --topic` records nothing
(`context/workflow-graph.md`).

## The steps

### S1. Trace (the model half)

Dispatch the Scout agent (synchronous — `context/subagent-dispatch.md`):

```
- subagent_type: "sparkle:scout-agent"
- run_in_background: false
- description: "Scout <feat-slug>"
- prompt: the request (or approved design / feature description), the feat-slug, and the
          discovery projection. Nothing else: the agent reads the code itself.
```

It returns a proposed split: per task a slug, a one-line goal, the files it touches,
`blocked_by`, the open design questions it found, and its estimate of the session's context use.
It writes nothing.

### S2. Measure (the script half)

For every proposed task, run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-measure.sh <file>...
```

Copy the `total` line's three numbers into `measured_tokens`, `dependents` and
`covering_tests`. **Copy, never type.** The gate re-runs the script and fails any number that
does not match.

### S3. Assign

Until the Phase 89 sweep writes `context/model-map.md`, every task runs the models that run
today, so the fields are set by this interim rule and nothing else:

| Field | Interim rule |
|---|---|
| `model` | `sonnet` (the TDD agent's frontmatter) |
| `effort` | `medium` (the TDD agent's frontmatter) |
| `route` | `fast` when the task touches at most 3 files and has no open design question; otherwise `full` |
| `est_context_tokens` | the agent's estimate, never below `measured_tokens` |

The 3-file line is the old Level 1 indicator (files changed 1-3), kept so routing does not move
until the sweep says where it should be.

An open design question becomes **its own task** ahead of the tasks it blocks: route `full`,
`files` the design record it will write (`.sparkle/creative/<slug>-<type>.md`). It starts like
any `full` task, with `/sparkle:plan <slug>`, whose design fork sends it on to `/sparkle:design`.
The tasks that depend on the answer list it in `blocked_by`, so none of them can start until the
design task's close-out lands.

### S4. Write the graph and gate it

Write the `tasks:` list into `.sparkle/roadmap/<feat-slug>.md` (shape below), creating the file
if this is a new feature. Then:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-graph-check.sh .sparkle/roadmap/<feat-slug>.md
```

Exit 1 means fix and re-run; never show a failing graph to the human. An over-budget task (G8)
is split into two tasks and both are re-measured. There is no override flag.

### S5. Approval (the one human gate)

Show the graph as a table — slug, goal, blocked by, route, files, measured tokens, estimate — and
ask for approval. The human may edit any field. After an edit, re-run S2 for any task whose
`files` changed, then S4. Do not continue until the human approves and the gate passes.

With no one to ask (a headless `claude -p` run), end the reply with the table and a line that
starts `DECISION_NEEDED: approve Scout graph`, and stop. The caller answers in the next turn —
the benchmark harness does this from a declared resolution. Never treat silence as approval.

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

- route `fast` → `/sparkle:task <task-slug>`
- route `full` → `/sparkle:plan <task-slug>`

`/sparkle:task "<request>"` whose graph is a single `fast` task carries straight on into that
task, so a one-file fix is still one command.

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
    route: full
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

## Which task is next

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
```

A task is `done` when its close-out document (`.sparkle/completed/<task-slug>-closeout.md`) is on the
metadata branch — that is what `/sparkle:ship` writes. It is `in-progress` when a `task/<slug>`
or `feature/<slug>` branch exists for it; that row also names the branch, its owner and the
step it is at. Otherwise it is `ready` when every task it is blocked by is done, and `blocked`
when one is not. Git answers all of it; nothing records it. The script's header lists the rules
for the step.

## What Scout does not do

- **Write acceptance criteria.** They are Sparkle's definition of done and get their own home in
  Phase 98. Until then a `fast` task's criteria are written when it starts (`/sparkle:task`), and
  a `full` task's by `/sparkle:plan`.
- **Pick a level.** There are none.
- **Run tasks in parallel.** The graph gives an order, not a scheduler.
