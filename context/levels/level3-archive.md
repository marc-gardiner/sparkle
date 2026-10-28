# Level 3 Archive: Feature Archive

Archiving is **recommended** for Level 3 tasks.

## Purpose

- Preserve feature documentation
- Link related documents
- Enable future reference

## Archive Steps

### 1. Consolidate Documents
Gather all related docs (read from the feature branch tip via `git show`):
- Plan from `tasks/<slug>.md`
- Creative docs: `.sparkle/creative/<slug>-*.md`
- Reflection: `.sparkle/reflection/<slug>-reflection.md`
- Implementation timeline from `git log <pr_target>..feature/<slug>`
  (the feature base ref; collapsed, == `<metadata_branch>`; git history is the
  v2 timeline — there is no narrative progress log)

### 2. Create Archive Summary
Create comprehensive summary with links.

### 3. Update Roadmap (if linked)
If the task is linked to a roadmap feature:
- Edit `.sparkle/roadmap/<feat-slug>.md` — `roadmap/**` is **Core State** (see `ship.md`'s `land.archive` § Route Bookkeeping by Taxonomy Bucket)
- Mark this task complete in `linked_tasks`
- If all linked tasks are complete, set the feature's `status` to `completed`
- Routing: rides the feature branch + PR when collapsed (`pr_target == metadata_branch`); routes to `chore/sparkle-admin` → `metadata_branch` when split

### 4. Update Sparkle files
- Mark task COMPLETE in the `tasks/<slug>.md` header and close its `land.*` ledger nodes — on the
  feature branch, so COMPLETE lands on `metadata_branch` via the PR
  (no registry file: the registry is `git ls-tree <metadata_branch> .sparkle/tasks/`)

## Archive Template

Create `.sparkle/completed/<slug>-closeout.md`:

```markdown
# Archive: [Feature Name]

## Metadata
- Task: <slug>
- Complexity: Level 3
- Started: YYYY-MM-DD
- Completed: YYYY-MM-DD
- Roadmap Link: [<feat-slug> or None]

## Summary
[What the feature accomplishes and why it was needed]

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
[Summary of creative phase decisions]

Reference: `.sparkle/creative/<slug>-[feature].md`

## Testing
- Unit tests: [Count] added/modified
- Integration tests: [Count] added/modified
- All tests passing: ✅

## Files Changed
- `path/to/file1.ts` - [Description]
- `path/to/file2.ts` - [Description]

## Lessons Learned
[Key takeaways from reflection]

Reference: `.sparkle/reflection/<slug>-reflection.md`

## References
- Reflection: `.sparkle/reflection/<slug>-reflection.md`
- Creative: `.sparkle/creative/<slug>-[feature].md`

## Follow-up
[Any follow-up tasks or considerations]
```

## Checkpoint

```
✓ LEVEL 3 ARCHIVE COMPLETE
- Documents consolidated? [YES/NO]
- Archive summary created? [YES/NO]
- Roadmap feature file updated (if linked)? [YES/NO]
- tasks/<slug>.md status COMPLETE (on the feature branch)? [YES/NO]
- PR to pr_target opened or extended? [YES/NO]

→ Next likely: merge the PR, then /sparkle:task or /sparkle:plan for the next item.
```