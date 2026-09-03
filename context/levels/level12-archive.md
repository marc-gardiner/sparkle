# Level 1-2 Archive: Simple Tasks

Archiving is **optional** for Level 1-2 tasks.

## When to Archive

Archive if:
- Solution is reusable
- Lesson is important to preserve
- Task relates to broader initiative

## Quick Archive Steps

1. **Create Summary**
   - Brief task description
   - Solution summary
   - Files changed

2. **Mark task COMPLETE**
   - Update `tasks/<slug>.md` header status to COMPLETE
   - Close the remaining `land.*` nodes on the task file's ledger
   - `tasks/<slug>.md` is **Work-Specific** → the COMPLETE marker rides the
     feature/task branch to `pr_target` via the PR (collapsed, `pr_target ==
     metadata_branch`). The `completed/<slug>-closeout.md` doc below is **Core State**
     → `metadata_branch` (via `chore/sparkle-admin` when split; rides the branch when
     collapsed — see `${CLAUDE_PLUGIN_ROOT}/commands/ship.md`'s `land.archive` §
     Route Bookkeeping by Taxonomy Bucket). Completion
     is recorded by the archive entry on `metadata_branch`, not the task-file marker.

## Archive Template

Create `.sparkle/completed/<slug>-closeout.md`:

```markdown
# Archive: [Task Name]

## Metadata
- Task: <slug>
- Complexity: Level [1/2]
- Completed: YYYY-MM-DD

## Summary
[Brief description of what was done]

## Solution
[How the issue was resolved / enhancement implemented]

## Files Changed
- `file1.ts` - [Changes]
- `file2.ts` - [Changes]

## Notes
[Any important notes for future reference]
```

## Checkpoint

```
✓ LEVEL 1-2 ARCHIVE COMPLETE
- Archive summary created? [YES/NO]
- tasks/<slug>.md status COMPLETE (on the feature branch)? [YES/NO]
- PR to pr_target opened or extended? [YES/NO]

→ Next likely: merge the PR, then /sparkle:task or /sparkle:plan for the next item.
```