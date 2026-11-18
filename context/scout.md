# Scout — split a request into a graph of session-sized tasks

Scout is the first step for every request. It reads the real code, splits
the request into tasks that each fit in one session, measures each one, and writes the result
as a graph in the roadmap feature file. A human reviews, edits and approves the graph; every
later session reads its own task from it. There are no complexity levels: what a task needs is
read off the measurements and fields Scout records.

Three commands run this step, and only these three:

| Command | When | What it hands Scout |
|---|---|---|
| `/sparkle:spec` | after the feature spec is approved | the approved feature spec, with its `success_criteria:` list |
| `/sparkle:build "<request>"` | a new request | the request text |
| `/sparkle:roadmap feature create` | a feature added to the roadmap | the feature description (no success criteria) |

A one-file fix is not exempt: it becomes a graph of one task. That is the point — the same
measurement decides that it is small. A graph of one task that drops no quality step and keeps
`verify` has nothing left for a human to approve, so it is saved without a question and the human is shown the steps
(`§ Approval`); nothing else about it is special.

When a feature spec called Scout, its file has a `success_criteria:` list (`SC-1`, `SC-2`, ...).
Scout then writes `covers:` for every task, and every criterion in the list must be covered by
some task (the `criteria` check, see "Covers" below). A request with no feature spec has no list, and every task
carries `covers: []`.

Scout writes no task file. A task file is written when that task's session starts
(intake, `/sparkle:build <task-slug>` or `/sparkle:spec <task-slug>`), from its entry in the graph.

## The steps

### Trace (the model half)

Ask for the scouting report first:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-misses.sh --ref <metadata_branch>
```

It prints earlier tasks that missed their budget or their estimate, as numbers with their own
instructions, or nothing. On exit 2 carry on with no report: the report is context, not a gate.

Then ask for the structure report:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-structure.sh --ref <metadata_branch>
```

It prints the files earlier close-outs marked as strained (a hotspot streak in the futures ledger,
and the proposed roadmap items that name them), with their own instructions, or nothing. With no
futures ledger it prints nothing. On exit 2 carry on with no report, as above.

Dispatch the Scout agent, then wait for its completion notification (`context/subagent-dispatch.md`):

```
- subagent_type: "sparkle:scout-agent"
- description: "OM · Scout <feat-slug>"
- prompt: the request (or approved feature spec / feature description), the feat-slug, the
          discovery projection, the scouting report, then the structure report, last and
          unchanged, as the two scripts printed them. Add nothing else: the agent reads the
          code itself.
```

It returns a proposed split: per task a slug, its type (the kind of change: `feat`, `fix`, `docs` ...), a one-line goal, the success criteria it covers
(when the file has a list), the files it touches, `blocked_by`, the open design questions it found, its estimate of the session's context use, and
the steps it keeps and the steps it drops, each drop with a reason. When its prompt carried a
structure report, it also returns its `structure:` call lines, one per strained file a task
changes; keep them for the approval. It writes nothing.

### Measure (the script half)

For every proposed task, run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-measure.sh <file>...
```

Copy the `total` line's three numbers into `measured_tokens`, `dependents` and
`covering_tests`. **Copy, never type.** The gate re-runs the script and fails any number that
does not match. The script counts a test by file name, and also when a test names the file's own
folder path (src/auth for src/auth/login.ts); docs (markdown files) are not dependents.

When it also prints a `large` line, one of the task's files is more than half its measured
tokens. Keep that line for the approval table (`§ Approval`).

Then, for the same files:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-structure.sh --ref <metadata_branch> <file>...
```

It prints `structure: <file> | <reading>` for each of the task's files that is over the line or
import limit now or in a hotspot streak, and `item: <file> | <kind> | <roadmap file>` for each
proposed roadmap item that names one; with no futures ledger it prints nothing. Keep the
`structure:` lines for the STRUCTURE block (`§ Approval`); the block does not show the `item:`
lines. This is a reading: no graph field records it and the gate does not read it. On exit 2
carry on without it.

### Assign

| Field | Rule |
|---|---|
| `model`, `effort` | read them off `context/model-map.md`, using the numbers from Scout's measure step and the agent's estimate |
| `covers` | the success criteria the task delivers, from the file's `success_criteria:` list. See "Covers" below |
| `steps`, `dropped` | the agent's lists, checked by the gate (`§ Write the graph and gate it`). Every step starts kept; see "Steps" below |
| `type` | the agent's, checked by the gate's `values` check against TYPE VALUES in `taxonomy://SCOUT_TASK_FIELDS`. It names the task's branch, `<type>/<slug>`, and its PR title's type, `<type>: …` or `<type>(<scope>): …` with the project's own scope (`context/pr-conventions.md § Titles`) |
| `est_context_tokens` | the agent's estimate, never below `measured_tokens` |
| `repro` | optional: the failing tests the agent named, for a task that drops `spec` because a failing test defines done (see "Steps") |

