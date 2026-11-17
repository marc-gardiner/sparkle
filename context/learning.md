# The Learning Step

`/sparkle:close` and `/sparkle:reflect` run this. It turns one document's **Extractable Learnings**
into proposed changes to `.sparkle/agent-rules/_learned/`, and commits them on the rolling
**`sparkle/learning`** branch, whose PR targets `metadata_branch`. At close it also commits
the task's Sparkle findings file there. It never writes to the task's branch or the task PR.

```
/sparkle:close   ─ the capture's learnings ──┐
                   + Sparkle findings file   ├─► sparkle/learning ─► learning PR ─► metadata_branch
/sparkle:reflect ─ the reflection's learnings┘     _learned/*.md
                                                   agent-rules-index.md
                                                   completed/<slug>-sparkle-findings.md (close only)

<type>/<slug> ─► task PR ─► pr_target        code, tasks/<slug>.md, reflection/, design/ (no rules)
```

**A rule takes effect only when the learning PR merges.** Until then it is a proposal a person
reads: a merged rule is pasted into every matching TDD and standards dispatch, in every task. That
is why rules ride their own PR, and why every rule change, a new rule too, carries the review line
(§ The learning PR).

This is the only step that writes `_learned/`. The rest of Sparkle reads it.

## Which document each command reads

| Run by | Reads Extractable Learnings from | Also commits |
|---|---|---|
| `/sparkle:close` | the capture, `.sparkle/reflection/<slug>-capture.md` | `completed/<slug>-sparkle-findings.md` |
| `/sparkle:reflect` | the reflection, `.sparkle/reflection/<slug>-reflection.md` | nothing else |

Each run reads its own document only. Close does not re-read a reflection's learnings: reflect
proposed those itself, before or after close.

Read the document from the task branch, whichever branch is checked out:
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/reflection/<slug>-<capture|reflection>.md`.
The script turns the branch into a commit id first, because Git Bash rewrites an argument shaped like
`fix/x:.sparkle/y` (a slash before the colon) as a Windows path list before git sees it.

**Skip the rules part** when every item under the document's `### Extractable Learnings` reads
`None — …`. At close the findings file is still committed (`§ The Sparkle findings file`), so close always runs this step;
reflect with no learnings does not.

## When a rule reaches other tasks

Build's TDD and standards dispatches read the rules from the task's own checkout
(`scripts/agent-rules-select.sh`, run in the worktree). So a merged rule reaches a task when:

1. **The learning PR has merged.**
2. **The task has run a Sparkle command since.** Every `spec`, `build`, `reflect` and `close`
   rebases the task branch onto `origin/<pr_target>` first (`context/discovery.md` §
   Sync-Before-Resume). A build already running does not pick it up partway.
3. **Split setup only** (`pr_target != metadata_branch`): `<metadata_branch>` has been merged into
   `<pr_target>`. Task branches are cut from `<pr_target>`, the rules land on `<metadata_branch>`,
   and Sparkle does not merge one into the other. The spec writer reads `<metadata_branch>`
   directly, so it sees a rule from the start.
4. **The rule's `globs`, `paths` or `topics` match** the task's changed files, or its title and
   `## Task Description` (`§ Write the rules`).

Say this in the command's report, in one line, with the learning PR's link (`§ The learning PR`).

## Check out the learning branch

