# Level 4 Planning: Enterprise/Architectural

## Governance Principle

```
Level 4 requires COMPREHENSIVE planning.
Architectural decisions must be documented and justified.
NO shortcuts in planning phase.
```

## Context Loading (MANDATORY for Level 4)

Level 4 tasks require deep understanding of product context. Read the product brief first (baseline state — read from the metadata branch, never a local working-tree copy):
```
git show <metadata_branch>:memory-bank/productBrief.md
```

This is **MANDATORY** for Level 4 because architectural decisions must align with:
- **Product strategy** - Value proposition, competitive positioning
- **Key personas** - All user types and their requirements
- **Non-functional requirements** - Full NFR matrix (performance, security, availability, etc.)
- **Markets serviced** - Compliance, regulatory, and industry-specific requirements
- **Scalability targets** - Growth projections and scale requirements
- **Integration ecosystem** - All external systems and dependencies
- **Success metrics** - How architecture decisions will be measured

**Use productBrief.md to validate:**
- Architecture supports all defined personas
- NFRs are achievable with chosen architecture
- Compliance requirements are addressed
- Integration patterns work with existing ecosystem
- Scalability targets can be met

## Planning Workflow

1. Review product brief for context (MANDATORY)
2. **Spec Writer Agent (Opus)** generates comprehensive feature specification — deep analysis of productBrief, systemPatterns, techContext, codebase, and learned rules. Produces detailed invocation, success criteria, acceptance criteria, scope boundaries, and flags specific questions for creative exploration
3. Human reviews and approves spec (creative exploration always required for L4)
4. Comprehensive requirements analysis
5. Business context documentation
6. Vision and goals definition
7. Architectural principles establishment
8. Architecture alternatives exploration
9. Detailed evaluation
10. Architecture selection and justification
11. Architecture documentation
12. Phased implementation roadmap

## Steps

### 1. Requirements Analysis
- Comprehensive functional requirements
- Non-functional requirements with metrics
- Traceability to business needs

### 2. Business Context
- Why this feature/system is needed
- Business value and impact
- Stakeholder requirements
- Constraints (budget, timeline, resources)

### 3. Vision and Goals
- Clear vision statement
- Measurable objectives
- Success criteria

### 4. Architectural Principles
- Guiding principles for the architecture
- Non-negotiables
- Design constraints

### 5. Architecture Alternatives
For each significant architectural decision:
- Option A: [Description, pros, cons]
- Option B: [Description, pros, cons]
- Option C: [Description, pros, cons]

### 6. Evaluation Criteria
Weighted evaluation:
- Scalability (weight: X)
- Maintainability (weight: X)
- Performance (weight: X)
- Security (weight: X)
- Cost (weight: X)
- Time to market (weight: X)

### 7. Architecture Selection
- Chosen architecture
- Detailed justification
- Trade-offs accepted

### 8. Architecture Documentation
- Component diagrams
- Data flow diagrams
- Integration points
- API contracts

### 9. Observability Analysis (MANDATORY for services)

Level 4 tasks require comprehensive observability planning. Reference `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md`.

**Observability Scope Analysis:**
- [ ] New services being created
- [ ] Existing services being modified
- [ ] Multi-service communication patterns
- [ ] Background processing or job systems
- [ ] External system integrations

**Logging Requirements:**
```markdown
### Logging Architecture
- **Library**: [Standard library to use across services]
- **Format**: Structured JSON with OpenTelemetry fields
- **Levels**: trace, debug, info, warn, error, fatal
- **Configuration**:
  - `LOG_LEVEL` - Verbosity control
  - `LOG_FORMAT` - json/text
  - `LOG_OUTPUT` - stdout/file/both
  - `LOG_FILE_PATH` - File destination
- **Redaction**: [Sensitive fields to mask]
```

**Distributed Tracing Requirements:**
```markdown
### Tracing Architecture
- **Standard**: W3C Trace Context (traceparent header)
- **SDK**: OpenTelemetry
- **Sampling Strategy**: [Production sampling ratio]
- **Service Boundaries**:
  - Service A → Service B: [Protocol, propagation method]
  - Service B → External API: [Headers to include]
  - Queue Producer → Consumer: [Context in message attributes]
- **Custom Spans**: [Operations requiring dedicated spans]
```

**Metrics Requirements:**
```markdown
### Metrics Architecture
- **Format**: Prometheus/OpenTelemetry
- **Standard Metrics**:
  - HTTP: requests_total, request_duration_seconds
  - Process: cpu_seconds, memory_bytes
- **Custom Business Metrics**:
  - [metric_name]{labels} - [description and purpose]
- **Alerting Thresholds**: [Define SLOs/SLIs]
```