There is no `route` field. Which command starts a task
is read from `steps`: a task that keeps `spec` starts at `/sparkle:spec`, and one that drops it
starts at `/sparkle:build`. A graph that still carries a `route` line fails the gate (the `fields` check, unknown
field).

An open design question becomes **its own task** ahead of the tasks it blocks. It keeps `spec`
and `close`, and drops `build` and `verify` with the reason `a decision, no code`
(`steps: [spec, close]`, `dropped: [build: a decision, no code; verify: a decision, no code]`).
Its `type` is `docs`, and its `files` are the design record it will write
(`.sparkle/design/<slug>-<design-type>.md`). It starts
with `/sparkle:spec <slug>`, whose options stage records the decision.
The tasks that depend on the answer list it in `blocked_by`, so none of them can start until the
design task's close-out lands. When a request leaves several rulings open between its fixes (a
remediation document, say), they go in one such task, ahead of the fixes that need them.

#### Covers

`covers` is a required field on every task: an inline list of criterion ids, such as
`[SC-1, SC-2]`, placed right after `goal`. When the file has a `success_criteria:` list, every id
in it must be in some task's `covers`, and no task may name an id that is not in the list (the `criteria` check).
Scout makes the list covered by assigning each criterion to the task that delivers it; a design
task covers the criterion its decision unblocks, or none. `covers: []` is legal only when the
file has no `success_criteria:` list. Scout never edits that list: it is the human's, approved
with the feature spec.

#### Steps

The closed set (`taxonomy://SCOUT_TASK_FIELDS`, so the gate and this page cannot disagree):
`spec`, `build`, `verify`, `close`, and build's four quality steps, `tests-first`,
`verifier`, `standards`, `adversarial`. Each task keeps a step (it is in `steps`) or drops it (it
is in `dropped`, as `step: one-line reason`). A step in neither is a step dropped without a word,
and the gate fails it.

- **Everything stays unless Scout can say why it goes.** A step Scout cannot justify dropping
  stays in. There is no menu of plan patterns: Scout derives the list from the task.
- **The quality steps are the default for every implementation.** They are what proves the work.
  Dropping one is a stated exception, and the human approves it in its own marked row (`§ Approval`), not
  as a side effect of the task being small. They are parts of `build`: a task that drops `build`
  drops them with it, and `build`'s reason covers them.
- **When `spec` is dropped.** A task with no open design question drops it for one of two
  reasons, and every other task keeps it:
  - "touches at most 3 files": the old Level 1 line, kept so `/sparkle:build`'s direct path does
    not move. The gate does not count the files.
  - "a failing test defines done": the task names at least one existing test that fails today
    and will pass when the task is done, in its `repro:` field. The gate's `repro` check fails this reason
    when `repro:` names no test, or when the task drops `tests-first`, because
    `scripts/commit-guard.sh`'s `tests-proven` check is what proves the test failed before the fix and passed after
    it, and `tests-proven` asks only a task that keeps `tests-first`. A task that keeps `spec` may name a
    `repro:` too.

  A task dropped for the second reason keeps all four quality steps. A passing repro shows the
  bug is gone, not that the fix is whole: a fix can pass its repro and still leave half of it a
  no-op, which only the quality steps are left to catch.
- **A bug fix is `type: fix`.** No other field marks one.
- **`steps` is what the task is meant to run, and `/sparkle:build` runs it for a task that drops
  `spec`.** It dispatches the agent for each quality step the task keeps, and
  `scripts/commit-guard.sh`'s `workers-dispatched` check refuses the commit when a kept step has no dispatch recorded. It
  reads `dropped` for this, so a quality step is skipped only if it is dropped with a reason. A
  record of dispatches is not a record of what each agent decided; the verifier's verdict, the
  standards findings and the adversarial log are what show that.

### Write the graph and gate it

Write the `tasks:` list into `.sparkle/roadmap/<feat-slug>.md` (shape below), creating the file
if this is a new feature. When a feature spec handed you its success criteria, write them first,
word for word, as the `success_criteria:` block ahead of `tasks:`.

