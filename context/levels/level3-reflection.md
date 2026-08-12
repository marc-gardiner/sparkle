# Level 3 Reflection: Intermediate Feature

## Workflow

Comprehensive review of feature development lifecycle.

## Steps

### 1. Review Entire Lifecycle
- Compare implementation against original plan
- Review creative phase decisions
- Assess test coverage and results

### 2. Analyze Process
- What went well?
- What was challenging?
- Were there plan deviations?

### 3. Assess Creative Decisions
- Did the design decisions hold up?
- Were trade-offs understood correctly?
- Would different approach be better?

### 4. Document Technical Lessons (max 2-4 extractable learnings)
- Architecture insights
- Implementation patterns
- Testing approaches
- **Extractable learnings**: Use the format from the Reflection Agent methodology:
  `- **[category]** ([scope hint]): [1-line actionable directive]`
- Level 3 tasks often produce reusable patterns — extract the ones that would help future similar work

### 5. Document Process Lessons
- Planning effectiveness
- Estimation accuracy
- Communication/coordination

### 6. Evaluate Claude Code Ecosystem (Comprehensive)

Perform a thorough evaluation of the Claude Code ecosystem components used during this task:

**Commands Evaluation:**
- Which commands were used? (`/sparkle:init`, `/sparkle:plan`, `/sparkle:creative`, `/sparkle:build`, `/sparkle:reflect`)
- Were commands effective for this task type?
- Any commands that should exist but don't?
- Any commands that were confusing or redundant?

**Workflow Evaluation:**
- Was the 6-phase workflow (INIT→PLAN→CREATIVE→BUILD→REFLECT→ARCHIVE) appropriate?
- Were phase transitions smooth?
- Any phases that felt unnecessary or missing?

**Context Files Evaluation:**
- Were context files loaded at the right time?
- Was information in context files accurate and helpful?
- Any gaps in guidance for this task type?
- Any redundant or outdated information?

**Tools Evaluation:**
- Which tools were most effective? (Grep, Glob, Read, Edit, Task, etc.)
- Any tool limitations encountered?
- Any tasks that required workarounds?

**Subagent Evaluation:**
- Were creative subagents effective?
- Were agent prompts clear and complete?
- Any improvements to agent delegation?

**Sparkle State Evaluation:**
- Was the file structure adequate?
- Were document templates helpful?
- Any missing document types?

### 7. Create Reflection Document

## Reflection Template

Create `memory-bank/reflection/<slug>-reflection.md` (in the active feature-branch checkout; commit to that branch):

```markdown
# Reflection: [Feature Name]

## Task Slug
<slug>

## Complexity Level
Level 3

## Summary
[What was accomplished]

## Plan vs Reality
- Original estimate: [Time/effort]
- Actual: [Time/effort]
- Deviations: [What changed and why]

## What Went Well
### Technical
- [Success 1]
- [Success 2]

### Process
- [Success 1]
- [Success 2]

## Challenges Encountered
### [Challenge 1]
- Description: [What happened]
- Resolution: [How it was solved]
- Prevention: [How to avoid in future]

### [Challenge 2]
...

## Creative Decision Assessment
### [Decision 1]
- Decision: [What was chosen]
- Outcome: [How it worked]
- Verdict: [Good/Could improve/Would change]

## Lessons Learned
### Technical
- [Lesson 1]
- [Lesson 2]

### Process
- [Lesson 1]
- [Lesson 2]

## Recommendations
- [Recommendation 1]
- [Recommendation 2]

## Claude Code Ecosystem Evaluation

### Commands Assessment
| Command | Used | Effectiveness | Notes |
|---------|------|---------------|-------|
| /sparkle:init | [Y/N] | [High/Med/Low] | [Notes] |
| /sparkle:plan | [Y/N] | [High/Med/Low] | [Notes] |
| /sparkle:creative | [Y/N] | [High/Med/Low] | [Notes] |
| /sparkle:build | [Y/N] | [High/Med/Low] | [Notes] |
| /sparkle:reflect | [Y/N] | [High/Med/Low] | [Notes] |

### Workflow Assessment
- **Phase Progression**: [Smooth/Friction points]
- **Unnecessary Phases**: [None/List]
- **Missing Phases**: [None/List]

### Context Files Assessment
- **Helpful Files**: [List files that provided good guidance]
- **Gaps Identified**: [Information that was missing or unclear]
- **Outdated Content**: [Any stale information encountered]

### Tools Assessment
| Tool | Usage | Effectiveness | Limitations |
|------|-------|---------------|-------------|
| Grep | [Frequency] | [Rating] | [Any issues] |
| Glob | [Frequency] | [Rating] | [Any issues] |
| Read | [Frequency] | [Rating] | [Any issues] |
| Edit | [Frequency] | [Rating] | [Any issues] |
| Task | [Frequency] | [Rating] | [Any issues] |

### Subagent Assessment
- **Agents Used**: [List creative agents spawned]
- **Prompt Quality**: [Assessment of agent prompts]
- **Output Quality**: [Assessment of agent outputs]
- **Improvements Needed**: [Specific suggestions]

### Sparkle State Assessment
- **File Structure**: [Adequate/Needs improvement]
- **Template Usefulness**: [Assessment]
- **Missing Documents**: [Any document types needed]

### Ecosystem Improvement Suggestions

> **IMPORTANT**: These are suggestions only. Do NOT implement changes during reflection.

#### High Priority
1. [Suggestion]: [Rationale and expected benefit]

#### Medium Priority
1. [Suggestion]: [Rationale and expected benefit]

#### Low Priority
1. [Suggestion]: [Rationale and expected benefit]

## References
- Plan: memory-bank/tasks/<slug>.md (feature branch tip)
- Creative: memory-bank/creative/<slug>-[feature].md
- Timeline: `git log` on the feature branch
```

## Checkpoint

```
✓ LEVEL 3 REFLECTION COMPLETE
- Lifecycle reviewed? [YES/NO]
- Plan vs reality analyzed? [YES/NO]
- Creative decisions assessed? [YES/NO]
- Lessons documented? [YES/NO]
- Ecosystem evaluated? [YES/NO]
  - Commands assessed? [YES/NO]
  - Workflow assessed? [YES/NO]
  - Context files assessed? [YES/NO]
  - Tools assessed? [YES/NO]
  - Subagents assessed? [YES/NO]
  - Suggestions documented? [YES/NO]
- Reflection doc created? [YES/NO]

→ Recommended: /sparkle:archive
→ Then: Use /sparkle:task for quick tasks, or /sparkle:roadmap for features.
```

## Ecosystem Evaluation Reminders

**Do NOT implement changes** - Only document suggestions for future consideration.

Focus areas for Level 3:
1. **Pattern Recognition**: Identify patterns that worked well and could be codified
2. **Gap Analysis**: Document missing guidance that would have helped
3. **Subagent Effectiveness**: Evaluate if creative agents produced useful outputs
4. **Workflow Efficiency**: Note any unnecessary context switches or redundant steps

Suggestions should be:
- **Specific**: "Add example for GraphQL resolver patterns to level3-implementation.md"
- **Actionable**: Clear what change would be made
- **Justified**: Why this would help future similar tasks