# Level 3 Planning: Intermediate Feature

## Context Loading

Before planning, read the product brief (baseline state — read from the metadata branch, never a local working-tree copy) to understand the product context:
```
git show <metadata_branch>:memory-bank/product.md
```

This provides critical context for Level 3 features:
- **Key personas** - Who are the users? What are their goals and pain points?
- **Non-functional requirements** - Performance targets, security requirements, accessibility standards
- **Markets serviced** - Domain terminology, compliance requirements, industry context
- **Competitive landscape** - How does this compare to competitor solutions?
- **Success metrics** - How will success be measured?
- **Integration points** - What external systems must be considered?

Use this context to ensure your implementation plan aligns with product intentions.

## Planning Workflow

1. Review product brief for context
2. **Spec Writer Agent** generates feature specification — reads product.md, standards.md, architecture.md, technology.md, and the codebase to produce concrete invocation, success criteria, and acceptance criteria
3. Human reviews and approves spec (or flags creative needs)
4. Define detailed requirements (functional & non-functional)
5. Perform component analysis
6. Map component interactions
7. Develop implementation strategy
8. Identify dependencies and risks
9. **Flag components needing CREATIVE mode** (informed by Spec Writer's confidence assessment)
10. Create work items

## Steps

### 1. Requirements Analysis

**Functional Requirements:**
- What the feature must do
- User stories / acceptance criteria

**Non-Functional Requirements:**
- Performance expectations
- Security considerations
- Scalability needs

### 2. Component Analysis

**New Components:**
- What needs to be built from scratch

**Affected Components:**
- Existing components that need modification

**Component Interactions:**
- How components communicate
- Data flow between components

### 3. Implementation Strategy

- Order of implementation
- Critical path items
- Integration points

### 4. Dependencies & Risks

**Dependencies:**
- Technical dependencies
- Data dependencies
- External dependencies

**Risks:**
- Potential blockers
- Mitigation strategies

### 5. Observability Analysis

Identify observability requirements for service code:

**Observability Required:**
- [ ] Implementing HTTP/GraphQL/gRPC handlers
- [ ] Creating background workers or job processors
- [ ] Making external service calls
- [ ] Multi-service communication requiring distributed tracing
- [ ] New metrics or dashboards needed

If any checked:
```markdown
### Observability Requirements
- **Applies**: Yes → Reference `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` during build
- **Logging**:
  - Request logging: [Yes/No - describe format]
  - Business event logging: [Yes/No - describe events]
  - Error logging: [Yes/No - error categories]
- **Tracing**:
  - Distributed tracing: [Yes/No - describe service calls]
  - Custom spans: [List operations requiring dedicated spans]
  - Context propagation: [HTTP/Queue/Event - describe boundaries]
- **Metrics**:
  - Standard HTTP metrics: [Yes/No]
  - Custom business metrics: [List metrics needed]
  - Alerting requirements: [Describe thresholds]
- **Configuration**:
  - New env vars: [List OTEL_*, LOG_* vars needed]
```

### 6. API Analysis

Identify if the task involves API changes and document requirements:

**REST API Changes:**
- [ ] Creating new REST endpoints
- [ ] Modifying existing REST endpoints
- [ ] Changing request/response schemas
- [ ] Adding/modifying authentication/authorization

If any checked:
```markdown
### API Requirements - REST
- **Involves REST API**: Yes
- **OpenAPI Spec Location**: [path or "To be created at /api/openapi.yaml"]
- **Endpoints Affected**: [list endpoints]
- **Build Phase**: Load `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md`
```

**GraphQL Changes:**
- [ ] Creating new queries/mutations/subscriptions
- [ ] Modifying GraphQL schema types
- [ ] Changing input/output types
- [ ] Adding/modifying resolvers

If any checked:
```markdown
### API Requirements - GraphQL
- **Involves GraphQL API**: Yes
- **Schema Location**: [path]
- **Operations Affected**: [list queries/mutations]
- **Build Phase**: Load `${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md`
```

### 6. Creative Phase Identification

**Flag components requiring design decisions:**
- Architecture decisions needed? → CREATIVE
- UI/UX decisions needed? → CREATIVE
- Algorithm decisions needed? → CREATIVE

### 7. Work Items

Create work items for parallelization:

```markdown
### Work Items

#### WI-<slug>-001: [Name]
**Status**: Pending
**Dependencies**: None
**Files**: [file list]
**Implementation**: [steps]

#### WI-<slug>-002: [Name]
**Status**: Pending
**Dependencies**: WI-001
**Files**: [file list]
**Implementation**: [steps]
```

## Plan Template

```markdown
## Implementation Plan

### Overview
[Brief summary]

### Requirements
#### Functional
- [Requirement]

#### Non-Functional
- [Requirement]

### Component Analysis
#### New Components
- [Component]: [Purpose]

#### Affected Components
- [Component]: [Changes needed]

### Implementation Strategy
1. [Phase/Step 1]
2. [Phase/Step 2]

### Dependencies & Risks
- Risk: [Description] → Mitigation: [Strategy]

### Observability Requirements (if service code)
- **Applies**: [Yes/No]
- **Logging**: [Description of logging needs]
- **Tracing**: [Distributed tracing requirements]
- **Metrics**: [Custom metrics needed]
- **Configuration**: [New OTEL_*, LOG_* env vars]

### API Requirements (if applicable)
- **REST API**: [Yes/No]
  - OpenAPI Spec: [location]
  - Endpoints: [list]
- **GraphQL API**: [Yes/No]
  - Schema: [location]
  - Operations: [list]

### Creative Phases Required
- [ ] [Decision needed] - Type: [Architecture/UI/Algorithm]

### Work Items
[Work item structure]
```

## Checkpoint

```
✓ LEVEL 3 PLANNING COMPLETE
- Detailed requirements documented? [YES/NO]
- Component analysis complete? [YES/NO]
- Implementation strategy outlined? [YES/NO]
- Dependencies and risks documented? [YES/NO]
- Observability requirements identified? [YES/NO/N/A]
- API requirements identified? [YES/NO/N/A]
- Creative phases flagged? [YES/NO]
- Work items created? [YES/NO]

→ If creative phases flagged: /sparkle:creative
→ If no creative phases: /sparkle:build
```