Also write `max_parallel: N` beside them: how many of the plan's tasks may be built at the same
time (see "The graph file"). The agent's `parallel:` line is its first answer; the signals use
the measure step's numbers, so check it against them. Recommend N from numbers Scout already has, and
keep the reason for the gate in the approval:

- **Runs alone:** a task with any signal in `context/model-map.md` (many callers, callers with no
  tests, a long session) or a design question. A mistake in it spreads far or is not caught, so
  nothing else is built while it runs.
- **May share a slot:** every other task. N is the size of the biggest set of those tasks that can
  be ready at the same time: no `blocked_by` chain between any two, and no two sharing a file in
  the sense of "Which task is next" (the same path, a dependency manifest or lockfile, a
  migrations file). With fewer than two such tasks, N is 1.

Then:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-graph-check.sh .sparkle/roadmap/<feat-slug>.md
```

A value that starts with a backtick, `@`, `%`, `!`, `&`, `*`, `|` or `>` goes in double quotes
(`goal: "@mention support"`): a YAML parser fails the file on an unquoted one, and the gate's `shape` check
refuses it for that reason.

Run it here, when Scout writes or changes `tasks:`, and nowhere else: the `measured` check compares the measured
numbers with the code as it is now, and once a task has started, its files have moved.
`/sparkle:close` sets the file's `status` line and does not run the gate.

Exit 1 means fix and re-run; never show a failing graph to the human, and never save one. Exit 2
is a setup or usage problem the graph cannot fix: print the script's line and stop. When it says
`origin/HEAD is not set`, the fix it names, `git remote set-head origin --auto`, is the human's to
run. The budgets the `budget` check uses come from the default branch's `sparkle-config.md`, not the working tree's
(`docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD`); the gate's `budgets` line says where. An over-budget task (the `budget` check)
is split into two tasks and both are re-measured. A dropped step with no reason (the `reason` and `quality-reason` checks), a
step in neither list (the `accounted` check), a dropped `close` (also `accounted`: every task ends at close) are fixed the same way. There is no override flag.

The `quality` check is the one failure the graph cannot fix: the project's `.sparkle/quality.md` fails its own
check, most often because it enforces a dimension nothing checks yet (quality-topology-check's `enforce` check). The `quality` check checks the copy on
the default branch (`origin/HEAD`), not the working tree's (`docs/quality-programme-design.md § Scout's quality check reads`); the gate's `quality` line says which. Do not edit `quality.md`; print "The project's quality.md fails its own check, so Scout cannot save a graph. [QUALITY CHECK FAILS]", the `quality` lines, and "Fix: correct .sparkle/quality.md through a pull request to the default branch, then run Scout again", and
stop. The topology is the human's to change, and a change counts once it is merged.

On a pass the gate also prints one `note  DROPPED QUALITY STEP  <task>  <step>  <reason>` line
for every quality step a task drops. Copy those lines into the approval table; do not retype them.
It prints a `parallel` line with the `max_parallel` it read (`parallel`: a positive whole number, absent
is 1), then one `approval` line, `approval  silent` or `approval  required`, which the approval step obeys.

### Approval (the one human gate)

When Scout's trace printed a scouting report, show it above the graph, unchanged: the human is
approving estimates that were weighed against it.

The gate's last line before the verdict says whether there is anything for a human to approve. It is the script's answer, not a judgment:

- **`approval  silent`** — the graph is one task, drops no quality step (dropping `build` drops them
  with it, so that does not count as silent) and keeps `verify`. Save it without asking. The human is still shown what
  will run: the same table as below, then `Quality steps dropped: none.`, the STRUCTURE block
  when there is one, and the line
  `Saved without a question: one task, every quality step kept. Say so if you want a step changed.`
  The steps Scout dropped that are not quality steps (`spec`, each with its reason) are in
  the table; they are what lets a small fix start at `/sparkle:build`. The human may still edit; an edit
  that drops a quality step or `verify`, or sets `max_parallel` above 1, makes the gate print
  `approval  required`, and the rest of this page applies.
- **`approval  required`** — more than one task, or a quality step is dropped, or `verify` is
  dropped, or `max_parallel` is above 1 (several tasks at once is the human's to allow, even when
  nothing else needs a question). Ask, as follows.

