# Specifying One Task

`/sparkle:spec` loads this for its task spec, on a task that keeps `spec`. The task is already scoped: Scout traced it, measured
its files, and a human approved its slot in the graph (`${CLAUDE_PLUGIN_ROOT}/context/scout.md`).
This stage adds what Scout does not: the specification, its acceptance criteria, the tests, and the
order of the work. It does not re-scope. If this stage finds the task is bigger than the graph says —
more files, a design question nobody named — stop and re-scout the feature rather than widening the
task in place.

## Context Loading

Before specifying, read the project profile (baseline state — read from the metadata branch, never a local working-tree copy) to understand the product context:
```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/profile.md
```

This provides:
- Purpose and personas (who is this for, and what changes for them)
- Principles and architecture (what the approach must respect)
- Layout and testing (where new files go, how tests are written)
- External systems (what this connects to)

A section the project has no answer for is absent; the `## Sources` table at the end says why.
Quality targets (performance, security, a11y) are in `.sparkle/quality.md`, read the same way.

## Spec Workflow

1. Review the profile for context
2. **Spec Writer Agent** drafts the task specification: invocation, done-when conditions and acceptance criteria
3. Human reviews and approves spec
4. Break down into subtasks — starting from the files Scout listed for the task
5. Update `.sparkle/tasks/<slug>.md` with subtasks (on the task branch)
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
Start from the task's `files` in the graph entry. List what changes in each, and add a file only
with a reason — a file Scout did not measure is a sign the task is bigger than its budget:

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

**LLM or agent changes:**
- [ ] Calling an LLM, running an agent, or offering tools to a model

If checked, flag for build phase (`scripts/llm-surface.sh` reads this line, beside its scan of
the changed files):
```markdown
### API Requirements
- **LLM Integration**: Yes → Load `${CLAUDE_PLUGIN_ROOT}/context/api-llm-requirements.md` during build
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
- **LLM Integration**: [Yes/No]

### Testing
- [How it will be tested]
- [API integration tests required: Yes/No]
- [Observability tests required: Yes/No]
```

## Checkpoint

```
✓ <slug> · planning done
- Requirements clearly defined? [YES/NO]
- Subtasks identified? [YES/NO]
- Files listed? [YES/NO]
- Observability requirements identified? [YES/NO/N/A]
- API requirements identified? [YES/NO/N/A]
- tasks/<slug>.md updated? [YES/NO]

→ Next likely: /sparkle:build <slug>
```