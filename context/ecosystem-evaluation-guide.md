# Ecosystem Evaluation Guide

This guide helps you effectively evaluate the Claude Code ecosystem during reflection phases, ensuring improvements benefit all projects using the system.

## Purpose

During reflection (especially Levels 3-4), evaluate the Claude Code ecosystem itself to identify:
- Missing or unclear guidance
- Workflow inefficiencies
- Command improvements
- Context file gaps
- Tool limitations
- Agent effectiveness

**CRITICAL:** Suggest improvements but DO NOT implement them during reflection.

## What to Evaluate

### 1. Commands (`${CLAUDE_PLUGIN_ROOT}/commands/`)

**Questions to ask:**
- Were the right commands available for this task type?
- Was the command documentation clear?
- Did the command guide you through the right steps?
- Were there any missing commands that would have helped?
- Were any commands confusing or redundant?

**Good suggestions:**
- ✅ "Add `/refactor` command for systematic refactoring tasks"
- ✅ "Clarify in `/sparkle:plan` command when to proceed to creative phase"
- ✅ "Add examples to `/sparkle:verify` for multi-language projects"

**Bad suggestions:**
- ❌ "The workflow was good" (not actionable)
- ❌ "Improve the commands" (too vague)

### 2. Workflows (Phase Progression)

**Questions to ask:**
- Was the phase progression appropriate for the task complexity?
- Were there unnecessary phases that added overhead?
- Were there missing phases that would have helped?
- Were phase transitions smooth?
- Were gate conditions clear?

**Good suggestions:**
- ✅ "Level 2 should optionally support a lightweight creative phase"
- ✅ "Add checkpoint between test writing and implementation in BUILD phase"
- ✅ "CREATIVE phase should allow skipping specific design types"

**Bad suggestions:**
- ❌ "Make the workflow faster" (not specific)
- ❌ "The phases were fine" (no improvement identified)

### 3. Context Files (`${CLAUDE_PLUGIN_ROOT}/context/`)

**Questions to ask:**
- Were context files loaded at the right time?
- Was the information in context files accurate?
- Was there missing guidance for your specific scenario?
- Was any information outdated or redundant?
- Were examples helpful and relevant?

**Good suggestions:**
- ✅ "Add example for testing async code in level2-implementation.md"
- ✅ "Include guidance on when to escalate from Level 2 to Level 3"
- ✅ "Creative architecture agent needs more guidance on microservices patterns"

**Bad suggestions:**
- ❌ "Context files need improvement" (which files? what improvements?)
- ❌ "Add more examples" (examples of what? where?)

### 4. Tools (Grep, Glob, Read, Edit, Task, etc.)

**Questions to ask:**
- Which tools were most effective?
- Were there any tool limitations that slowed you down?
- Did you need to work around any tool restrictions?
- Were there operations that lacked a suitable tool?

**Good suggestions:**
- ✅ "Need tool for batch file operations (currently doing one-by-one)"
- ✅ "Grep context limits made finding patterns across large codebases difficult"
- ✅ "Edit tool would benefit from multi-line regex support"

**Bad suggestions:**
- ❌ "Tools worked fine" (no insight)
- ❌ "Need better tools" (which operations? why?)

### 5. Subagents (`${CLAUDE_PLUGIN_ROOT}/context/agents/`)

**Questions to ask:**
- Were subagents spawned appropriately?
- Were agent prompts clear and complete?
- Did agents produce useful, actionable outputs?
- Were there tasks that would benefit from a new agent type?
- Did agents have the right context to work independently?

**Good suggestions:**
- ✅ "TDD Agent should output test-to-source file mapping for batching"
- ✅ "Need 'Debugging Agent' for systematic troubleshooting of test failures"
- ✅ "Code Reviewer agent needs examples of 'blocking' vs 'recommended' issues"

**Bad suggestions:**
- ❌ "Agents were helpful" (no specific feedback)
- ❌ "Improve agent prompts" (which agents? what changes?)

