# Architecture design — a lens of the options stage

`context/spec/design-options.md` loads this file when a task has an open **Architecture** decision.
The shared rules (what to read first, the file name, 2-4 real options, the decision marker) are
in that file; this one holds what is specific to architecture.

Output: `.sparkle/design/<slug>-<feature>-architecture.md`

## Read first

Beyond what `design-options.md` has you read, take the profile's Principles, Architecture, Stack
and Layout sections, Personas and External systems, and `.sparkle/quality.md` (performance,
scalability, security and availability targets, and the standard each is held to).

For a service-level change, also read `${CLAUDE_PLUGIN_ROOT}/context/observability-checklist.md`.
It sets the observability standards the design has to carry: structured JSON logs with trace
context, OpenTelemetry tracing with W3C Trace Context, Prometheus-compatible metrics, and how
trace context crosses each boundary.

The architecture you choose has to:

- follow every profile Principle (a deviation is written down with its trade-off);
- respect the patterns in the profile's Architecture section;
- support the personas and their workflows;
- meet the quality targets, and integrate with the external systems;
- scale to the targets;
- include logging, tracing and metrics.

## Method

1. **Requirements.** What the system must do, the technical constraints, the non-functional
   requirements (scale, performance, security), and the existing patterns to keep or to change.
2. **Components.** The core components, each one's role, how they interact, and where the
   boundaries are.
3. **Options.** 2-4 distinct ones; one of them is "reshape or remove existing code, then add",
   rated like the others. For each: description, components, pros, cons, and Technical
   Fit, Complexity and Scalability rated High, Medium or Low.
4. **Observability, per option.** Logger and levels (configurable by `LOG_LEVEL`, `LOG_OUTPUT`),
   with `traceId`, `spanId`, service and version on every line. Tracing: OpenTelemetry, W3C
   `traceparent`, where context crosses a boundary (HTTP header, message attribute, a root span
   for a background job), span naming by semantic conventions, sampling by
   `OTEL_TRACES_SAMPLER_ARG`. Metrics: Prometheus or OpenTelemetry format,
   `http_requests_total` and `http_request_duration_seconds`, plus business metrics, no
   user-id or request-id labels. All settings come from environment variables, validated at
   start-up, with development defaults.
5. **Evaluate.** Scalability, maintainability, performance, security, observability, cost, time to
   implement. A matrix helps.
6. **Decide.** The choice, why, the trade-offs accepted, the main risks.
7. **Validate.** Does it meet the requirements, is it feasible, what are the risks and their
   mitigations, and does it follow the profile's Principles? Name any principle it overrides.

## Output template

```markdown
# Architecture Decision: [Feature Name]

**Created**: [Date]
**Status**: DECIDED
**Decision Type**: Architecture

## Context

### System Requirements
- [Requirement]

### Technical Constraints
- [Constraint]

### Non-Functional Requirements
- [NFR]

## Component Analysis

### Core Components
| Component | Purpose | Responsibilities |
|-----------|---------|------------------|
| [Name] | [Purpose] | [List] |

### Component Interactions
[How components communicate and depend on each other]

## Options Explored

### Option 1: [Name]
- **Description**: [Detailed description]
- **Architecture Diagram** (if it helps):
  ```
  [ASCII diagram]
  ```
- **Pros**:
  - [Pro]
- **Cons**:
  - [Con]
- **Technical Fit**: [High/Medium/Low]
- **Complexity**: [High/Medium/Low]
- **Scalability**: [High/Medium/Low]

### Option 2: [Name]
[Same structure]

## Evaluation Matrix

| Criteria | Option 1 | Option 2 | Option 3 |
|----------|----------|----------|----------|
| Scalability | | | |
| Maintainability | | | |
| Performance | | | |
| Security | | | |
| Observability | | | |
| Implementation Cost | | | |

## Observability Architecture

### Logging
- **Library**: [e.g. pino with an OpenTelemetry bridge]
- **Format**: Structured JSON with traceId, spanId, service, version
- **Configuration**: LOG_LEVEL, LOG_FORMAT, LOG_OUTPUT, LOG_FILE_PATH

### Distributed Tracing
- **SDK**: OpenTelemetry
- **Propagation**: W3C Trace Context
- **Service Boundaries**:
  | From | To | Protocol | Propagation Method |
  |------|----|----------|--------------------|
  | [Service A] | [Service B] | HTTP | traceparent header |
- **Sampling**: [Production sampling ratio]

### Metrics
- **Standard Metrics**: `http_requests_total{method, route, status_code}`, `http_request_duration_seconds{method, route}`
- **Custom Business Metrics**: `[metric_name]{labels}` - [purpose]

### Configuration Variables
| Variable | Purpose | Default |
|----------|---------|---------|
| LOG_LEVEL | Log verbosity | info |
| OTEL_EXPORTER_OTLP_ENDPOINT | Collector endpoint | - |
| OTEL_SERVICE_NAME | Service identifier | - |
| OTEL_TRACES_SAMPLER_ARG | Sampling ratio | 1.0 (dev) |

## Decision

**Chosen**: Option [N] - [Name]

### Rationale
[Why this option]

### Trade-offs Accepted
- [Trade-off and why it is acceptable]

## Implementation Guidelines

1. [Guideline]

## Validation Checklist

- [ ] Meets all system requirements
- [ ] Respects technical constraints
- [ ] Addresses non-functional requirements
- [ ] Technically feasible
- [ ] Risks identified and acceptable
- [ ] Follows the profile's Principles (deviations documented)
- [ ] Respects the patterns in the profile's Architecture section
- [ ] Observability architecture defined, with trace context across every service boundary
- [ ] Logging and metrics follow observability-checklist.md

## Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| [Risk] | [H/M/L] | [H/M/L] | [Strategy] |

## Next Steps

1. [Step]
```

## Notes

- Explore options for real: do not invent a weak alternative to make up a number.
- Reference the patterns already in the codebase.
- Real architecture decisions are shaped by constraints; name them.
- Write the reasoning down. A later reader needs the why, not only the what.
