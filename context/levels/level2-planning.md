# Level 2 Planning: Simple Enhancement

## Context Loading

Before planning, read the product brief (baseline state — read from the metadata branch, never a local working-tree copy) to understand the product context:
```
git show <metadata_branch>:memory-bank/productBrief.md
```

This provides:
- Key personas and their goals (who is this for?)
- Non-functional requirements (performance, security, a11y constraints)
- Markets serviced (domain context)
- Integration points (what systems this connects to)

## Planning Workflow

1. Review product brief for context
2. **Spec Writer Agent (Sonnet)** generates feature specification with invocation, success criteria, and ACs
3. Human reviews and approves spec
4. Break down into subtasks
5. Update `memory-bank/tasks/<slug>.md` with subtasks (on the feature branch)
6. Document dependencies

## Steps

### 1. Requirements Definition
- What exactly needs to be done?
- What are the acceptance criteria?
- Any constraints or limitations?

### 2. Subtask Breakdown
Break the enhancement into discrete subtasks:

```markdown
### Subtasks
- [ ] Subtask 1: [Description]
- [ ] Subtask 2: [Description]
- [ ] Subtask 3: [Description]
```

### 3. File Identification
List files that will be modified:

```markdown
### Files to Modify
- `path/to/file1.ts` - [What changes]
- `path/to/file2.ts` - [What changes]
```

### 4. Dependencies
Note any dependencies between subtasks or external dependencies.

### 5. Observability Analysis

Identify if the task involves service code that requires observability:

**Observability Required:**
- [ ] Implementing HTTP/GraphQL/gRPC handlers
- [ ] Creating background workers or job processors
- [ ] Making external service calls
- [ ] Adding new logging or metrics

If any checked:
```markdown
### Observability Requirements
- **Applies**: Yes → Reference `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` during build
- **Logging**: [Describe logging needs - request tracing, business events, errors]
- **Tracing**: [Describe tracing needs - distributed calls, span requirements]
- **Metrics**: [Describe metrics needs - counters, histograms, gauges]
```

### 6. API Analysis

Identify if the task involves API changes:

**REST API Changes:**
- [ ] Creating new REST endpoints
- [ ] Modifying existing REST endpoints
- [ ] Changing request/response schemas

If any checked, flag for build phase:
```markdown
### API Requirements
- **REST API**: Yes → Load `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md` during build
- **OpenAPI Spec**: [Location or "To be created"]
```

**GraphQL Changes:**
- [ ] Creating new queries/mutations/subscriptions
- [ ] Modifying GraphQL schema
- [ ] Changing input/output types

If any checked, flag for build phase:
```markdown
### API Requirements
- **GraphQL API**: Yes → Load `${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md` during build
- **Schema Location**: [Location]
```

## Plan Template

```markdown
## Implementation Plan

### Requirements
- [Requirement 1]
- [Requirement 2]

### Subtasks
- [ ] [Subtask 1]
- [ ] [Subtask 2]

### Files to Modify
- `file1.ts` - [Changes]
- `file2.ts` - [Changes]

### Dependencies
- [Any dependencies]

### Observability Requirements (if service code)
- **Applies**: [Yes/No]
- **Logging**: [Description or N/A]
- **Tracing**: [Description or N/A]
- **Metrics**: [Description or N/A]

### API Requirements (if applicable)
- **REST API**: [Yes/No] → [OpenAPI spec location]
- **GraphQL API**: [Yes/No] → [Schema location]

### Testing
- [How it will be tested]
- [API integration tests required: Yes/No]
- [Observability tests required: Yes/No]
```

## Checkpoint

```
✓ LEVEL 2 PLANNING COMPLETE
- Requirements clearly defined? [YES/NO]
- Subtasks identified? [YES/NO]
- Files listed? [YES/NO]
- Observability requirements identified? [YES/NO/N/A]
- API requirements identified? [YES/NO/N/A]
- tasks/<slug>.md updated? [YES/NO]

→ Proceed to /sparkle:build
```