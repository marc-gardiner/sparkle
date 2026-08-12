# Level 2 Reflection: Simple Enhancement

## Workflow

Review enhancement with lessons learned.

## Steps

### 1. Review Completed Enhancement
- Did it meet requirements?
- Were all subtasks completed?

### 2. Document Successes
- What went well?
- What was efficient?

### 3. Document Challenges
- What was difficult?
- How was it resolved?

### 4. Extract Key Insights (max 1-2 extractable learnings)
- Technical lessons
- Process lessons
- **Extractable learnings**: Use the format from the Reflection Agent methodology:
  `- **[category]** ([scope hint]): [1-line actionable directive]`
- Only extract genuinely reusable patterns — skip task-specific details

### 5. Define Action Items
- Improvements for future
- Follow-up tasks (if any)

### 6. Evaluate Claude Code Ecosystem
- **Commands**: Were `/sparkle:init`, `/sparkle:plan`, `/sparkle:build` effective for this task?
- **Workflow**: Was the 4-phase workflow appropriate?
- **Context Files**: Were the context files helpful or missing information?
- **Tools**: Which tools worked well? Any limitations?
- **Suggestions**: What could be improved? (Do NOT implement - just document)

## Reflection Template

Create `memory-bank/reflection/<slug>-reflection.md` (in the active feature-branch checkout; commit to that branch):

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

## Claude Code Ecosystem Observations

### What Worked Well
- [Ecosystem component]: [Why it was effective]

### Friction Points
- [Issue]: [Description of the problem]

### Suggestions for Improvement
> **Note**: These are suggestions only. Do NOT implement changes.

- [Suggestion 1]: [Rationale]
- [Suggestion 2]: [Rationale]
```

## Update the Task File

Mark reflection complete in `memory-bank/tasks/<slug>.md` (on the feature branch) and reference the reflection document.

## Checkpoint

```
✓ LEVEL 2 REFLECTION COMPLETE
- Enhancement reviewed? [YES/NO]
- Successes documented? [YES/NO]
- Challenges documented? [YES/NO]
- Lessons extracted? [YES/NO]
- Ecosystem evaluated? [YES/NO]
- Reflection doc created? [YES/NO]

→ Optional: /sparkle:archive
→ Or: Task Complete. Use /sparkle:task for quick tasks, or /sparkle:roadmap for features.
```

## Ecosystem Evaluation Guidelines

For Level 2 tasks, evaluate these areas:

| Area | Questions to Ask |
|------|------------------|
| Commands | Did the commands provide clear guidance? Was anything missing? |
| Workflow | Was INIT→PLAN→BUILD→REFLECT appropriate? Any wasted steps? |
| Context Files | Were level2-*.md files helpful? Any gaps? |
| Tools | Grep, Glob, Read, Edit - were they sufficient? |
| Sparkle State | Was the per-task file (tasks/<slug>.md) structure adequate? |

**Remember**: Document suggestions but do NOT implement them. Improvements are handled separately.