### 6. Sparkle State Structure

**Questions to ask:**
- Was the file structure adequate?
- Were document templates helpful?
- Was there missing documentation you needed to track?
- Was cross-referencing between documents effective?
- Was it easy to find historical information?

**Good suggestions:**
- ✅ "Add `memory-bank/decisions.md` for ADR (Architecture Decision Records)"
- ✅ "Include template for tracking technical debt items"
- ✅ "Archive documents should link back to relevant creative phase docs"

**Bad suggestions:**
- ❌ "Sparkle State was fine" (no improvement)
- ❌ "Make it better organized" (how? which files?)

### 7. Ecosystem Scalability

**Questions to ask:**
- Did context window become a problem?
- Were token costs reasonable for the task?
- Did phase handoffs lose important context?
- Were there recovery issues when errors occurred?

**Good suggestions:**
- ✅ "Progressive loading reduced tokens by ~40% but lost creative context in BUILD"
- ✅ "Batched test execution was effective - consider for other operations"
- ✅ "Need 'resume from checkpoint' capability for long BUILD phases"

**Bad suggestions:**
- ❌ "It scaled fine" (no data)
- ❌ "Context window was a problem" (when? what impact? what solution?)

## How to Structure Suggestions

### Template for High-Quality Suggestions

```markdown
**Component:** [Command/Workflow/Context File/Tool/Agent/Sparkle State]
**Issue:** [What problem did you encounter or inefficiency did you notice?]
**Impact:** [How did this affect the task or workflow?]
**Suggestion:** [Specific change to make]
**Rationale:** [Why this would help]
**Benefit:** [Expected improvement for future tasks]
```

### Example - Good Suggestion

```markdown
**Component:** Build Command (`${CLAUDE_PLUGIN_ROOT}/commands/build.md`)
**Issue:** Test batching is manual and error-prone
**Impact:** Orchestrator spent 10 minutes manually grouping 50 tests into batches
**Suggestion:** Add Test Batching Agent that analyzes test files and creates optimal batches
**Rationale:** TDD Agent already outputs test-to-source mappings; automate the grouping logic
**Benefit:** Reduces orchestration time, eliminates batching errors, enables smarter parallelization
```

### Example - Poor Suggestion

```markdown
**Suggestion:** Make build faster
```
(Missing: component, issue, impact, rationale, benefit)

## Prioritization Guidelines

### High Priority
Improvements that:
- Fix broken or confusing workflows
- Eliminate major bottlenecks
- Address critical missing functionality
- Significantly improve generic applicability

### Medium Priority
Improvements that:
- Enhance efficiency or clarity
- Add helpful but not critical features
- Improve documentation or examples
- Support additional use cases

### Low Priority
Improvements that:
- Provide minor convenience
- Add nice-to-have features
- Improve aesthetics or formatting
- Support edge cases

## Patterns Worth Codifying

During reflection, identify successful patterns that should be documented for reuse:

```markdown
**Pattern Name:** [Descriptive name]
**Context:** [When to use this pattern]
**Implementation:** [How it works]
**Benefits:** [Why it's effective]
**Example:** [Concrete example from this task]
**Applicability:** [Which complexity levels or task types benefit]
```

### Example Pattern

```markdown
**Pattern Name:** Batched Component Testing
**Context:** When implementing features with 20+ tests across multiple components
**Implementation:** Group tests by source file, run batches in parallel where safe
**Benefits:** Focused context per batch, efficient fixes, better parallelization
**Example:** In this task, 47 tests were grouped into 6 batches, reducing failure iteration time by ~60%
**Applicability:** Level 3-4 tasks with multi-component implementations
```

## Generic vs Project-Specific Improvements

### Generic Improvements (Suggest for Ecosystem)
Improvements that help ANY project using Claude Code:
- ✅ Command structure and workflows
- ✅ Context file organization and content
- ✅ Agent prompt design
- ✅ Tool capabilities
- ✅ Sparkle State structure
- ✅ Multi-language support

