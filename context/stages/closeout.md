# Closing Out One Task

`/sparkle:close` loads this. Every task gets a close-out document, whatever steps it kept: the file
`.sparkle/completed/<slug>-closeout.md` reaching the metadata branch is what marks the task `done`
in its feature's graph (`scripts/scout-ready.sh`). No close-out, and the tasks waiting on this one
stay blocked. For a small task that dropped `spec` the document can be a few lines — the usage lines, Summary,
Files Changed, and Testing — but it must exist, under exactly that name.

## Close-out Steps

### 1. Consolidate Documents
Gather all related docs (read from the feature branch tip via `git show`):
- Plan from `tasks/<slug>.md`
- Design docs: `.sparkle/design/<slug>-*.md`
- Capture: `.sparkle/reflection/<slug>-capture.md` (and `<slug>-reflection.md` if `/sparkle:reflect` was run)
- Implementation timeline from `git log <pr_target>..<type>/<slug>`
  (the feature base ref; collapsed, == `<metadata_branch>`; git history is the
  v2 timeline — there is no narrative progress log)

### 2. Write the Close-out
Write the close-out below, with links.

**The usage lines record how the task was done** (ROADMAP.md Phase 97): the models that ran, the
tokens used, and Scout's estimate beside them. Run, from the task's worktree or checkout, against
the feature file as it is on `<metadata_branch>` (the graph lives there; a feature branch may not
carry it):

```bash
GRAPH=$(mktemp "${TMPDIR:-/tmp}/sparkle-graph.XXXXXX")
git show "$(git rev-parse <metadata_branch>)":.sparkle/roadmap/<feat-slug>.md > "$GRAPH"
bash ${CLAUDE_PLUGIN_ROOT}/scripts/closeout-usage.sh <slug> "$GRAPH"
```

The branch is turned into a commit id first, here and below: Git Bash rewrites an argument shaped
like `fix/x:.sparkle/y` (a slash before the colon) as a Windows path list before git sees it, and
`git show` then finds no such revision. A commit id has no slash.

Paste its six lines into `## Metadata` exactly as printed. Do not round, edit or fill them in by
hand: the tokens are read from the session transcripts and Scout's numbers from the graph, and a
number the model writes about its own work proves nothing. `unknown` is an answer; leave it. The
`Tokens source` line says which sessions were counted and what is left out (other clones, a session
that dispatched no agent for this task, the rest of this session). `scripts/scout-ready.sh` reads
`Models` and `Tokens used` back for the plan view, and `scripts/scout-misses.sh` reads the other
four back for the overrun warning and for Scout's next report.

**Then check the task for an overrun** (a task close-out, not a phase close-out), once the file is
written:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-misses.sh --ref <metadata_branch> --closeout <path to <slug>-closeout.md>
```

Copy its `Overrun check:` lines into the close's report unchanged. It warns and the close carries
on, whatever it says.

**The learned-rules line** (ROADMAP.md Phase 88): after rule extraction, count the learned rules by
`kind` in the checkout where you consolidated them, against the metadata branch as it was before:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/learned-rules-ratio.sh --base <metadata_branch>      <coreStateCheckout>/.sparkle/agent-rules/_learned
```

Paste its one `- Learned rules:` line into `## Metadata` under the usage lines, exactly as
printed. Its last two numbers, checks landed and rules retired for a check, are read from
`superseded_by: check:<path>`, which no Sparkle step sets yet, so they are 0 for now. The line
says so; do not fill them from anywhere else.