Show the graph as a table — slug, type, goal, covers, blocked by, steps dropped (each with its reason), files,
measured tokens, estimate — and ask for approval. Where the measure step printed a `large` line for a task, mark
its measured tokens with the file and its share (`310000, mostly openapi/api.yaml (97%)`): the
task's size, and so perhaps its model, comes from one file it may only edit a little, and the
human can lower `model` or `effort` here. Under it, show the `max_parallel` Scout chose
and why, in one line, and name the tasks that run alone with the signal that put each there:
`max_parallel: 2 — add-footer-links and add-search share no file and have no signal; add-login-form
has 12 callers with no tests, so run it on its own`. The human may set it to 1 for close
steering. `scripts/scout-ready.sh` only caps the `together` lines at N: it does not know which
tasks run alone, so the human starts those when nothing else is running. Then show the quality steps the graph drops, in
their own block under it, copied from the gate's `note` lines:

```
QUALITY STEPS DROPPED — approving this graph approves each of these

| task          | quality step dropped | reason                           |
|---------------|----------------------|----------------------------------|
| login-form    | adversarial          | a rename, nothing to mutate      |
```

With none, print `Quality steps dropped: none.` so the human can see there are none. The same
approval covers both: one gate, not a second one for quality steps. The marked
block is what keeps a dropped quality step from being approved by accident.

A dropped `verify` gets its own marked line under it, copied from the gate's
`note  DROPPED VERIFY` line, because `/sparkle:close` accepts this reason in place of a verify
report (`scripts/step-dropped.sh`). With none, print nothing:

```
VERIFY DROPPED — approving this graph means /sparkle:close will not ask for a verify report

| task          | reason                           |
|---------------|----------------------------------|
| docs-only-fix | docs only, nothing to run        |
```

When the measure step kept a `structure:` line for any task, show the files this plan changes that
are already strained in their own marked block under those, one row per task and file, before
the question. With none, print nothing:

```
STRUCTURE — files this plan changes that are already strained (a reading, not a gate)

| task        | file                   | reading                                     | Scout's call                          |
|-------------|------------------------|---------------------------------------------|---------------------------------------|
| add-export  | src/reports/builder.ts | 640 lines (limit 500); 3 close-outs running | make room first: split-report-builder |
| fix-totals  | src/reports/builder.ts | 640 lines (limit 500); 3 close-outs running | not split: adds one guard clause      |
```

Copy the reading from the script's `structure:` line; never type it. The call is the agent's
`structure:` call line for that file and task, `make room first: <slug>` or
`not split: <reason>`; a file the agent made no call on (the measure step found it, the report
did not) reads `no call`. The block is a reading, not a gate: it never fails the graph, adds no
graph field and asks no question of its own, so a graph the gate marks `approval  silent` is
still saved without one.

The human may edit any field, and dropping or restoring a step is an edit like any other. After
an edit, re-run the measure step for any task whose `files` changed, then the graph-writing step. Do not continue until the human
approves and the gate passes.

With no one to ask (a headless `claude -p` run) and `approval  required`, end the reply with the table, the marked blocks,
then the STRUCTURE block when there is one, and a line that starts `DECISION_NEEDED: approve Scout graph` (add
` — includes dropped quality steps: <task>:<step>, ...` when there are any, and
` — drops verify: <task>` for each task that does, and ` — max_parallel: <n>` when it is above 1), and stop. The caller
answers in the next turn — the benchmark harness does this from a declared resolution. Never
treat silence as approval.

A wrong split costs every task after it, which is why this is the gate and there is no second
one per task.

### Commit

The feature file is Core State, and it belongs to no one task: every task in the graph reads it,
and each task has its own `<type>/<slug>` branch. So it is written through the rolling `sparkle/admin` PR
(`commands/roadmap.md` § Admin Write Path), whichever command ran Scout, along with the
feature's line in `.sparkle/roadmap/versions/next.md` for a new feature. A missing `next.md` takes
the shape of the `version create` block in `commands/roadmap.md` § Create Version. One commit:

```
roadmap(<feat-slug>): Scout graph — <n> task(s)
```

Until that admin PR merges, the graph is on the `sparkle/admin` tip and not yet on
`<metadata_branch>`. Every reader falls back to that tip, the way `/sparkle:spec` already
resolves a feature slug.

Then tell the human what is next — the first task with nothing blocking it — and the command
that starts it (`/sparkle:go` prints the same thing later):

- the task drops `spec` → `/sparkle:build <task-slug>`
- the task keeps `spec` → `/sparkle:spec <task-slug>`

`/sparkle:build "<request>"` whose graph is a single task that drops `spec` carries straight on
into that task, so a one-file fix is still one command.

## The graph file