### Project-Specific Improvements (Document in Sparkle State)
Improvements specific to YOUR project:
- ❌ Which npm scripts to use
- ❌ Project-specific component names
- ❌ Your team's coding standards
- ❌ Your infrastructure setup
- ❌ Your specific tech stack choices

**Remember:** Ecosystem suggestions should improve the system for ALL projects, not just yours.

## Examples of Excellent Ecosystem Suggestions

### From a Level 4 Reflection

**Command Architecture:**
```markdown
**Issue:** No dedicated command for database migrations in multi-phase implementations
**Impact:** Migrations were run ad-hoc, sometimes forgotten, causing test failures
**Suggestion:** Add `/migrate` command with strategies:
  - Run before BUILD phase
  - Run before integration tests
  - Rollback on test failures
**Benefit:** Systematic migration handling, fewer "forgot to migrate" bugs
**Priority:** High (affects most backend Level 3-4 tasks)
```

**Workflow Architecture:**
```markdown
**Issue:** No intermediate checkpoint between phases for long-running BUILD
**Impact:** 4-hour BUILD phase failed at 90% due to OOM; lost all progress
**Suggestion:** Add checkpoint mechanism in BUILD command:
  - Checkpoints after: Test Writing, Initial Implementation, Test Batches
  - Resume from checkpoint on failure
**Benefit:** Graceful recovery, prevents rework, enables pause/resume
**Priority:** High (critical for Level 4 tasks)
```

**Context System:**
```markdown
**Issue:** Level 3 implementation context missing guidance on feature flags
**Impact:** Team debate on feature flag implementation delayed task by 2 days
**Suggestion:** Add section to level3-implementation.md:
  - When to use feature flags vs branches
  - Common feature flag patterns
  - Testing strategies with flags
**Benefit:** Faster decision-making, consistent patterns
**Priority:** Medium
```

## Anti-Patterns to Avoid

### ❌ Vague Suggestions
"The creative phase could be better"
→ Better: "Creative architecture agent needs guidance on event-driven architectures"

### ❌ Project-Specific Disguised as Generic
"Commands should use npm workspaces"
→ Better: "Verify command should read component structure from architecture.md"

### ❌ Suggestions Without Rationale
"Add a monitoring command"
→ Better: "Add /monitor command for Level 4 to track rollout progress and error rates during phased deployments"

### ❌ Implementation During Reflection
Creating new commands or editing context files during /sparkle:reflect
→ Better: Document suggestions, create follow-up tasks

### ❌ No Impact Assessment
"Improve test batching algorithm"
→ Better: "Current batching creates uneven batches (3-50 tests); suggest size target of 10-20 tests per batch"

## Follow-Up Process

After documenting ecosystem suggestions:

1. **During Archive Phase:**
   - Copy high-priority suggestions to a tracking location
   - Consider creating tasks for implementing improvements

2. **Periodically:**
   - Review ecosystem suggestions across multiple tasks
   - Look for patterns in feedback
   - Prioritize most impactful improvements

3. **Implementation:**
   - Treat ecosystem improvements as Level 2 or Level 3 tasks
   - Use the same workflow (INIT → PLAN → etc.)
   - Test changes with multiple project types
   - Update this guide with learnings

## Quality Checklist

Before finalizing ecosystem evaluation, verify:

- [ ] Each suggestion targets a specific component
- [ ] Each suggestion includes rationale and expected benefit
- [ ] Suggestions are prioritized (High/Medium/Low)
- [ ] Generic improvements are separated from project-specific
- [ ] Examples are provided where helpful
- [ ] No implementations were attempted during reflection
- [ ] Patterns worth codifying are documented
- [ ] Suggestions are actionable and specific

## Remember

The goal of ecosystem evaluation is to **continuously improve the Claude Code system** so that every project benefits. Your insights from real task execution are invaluable for making the system better for everyone.

Be specific. Be actionable. Be thoughtful about what helps ALL projects.