**The Sparkle findings file** (ROADMAP.md Phase 55): what this task says about Sparkle itself — a
guard that failed, a fix loop, an agent dispatched again, a kept step with no agent on record, a
Scout miss — read from records, each line stamped with the Sparkle version. Write it once the
close-out exists, beside it:

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-task.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
TASK="$TASKDIR/<slug>.md"
git show "$(git rev-parse <task-branch>)":.sparkle/tasks/<slug>.md > "$TASK"
bash ${CLAUDE_PLUGIN_ROOT}/scripts/sparkle-findings.sh --root <task worktree or checkout>      --ref <metadata_branch> --closeout <coreStateCheckout>/.sparkle/completed/<slug>-closeout.md      <slug> "$TASK"      > <coreStateCheckout>/.sparkle/completed/<slug>-sparkle-findings.md
```

Commit the file as printed, with the close-out. A task with no findings gets a file with a
`- none` line, so a collector can tell "nothing found" from "never run". Copy the script's
stderr line (`sparkle-findings: <n> finding(s) ...`) into the close's report. Nothing is sent
anywhere: a human decides whether a finding reaches the Sparkle repo.

Who shipped it and when are not written here: they are the author and date of the commit that lands
the close-out.

### 3. Update the Feature's Status
The task file's `feature:` names its feature. Nothing in the graph is edited to mark this task done —
the close-out document does that. Only the feature's `status` changes:
- Run `scripts/scout-ready.sh` on `.sparkle/roadmap/<feat-slug>.md`, counting this task as done
- First task to land → set the feature's `status` to `in_progress`; every task done → `complete`
- `roadmap/**` is **Core State** (see `close.md` § Route Bookkeeping by Taxonomy Bucket):
  it rides the feature branch + PR when collapsed (`pr_target == metadata_branch`); routes to
  `chore/sparkle-admin` → `metadata_branch` when split

### 4. Update Sparkle files
- Mark task COMPLETE in the `tasks/<slug>.md` header — on the feature branch, so COMPLETE lands on `metadata_branch` via the PR
  (no registry file: the registry is `git ls-tree <metadata_branch> .sparkle/tasks/`)

## Close-out Template

Create `.sparkle/completed/<slug>-closeout.md`:

```markdown
# Close-out: [Task Goal]

## Metadata
- Task: <slug>
- Feature: <feat-slug>
- Started: YYYY-MM-DD
- Completed: YYYY-MM-DD
- Models: <from scripts/closeout-usage.sh — paste its six lines here, unchanged>
- Tokens used: …
- Peak context: …
- Scout estimate: …
- Scout measured: …
- Tokens source: …
- Learned rules: <from scripts/learned-rules-ratio.sh — its one line, unchanged>

## Summary
[What the task accomplished and why it was needed]

## Requirements
### Original Requirements
- [Requirement 1]
- [Requirement 2]

### Success Criteria
- [✓] Criterion 1
- [✓] Criterion 2

## Implementation
### Approach
[High-level description of implementation approach]

### Key Components
1. **[Component 1]**
   - Purpose: [Description]
   - Files: [List]

2. **[Component 2]**
   ...

### Design Decisions
[Summary of design decisions, if a design task fed this one]

Reference: `.sparkle/design/<slug>-[feature].md`

## Testing
- Unit tests: [Count] added/modified
- Integration tests: [Count] added/modified
- All tests passing: ✅

## Files Changed
- `path/to/file1.ts` - [Description]
- `path/to/file2.ts` - [Description]

## Lessons Learned
[Key takeaways from the capture]

Reference: `.sparkle/reflection/<slug>-capture.md`

## References
- Capture: `.sparkle/reflection/<slug>-capture.md`
- Design: `.sparkle/design/<slug>-[feature].md`

## Follow-up
[Any follow-up tasks or considerations]
```

## Checkpoint

```
✓ CLOSE-OUT COMPLETE
- Documents consolidated? [YES/NO]
- completed/<slug>-closeout.md written? [YES/NO]
- Usage lines pasted from scripts/closeout-usage.sh, unchanged? [YES/NO]
- Overrun check lines from scripts/scout-misses.sh copied to the report? [YES/NO]
- Learned rules line pasted from scripts/learned-rules-ratio.sh, unchanged? [YES/NO]
- completed/<slug>-sparkle-findings.md written by scripts/sparkle-findings.sh? [YES/NO]
- Feature status updated? [YES/NO]
- tasks/<slug>.md status COMPLETE (on the feature branch)? [YES/NO]
- PR to pr_target opened or extended? [YES/NO]

→ Next likely: merge the PR, then /sparkle:go for the next ready task.
```