```yaml
---
version: next
status: planned
priority: medium
created: 2026-10-29
success_criteria:
  - SC-1: A visitor can sign in with email and password
  - SC-2: A wrong password shows one error and keeps the email typed
max_parallel: 1
tasks:
  - slug: add-login-form
    type: feat
    goal: A visitor can sign in with email and password
    covers: [SC-1, SC-2]
    blocked_by: []
    steps: [spec, build, tests-first, verifier, standards, adversarial, verify, close]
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

`success_criteria:` is written by the feature spec and is absent from a feature with none. Every
task field above is required, `repro` is the one optional field, and the closed set is
`taxonomy://SCOUT_TASK_FIELDS`. Lists are inline `[a, b]`; values may not span lines.

`max_parallel` is a column-0 key beside `tasks:`, not a task field. It says how many tasks may be
built at the same time: a positive whole number, written once (the `parallel` check). Absent means 1, one task at
a time, so a graph written before the key existed keeps the behaviour it had. Scout recommends it
at the graph-writing step, and the human edits it at the approval like a task's `model` and `effort`. `scripts/scout-ready.sh`
counts the tasks already in progress against it: a `together` group never holds more than N minus
those, and there is none at 1.

`dropped` is a list of `step: reason` entries joined by `;`, not `,`, because a reason may
contain commas (it may not contain `;` or end in `]`). A task that drops steps looks like this:

```yaml
    covers: []
    steps: [build, tests-first, verifier, standards, verify, close]
    dropped: [spec: touches 1 file, no new behaviour; adversarial: a rename, nothing to mutate]
```

A bug fix whose failing test already defines done:

```yaml
    type: fix
    covers: []
    steps: [build, tests-first, verifier, standards, adversarial, verify, close]
    dropped: [spec: a failing test defines done, no open design question]
    repro: [tests/Bookings/OverlapTests.cs]
```

A design-question task keeps only `spec` and `close`:

```yaml
    covers: []
    steps: [spec, close]
    dropped: [build: a decision, no code; verify: a decision, no code]
```

A one-task graph that keeps every step (`dropped: []`) is valid, and so is one that drops only `spec`. Either one gets `approval  silent` from the gate and is saved without a question (`§ Approval`).

## Which task is next

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh --ref <metadata_branch> .sparkle/roadmap/<feat-slug>.md
```

A task is `done` when its close-out document (`.sparkle/completed/<task-slug>-closeout.md`) is on the
metadata branch — that is what `/sparkle:close` writes. It is `in-progress` when a
`<type>/<slug>` branch exists for it; that row also names the branch, its owner and the
step it is at. It is `closed` when that branch also holds the task's close-out: `/sparkle:close` has run
and the task's pull request is open, so the task waits only on the merge (it is not `done`, and the
tasks it blocks stay `blocked`). Otherwise it is `ready` when every task it is blocked by is done, and `blocked`
when one is not. Git answers all of it; nothing records it. The script's header lists the rules
for the step.

The script also warns, on stderr, when two tasks that are not done share a file in their `files` and
no `blocked_by` chain orders them: run in parallel, they would collide when merged. The warning
names both tasks and the shared files. It never blocks; add a `blocked_by` between them, or run one
after the other.

Two tasks share a file when a path is in both `files` lists. Two more cases count the same, because
the paths differ but the change collides: both lists hold a dependency manifest or lockfile (the
Manifest and Lockfiles columns of `context/licence-sbom-tools.md`'s table, in any folder), or both
hold a path under a `migrations` folder (any case; EF Core's is `Migrations`). Each such task
rewrites the same dependency graph or takes the next migration number. The warning and the
`together` grouping both use this rule.

It also prints a `together` line for each set of `ready` tasks whose `files` share nothing, so those
tasks can be built at the same time. A line never names more tasks than the graph's `max_parallel`
leaves room for once the tasks already in progress are counted, and at 1 (or with none written)
there are no `together` lines. Building them one at a time is always allowed;
`docs/user-guide.md` § Running Scout's plan says how to run them in parallel and what that costs.

## What Scout does not do

- **Write success or acceptance criteria.** The feature spec writes the success criteria; a
  task's acceptance criteria are written by `/sparkle:spec` when the task keeps `spec`, and by
  `/sparkle:build` when it drops it. Scout only assigns the criteria to tasks (`covers`).
- **Pick a level.** There are none.
- **Pick a plan pattern from a menu.** It derives the steps from the task. The closed set is the
  vocabulary, not a catalogue of shapes.
- **Run tasks in parallel.** The graph gives an order, not a scheduler.
