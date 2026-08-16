# Level 1 Reflection: Quick Bug Fix

## Workflow

Quick review with minimal documentation.

## Steps

1. **Review the Fix**
   - What was the issue?
   - How was it resolved?
   - Was the fix verified?

2. **Document Solution**
   - Update `.sparkle/tasks/<slug>.md` (in the active task-branch checkout; commit to that branch) with:
     - Issue description
     - Solution description
     - Files changed

3. **Quick Lessons** (optional, max 1-2)
   - Anything learned that applies to future tasks?
   - Could this be prevented in future?
   - **Format for extraction**: Use the Extractable Learnings format from the Reflection Agent methodology:
     `- **[category]** ([scope hint]): [1-line actionable directive]`
   - Only extract if the learning is genuinely reusable — most Level 1 tasks won't produce learnings
   - Same bar for **Technical Debt & Future Work**: a one-file bug fix rarely reveals a
     missing seam, and "None — no structural observations this task." is the expected answer.
     `/sparkle:archive` promotes what you write there to `roadmap/`, so a filler item becomes
     a roadmap item nobody wanted.

4. **Ecosystem Notes** (optional)
   - Did any command/tool not work as expected?
   - Any friction in the workflow?
   - Brief note if something could be improved

## Task Entry Update

Update this section in `.sparkle/tasks/<slug>.md`:

```markdown
## Completed Bug Fixes
- [X] [Level 1] Fixed: [Bug description]
  - Issue: [What was wrong]
  - Solution: [How it was fixed]
  - Files: [Changed files]
  - Completed: YYYY-MM-DD
  - Ecosystem Note: [Optional: any friction or improvement ideas]
```

## Checkpoint

```
✓ LEVEL 1 REFLECTION COMPLETE
- tasks/<slug>.md updated? [YES/NO]
- Solution documented? [YES/NO]
- Ecosystem issues noted? [YES/NO/N/A]

→ Task Complete. Use /sparkle:task for quick tasks, or /sparkle:roadmap for features.
```

## Note on Ecosystem Suggestions

For Level 1 tasks, ecosystem evaluation is lightweight. Only note issues if:
- A command didn't work as expected
- The workflow felt unnecessarily complex for a simple fix
- A tool was missing or limited

Do NOT implement changes. Just note them for future consideration.