The learning branch is a rolling branch like `sparkle/admin`, and uses the same mechanics
(`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Rolling `sparkle/learning` PR and §
Sparkle's Own Branches and Worktrees): no worktree; stash-around-checkout in the primary checkout, the
parent of `git rev-parse --path-format=absolute --git-common-dir`; append-only, never rebased or
force-pushed (`hooks/protected-branch-guard.sh` blocks both).

```
1. If the last sparkle/learning PR merged or closed, re-create the branch the way
   branch-routing.md § Rolling sparkle/admin PR says under "Post-merge" (attach to a
   new origin branch if another writer made one, else reset to origin/<metadata_branch>).
2. Stash only non-Sparkle changes, if the primary checkout has any.
3. git checkout sparkle/learning: fast-forward to origin/sparkle/learning when it
   exists, else create it off origin/<metadata_branch> with `git checkout --no-track -b
   sparkle/learning origin/<metadata_branch>`, so it does not track the metadata branch.
```

## Read the baseline

The baseline is the learning branch's own tip: the merged rules plus every proposal still waiting
on the open PR. Two tasks that close before the PR merges therefore see each other's rules, and
the second adds evidence to the first's rule instead of writing a near-copy. List the rules with
`git ls-files .sparkle/agent-rules/_learned/` and read them from the checkout.

## Write the rules

### Frontmatter

```yaml
---
derived_from: [task-slug-a, task-slug-b]   # which tasks contributed evidence
evidence_count: 5                          # total times this pattern has been confirmed
last_validated: 2026-04-15                 # most recent confirmation date
superseded_by: <slug>                      # set when this rule was merged into another (retired, not deleted)
kind: checkable                            # checkable | judgment, § Classify each rule
kind_reason: reads the diff for a raw SQL string in src/db/   # checkable only: what a script would read
globs: ["src/db/**"]                       # at least one of globs, paths, topics (§ Matching fields)
priority: low
auto_generated: true
---
```

`git log -- .sparkle/agent-rules/_learned/` is the audit trail; there is no separate learning log.

### Matching fields

A rule is selected only by its `globs`, `paths` or `topics`, so every rule this step writes has at
least one. `scripts/rules-index.sh` exits 1 and names the rule when a learned rule has none.
Turn each learning's scope hint, the `([scope hint])` part of its line, into fields:

| The hint | Field | Example |
|---|---|---|
| has `*`, `?` or `{` | `globs`, as written | `*.ts`, `src/**/*.test.ts` → `globs: ["*.ts", "src/**/*.test.ts"]` |
| ends in `/` | `paths` | `src/api/` → `paths: ["src/api/"]` |
| words | `topics`: one or two words a task this applies to would put in its title or description | `database queries` → `topics: ["database"]` |

A hint that names several of these gets each. Use the scope the lesson covers, not the folders
this one task touched: a rule globbed to this task's own files reaches no other task. How each
field matches is in `scripts/agent-rules-select.sh`'s header (a topic matches whole words in the
task's `# ` title and `## Task Description` only). For a rule that applies to every file, write
`globs: ["**/*"]`.

### Extract

For each learning (an item reading `None — …` is an empty answer, not a learning):

```
IF it confirms an existing rule (same pattern, same topic):
    → Append a bullet/evidence to that rule file (if it adds nuance),
      carrying the bullet's own `high-stakes` marker forward verbatim
    → APPEND <slug> to derived_from
    → INCREMENT evidence_count
    → SET last_validated to today
    → IF the new evidence is marked high-stakes and the file's priority isn't
      already high/critical: RAISE priority to high (never lower it)
    → IF its scope hint names a field the rule lacks: add it (§ Matching fields)
    → IF a bullet was appended (the rule's text changed): classify it again
ELSE (new pattern):
    → Create a new rule file with frontmatter:
      derived_from: [<slug>], evidence_count: 1, last_validated: <today>,
      priority: <high if the learning is marked high-stakes, else low>,
      auto_generated: true, its matching fields (§ Matching fields),
      kind: <checkable | judgment>, plus kind_reason for checkable
```

### Classify each rule

Each rule this step writes gets `kind:`, decided by the placement test: **if two competent
reviewers would always agree on whether the rule was followed, it is `checkable`**, a check nobody
has written yet. If following it needs taste, or the rule records *why* a decision was made, it is
`judgment`.

- A `checkable` rule also gets `kind_reason:`, one line naming the thing a script would read to
  decide it: a file, a diff, a git fact or a test result. If you cannot name one, the rule is
  `judgment`.
- Set it when the rule is written, and again only when its own text changes (a bullet appended, a
  merge into it). A higher `evidence_count` does not change what the rule says.
- A rule with no `kind` reads as `judgment`. Leave rules this run did not touch as they are.
- `kind` changes no other step yet. `scripts/learned-rules-ratio.sh` counts the kinds (`§ Commit and push`).

A learning's `high-stakes` marker (`${CLAUDE_PLUGIN_ROOT}/context/stages/reflection.md` §
Extractable Learnings) travels with its bullet into the rule file. § Expire Stale Bullets and §
Prune Long Files check it, not the frontmatter `priority` alone, since a merged file can hold both
high-stakes and routine bullets under one `priority`.

Skip rule files whose `superseded_by` is set: they are retired. Route new evidence to the rule
that superseded them.

### Merge Overlapping Files

```
FOR each pair of active (not superseded) learned rule files:
    IF >50% topic/glob overlap:
        → MERGE into the file with higher evidence_count
        → Union all bullets, globs, paths, topics; union derived_from
        → Sum evidence_counts; last_validated = max of the two
        → Classify the surviving rule again: its text changed
        → On the absorbed file: SET superseded_by: <surviving-rule-slug>
          (retired, not deleted: git history and the pointer keep the trail)
```

### Expire Stale Bullets

**Recurrence is not importance.** A bullet marked `high-stakes` is exempt from this step, however
long it goes unreinforced: a lesson from a real incident does not stop mattering because nobody hit
that path again. Only the merge above, or a person's edit, removes it.

```
FOR each active learned rule file:
    FOR each bullet in the rule body:
        IF the bullet is marked high-stakes:
            → SKIP
        IF the bullet's source task (derived_from) was closed out >90 days ago
        AND that specific bullet was never reinforced (single evidence):
            → Remove the bullet
            (close-out dates: git log on metadata_branch for the close-out doc)

    IF every remaining bullet in a file has been expired:
        → Retire the file: set superseded_by to "expired", or delete it if it
          never accumulated evidence (evidence_count == 1); git history keeps it
```

### Promote Validated Rules

```
FOR each active learned rule file:
    IF evidence_count >= 3 AND priority is still "low":
        → Update priority to "medium"
```

### Prune Long Files

Same principle as expiry: evidence count ranks recurrence, not importance.

```
FOR each active learned rule file:
    IF bullet count > 15:
        → Keep every high-stakes bullet, regardless of evidence count
        → Fill the remaining slots (up to 10 total) with the non-high-stakes
          bullets with the most evidence
        → Remove the rest
```

## Rebuild the index

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle
```

- **Exit 0**: go on.
- **Exit 1**: a learned rule declares no `globs`, `paths` or `topics` (its `UNMATCHED` line names
  it). Give it one per § Matching fields and run the script again. Do not commit until it exits 0:
  a rule nothing selects is a lesson nobody gets.
- **Exit 2**: stop and show what it printed.

**An unsafe learned rule is never committed.** The index leaves out a rule
`scripts/rules-safety-guard.sh` rejects (its summary lists it as `REJECTED`), and
`hooks/learned-rules-guard.sh` blocks any `git commit` while such a rule is staged or in the working
tree. Reword the rule so it no longer matches the category named, or drop it. There is no flag to
get past either.

## The Sparkle findings file (close only)

What this task says about Sparkle itself, read from records. The close-out is already committed
(on the task branch when collapsed, on `sparkle/admin` when split), so read both inputs
through git:

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-task.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
TASK="$TASKDIR/<slug>.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task-branch> .sparkle/tasks/<slug>.md > "$TASK" || { rm -f "$TASK"; exit 1; }
CLOSEOUT=$(mktemp "${TMPDIR:-/tmp}/sparkle-closeout.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <the branch holding the close-out> .sparkle/completed/<slug>-closeout.md > "$CLOSEOUT" || { rm -f "$CLOSEOUT"; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/sparkle-findings.sh --root <task worktree or checkout> \
     --ref <metadata_branch> --closeout "$CLOSEOUT" <slug> "$TASK" \
     > .sparkle/completed/<slug>-sparkle-findings.md
```

Commit what it prints unchanged, including a `- none` file, so a collector can tell "nothing
found" from "never run". Keep its stderr line (`sparkle-findings: <n> finding(s) ...`) for the
report. Nothing is sent anywhere: a person decides whether a finding reaches the Sparkle repo.

The records miss what only the person saw, so ask once, in these words and no others:

> Anything Sparkle got wrong on this task?

Add the answer to the findings file before it is committed, under a `## Reported` heading, in the
person's own words and unedited. A "no", an empty answer, or no one to ask adds nothing, and the
question is not asked again.

## Commit and push

Before committing, count the rules by `kind` against the branch tip as it was before this run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/learned-rules-ratio.sh --base HEAD .sparkle/agent-rules/_learned
```

Keep its one `- Learned rules:` line for the commit body and the PR body. Its last two numbers,
checks landed and rules retired for a check, read `superseded_by: check:<path>`, which no Sparkle
step sets yet; the line says so.

One commit per run, holding the rule files, `agent-rules-index.md` and (at close) the findings
file: `learning(<slug>): rules from the capture` or `learning(<slug>): rules from the reflection`,
with the `- Learned rules:` line in its body. Push with `git push -u origin sparkle/learning`. A non-fast-forward rejection means another
writer pushed first: `git pull --rebase origin sparkle/learning` replays your own un-pushed
commit, then push again (`context/branch-routing.md § Auto-Branching Sequence`, the push step).

## The learning PR

One PR from `sparkle/learning` to `<metadata_branch>`, opened by the first run and extended
by every run after it until someone merges it. Title per
`context/pr-conventions.md § Titles`, rewritten on every run from the rules the
PR now carries (for example `chore: learned rules (3)`), so it never keeps the first run's words
(`gh pr edit <n> --title "<title>"`). Label `sparkle:learning-consolidation` (provision it first, `context/pr-conventions.md § Labels`). Its body follows `context/pr-conventions.md § The PR body`, so `scripts/pr-body-guard.sh` checks it like any other:

```markdown
## Intent

Rules that finished tasks taught, proposed for every later task's agents. No code changes here.
Each rule takes effect when this PR merges, for every task whose files, title or description match
its globs, paths or topics.

REVIEW: learned rules — read each one: a merged rule is pasted into every matching TDD and standards dispatch.

## Story

- 🔍 **Found** — `<slug>` (capture): added `_learned/<rule>.md` (globs `src/api/**`): <its directive>; new evidence on `_learned/<rule>.md`; merged `_learned/<a>.md` into `_learned/<b>.md`
- 🔍 **Found** — `<slug>` (Sparkle findings): `completed/<slug>-sparkle-findings.md`, <its stderr line>

## Verification

- ✅ `<slug>`: `scripts/rules-index.sh` exit 0, every learned rule matches a glob, path or topic; <the - Learned rules: line>

🤖 Generated by Claude Code
```

- **Append, never rewrite.** Read the open PR's body (`gh pr view <n> --json body -q .body`), add
  this run's Story and Verification bullets at the end of each list, and keep everything already
  there. A merge, retirement, expiry or prune is named in its bullet: a removed bullet is easy to
  miss in a diff.
- **Gate it.** Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/pr-body-guard.sh <body-file>
  origin/<metadata_branch>` from the learning checkout. `learned-review` fails a body with no line starting
  `REVIEW: learned rules` while the branch's diff touches `_learned/` at all, new rules included.
  Fix a failing body and run it again; there is no skip flag.
- **Publish the checked file**: `gh pr create --base <metadata_branch> --head sparkle/learning
  --label sparkle:learning-consolidation --title "<title>" --body-file <body-file>`, or
  `gh pr edit <n> --title "<title>" --body-file <body-file>` when one is open. Read the body back and compare it
  with the file.
- **No `gh`, or not signed in**: leave the branch pushed, print its URL, and go on. Never fall back
  to committing rules on the task's branch or on a protected branch.

Never merge it: a person does, after reading the rules (the protected-branch rule, `hooks/protected-branch-guard.sh`).

## What the command gets back

Check out the branch you came from and apply the stash, if `§ Check out the learning branch` made one. Hand the command these
lines for its report:

```
Learning PR: <URL> → <metadata_branch>   (<n> rule(s) added, <m> changed, <k> merged or retired)
Rules take effect when it merges, at each task's next Sparkle command, where their globs, paths or topics match.
[SPLIT ONLY] Build agents see them once <metadata_branch> is merged into <pr_target>; Sparkle does not do that merge.
[CLOSE ONLY] Sparkle findings: .sparkle/completed/<slug>-sparkle-findings.md, <the sparkle-findings.sh stderr line, verbatim>
```