**Observability Infrastructure:**
```markdown
### Infrastructure Requirements
- **Collector**: [OpenTelemetry Collector / vendor-specific]
- **Log Aggregation**: [ELK, Loki, CloudWatch, etc.]
- **Trace Backend**: [Jaeger, Zipkin, Tempo, vendor]
- **Metrics Backend**: [Prometheus, Grafana Cloud, vendor]
- **Dashboards**: [Grafana, CloudWatch, vendor]
```

### 10. API Analysis (MANDATORY if APIs involved)

Level 4 tasks often involve API design. Document comprehensively:

**REST API Requirements:**
- [ ] New REST endpoints being created
- [ ] Existing REST endpoints being modified
- [ ] Request/response schema changes
- [ ] Authentication/authorization changes
- [ ] Rate limiting/throttling requirements
- [ ] API versioning considerations

If any REST API work:
```markdown
### API Requirements - REST
- **OpenAPI Spec Location**: [path or "To be created at /api/openapi.yaml"]
- **Endpoints Affected**:
  - `POST /api/resource` - [description]
  - `GET /api/resource/{id}` - [description]
- **Schema Changes**: [list affected schemas]
- **Auth Requirements**: [authentication/authorization approach]
- **Build Phase**: Agents MUST load `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md`
```

**GraphQL API Requirements:**
- [ ] New queries/mutations/subscriptions
- [ ] Schema type changes
- [ ] Input/output type modifications
- [ ] Resolver changes
- [ ] Subscription requirements

If any GraphQL work:
```markdown
### API Requirements - GraphQL
- **Schema Location**: [path]
- **Operations Affected**:
  - Query: `user(id: ID!)` - [description]
  - Mutation: `createUser(input: CreateUserInput!)` - [description]
- **Type Changes**: [list affected types]
- **Build Phase**: Agents MUST load `${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md`
```

**API Documentation Requirements:**
- [ ] OpenAPI spec must be complete and validated
- [ ] All endpoints documented with examples
- [ ] Error responses documented
- [ ] Authentication documented
- [ ] Integration tests required (not just unit tests)

### 10. Implementation Roadmap
Phased approach with milestones:

```markdown
### Implementation Roadmap

#### Phase 1: Foundation - Target: [Date]
- Components: [List]
- Milestone: [Criteria]
- Verification: [Gate criteria]

#### Phase 2: Core Features - Target: [Date]
- Components: [List]
- Milestone: [Criteria]
- Verification: [Gate criteria]

#### Phase 3: Integration - Target: [Date]
...
```

## Creative Phases (Mandatory for L4)

All of these typically need CREATIVE exploration:
- [ ] Architecture Design
- [ ] Security Design
- [ ] Performance Design
- [ ] Integration Design
- [ ] UI/UX Design (if applicable)

## Plan Template

```markdown
## Architectural Plan

### Executive Summary
[Brief overview]

### Business Context
[Why, value, stakeholders]

### Vision and Goals
- Vision: [Statement]
- Goals: [Measurable objectives]

### Requirements
#### Functional
[Detailed list]

#### Non-Functional
[With metrics]

### Architectural Principles
1. [Principle]
2. [Principle]

### Architecture Alternatives
[Options explored]

### Selected Architecture
[Chosen approach with justification]

### Architecture Documentation
[Diagrams and descriptions]

### Observability Requirements
- **Logging Architecture**:
  - Library: [Standard library across services]
  - Configuration: [LOG_LEVEL, LOG_FORMAT, LOG_OUTPUT]
- **Tracing Architecture**:
  - Standard: W3C Trace Context
  - Service boundaries: [list]
  - Sampling strategy: [ratio]
- **Metrics Architecture**:
  - Standard metrics: [list]
  - Custom metrics: [list]
  - Alerting thresholds: [SLOs]
- **Infrastructure**:
  - Collector: [type]
  - Backends: [log, trace, metric systems]

### API Requirements (if applicable)
- **REST API**: [Yes/No]
  - OpenAPI Spec: [location]
  - Endpoints: [list with descriptions]
  - Auth: [approach]
- **GraphQL API**: [Yes/No]
  - Schema: [location]
  - Operations: [list with descriptions]
- **API Testing**: Integration tests required for all endpoints

### Creative Phases Required
- [ ] Architecture Design
- [ ] Observability Design (for complex multi-service systems)
- [ ] [Other phases]

### Implementation Roadmap
[Phased plan with milestones]

### Risk Assessment
[Risks and mitigations]
```

## Checkpoint

```
✓ LEVEL 4 PLANNING COMPLETE
- Requirements comprehensively analyzed? [YES/NO]
- Business context documented? [YES/NO]
- Vision and goals defined? [YES/NO]
- Architectural principles established? [YES/NO]
- Alternatives explored? [YES/NO]
- Architecture selection justified? [YES/NO]
- Documentation complete? [YES/NO]
- Observability requirements documented? [YES/NO]
- API requirements documented? [YES/NO/N/A]
- Implementation roadmap defined? [YES/NO]

→ Proceed to /sparkle:creative (mandatory for L4)
```