# Options — a stage of `/sparkle:spec`

`/sparkle:spec` loads this stage when a task has an open design decision. The `/sparkle:spec`
session does the design work itself, one decision at a time. There is no subagent: each decision
is a short exploration, the session already holds the task and the project profile, and the human
reviews the result straight away. The method for each kind of decision lives in its own lens file,
read only when that kind is picked.

## Entry

`/sparkle:spec` has already run the preflight, resolved the slug, checked out `<type>/<slug>`
and run the phase gate; this stage does not run them again.

`/sparkle:spec` hands this stage a task slug whose task file has an open design decision. The
discovery index `/sparkle:spec` already built stays in hand.

---

## The four kinds

| Decision type | Lens (read when the type is picked) | Output |
|---------------|-------------------------------------|--------|
| User Journey | `${CLAUDE_PLUGIN_ROOT}/context/spec/design-lenses/user-journey.md` | `.sparkle/design/<slug>-<feature>-user-journey.md` |
| Architecture | `${CLAUDE_PLUGIN_ROOT}/context/spec/design-lenses/architecture.md` | `.sparkle/design/<slug>-<feature>-architecture.md` |
| UI/UX | `${CLAUDE_PLUGIN_ROOT}/context/spec/design-lenses/uiux.md` | `.sparkle/design/<slug>-<feature>-uiux.md` |
| Algorithm | `${CLAUDE_PLUGIN_ROOT}/context/spec/design-lenses/algorithm.md` | `.sparkle/design/<slug>-<feature>-algorithm.md` |

These are the values of `taxonomy://DESIGN_TYPE` (`context/canonical-taxonomy.md`). Read a lens
only for a type the task file lists as pending; leave the other three unread.

Which task a design file belongs to when one slug prefixes another (`login`, `login-form`):
`${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` § Journey and design files.

## Prerequisites

- Scout has split the feature: the `<type>/<slug>` branch exists and carries the task file.
- The design decisions are in `.sparkle/tasks/<slug>.md` (read from the `<type>/<slug>` branch tip).
- At least one design decision in the task file is still pending. The phase gate checks this.

## Branch routing

Design work rides the active `<type>/<slug>` branch, with no PR yet (see
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, invariant 5). All writes (design documents,
task-file updates) happen in the task-branch checkout and are committed to `<type>/<slug>`; the PR
to `pr_target` opens later at `/sparkle:close`.

## Workflow

### Step 1: Read the task context

From the task file at the branch tip, take the task description, the design decisions it lists
(its "Design Decisions" section), and the components that need design.

### Step 2: Make the design directory

In the task-branch checkout:

```bash
mkdir -p .sparkle/design
```

### Glossary loader (skipped when there is no glossary)

Run `${CLAUDE_PLUGIN_ROOT}/context/glossary-loader.md` before the first design. For this stage:

- **Scope**: system-wide (design work may span the whole architecture).
- **Inject into**: your own working context. There is no subagent to hand it to.
- **New terms**: each design document (`.sparkle/design/<slug>-<feature>-<type>.md`), gathered
  across all of them and shown at the end of the stage.

### Step 3: Read what every kind needs

Once, before the first design:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print principles,architecture,layout,stack,personas,purpose,external-systems
```

A question with no section prints nothing: that is a gap in the profile, not an error. Read
`.sparkle/quality.md` too (it may be absent; every dimension then keeps its registry default).
Each lens names the sections it leans on. Issue the independent reads in one parallel turn
(`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

### Step 4: Design each pending decision

Take the decisions in dependency order. A User Journey for a user-facing flow goes first, because
the other decisions have to support it; an Architecture decision goes before an Algorithm that
depends on it. For each one:

1. Read its lens file (table above).
2. Follow the lens: analyse, explore 2-4 real options (not made-up weak alternatives), evaluate
   them, decide.
3. Write the design document to the path in the table, from the lens's output template. The file
   name starts with the task slug: for slug `fix-auth-null-pointer`, feature `payment`, the
   architecture file is `.sparkle/design/fix-auth-null-pointer-payment-architecture.md`.
4. The document says which option was **Chosen**, and why, with the trade-offs accepted.
5. Where a design touches code the project already has, read that code, and follow its patterns.
   A design that deviates from a profile Principle names the principle and the trade-off.

### Step 5: Check the outputs

For each document you wrote:

1. The file exists in `.sparkle/design/` in the task-branch checkout, with the slug prefix.
2. It contains a decision (`**Chosen**:` or `## Decision`).
3. It follows its lens's template.

The documents are the progress record: a decision is done when its document exists and carries a
decision, which can be checked, unlike a status line somebody had to remember to write. `git log`
on the branch is the timeline. A crash in the middle costs nothing: run `/sparkle:spec <slug>`
again and it designs the decisions that have no document yet.

### Step 6: Update the task and commit to the task branch

Update `.sparkle/tasks/<slug>.md` (in the task-branch checkout): mark the completed design
decisions in its Design Decisions section. That is what moves the item on: once no design decision
is pending, the plan view (`scripts/scout-ready.sh`, which `/sparkle:go` reads) shows the decision
recorded.

Commit and push the design documents and the task-file update on `<type>/<slug>` per the
Auto-Branching Sequence in `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (write, conventional
commit, push). This stage opens no PR; the PR opens at `/sparkle:close`.

```
git add .sparkle/design/ .sparkle/tasks/<slug>.md
git commit -m "design(<slug>): design decisions — [types]"
git push -u origin <type>/<slug>
```

---

## Completion checklist

```
<slug> · design stage done

Designs written:
- [ ] User Journey: [feature] -> [output file] (first, for a user-facing flow)
- [ ] Architecture: [component] -> [output file]
- [ ] UI/UX: [component] -> [output file]
- [ ] Algorithm: [component] -> [output file]

Checks:
- [ ] Every output file exists, with the <slug> prefix
- [ ] Every decision is documented
- [ ] A user journey defines a clear entry -> success path
- [ ] tasks/<slug>.md Design Decisions marked complete
- [ ] Design docs and task file committed and pushed on <type>/<slug>
```

Then return to `/sparkle:spec` in this same run, which carries on:

- a task that keeps `build` goes on to the Spec Writer (the task-spec stage) with the recorded
  decisions in its context;
- a design-question task (steps `[spec, close]`, build and verify dropped: "a decision, no code")
  has nothing more to specify: its work ends here, and `/sparkle:close` is next. Its close-out
  still unblocks the tasks waiting on it.

---

## Troubleshooting

**A document is incomplete:** finish it from its lens's template, in the same session.

**A decision needs revising:** edit the design document in the task-branch checkout, then commit on
`<type>/<slug>`; or redo the decision from its lens and overwrite the file.
