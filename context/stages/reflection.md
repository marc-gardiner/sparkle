# Reflecting on One Task

`/sparkle:reflect` loads this. One task is one session's worth of work, so the reflection is short:
what the task set out to do, what happened, and what the next task should do differently.

## Steps

### 1. Review the Completed Task
- Did it meet its acceptance criteria?
- Were all subtasks completed?
- Did it fit its budget? Compare Scout's `est_context_tokens` with what the session used
  (`templates/claude_telemetry.py` reports `peak_context`) — a large miss is worth one line
  saying why. Scout gets the numbers from `scripts/scout-misses.sh`, and only a person reads the why.

### 2. Document Successes
- What went well?
- What was efficient?

### 3. Document Challenges
- What was difficult?
- How was it resolved?

### 4. Extract Key Insights (max 1-3 extractable learnings)
- Technical lessons
- Process lessons
- **Extractable learnings**: Use the format from the Reflection Agent methodology:
  `- **[category]** ([scope hint]): [1-line actionable directive]`
- Only extract genuinely reusable patterns — skip task-specific details

### 5. Define Action Items
- Improvements for future
- Follow-up tasks (if any)

There is no step that rates Sparkle's own commands, context files or tools: nothing read that
rating. What Sparkle did on the task is listed from records at `/sparkle:close`
(`scripts/sparkle-findings.sh`).

## Reflection Template

Create `.sparkle/reflection/<slug>-reflection.md` (in the active feature-branch checkout; commit to that branch):

```markdown
# Reflection: [Task Name]

## Summary
[Brief overview of what was accomplished]

## What Went Well
- [Success 1]
- [Success 2]

## Challenges
- [Challenge 1]: [How resolved]
- [Challenge 2]: [How resolved]

## Lessons Learned
- [Lesson 1]
- [Lesson 2]

## Action Items
- [Action 1]
- [Action 2]
```

## Update the Task File

Mark reflection complete in `.sparkle/tasks/<slug>.md` (on the feature branch) and reference the reflection document.

## Checkpoint

```
✓ REFLECTION COMPLETE
- Task reviewed? [YES/NO]
- Successes documented? [YES/NO]
- Challenges documented? [YES/NO]
- Lessons extracted? [YES/NO]
- Reflection doc created? [YES/NO]

→ Next: /sparkle:close
```
