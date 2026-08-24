# Documentation Update Templates

Disclosed reference for `agents/build-documentation-agent.md` Steps 3, 6, and 7. Each
section below is gated by its own "When to update" precondition — a typical single-phase
dispatch satisfies at most one or two of the six. Read only the section(s) whose
precondition your phase's changes actually trigger.

## `.sparkle/technology.md` (if technology changes)

**When to update:**
- New libraries or frameworks added
- New infrastructure components introduced (databases, caches, message queues)
- New tools integrated (build tools, testing frameworks, linters)
- Deployment or runtime changes
- API or protocol changes (GraphQL, REST, gRPC)

**If file doesn't exist:**
- Copy template from `${CLAUDE_PLUGIN_ROOT}/templates/technology-template.md`
- Replace template placeholders with actual project information

**Create/update sections:**
```markdown
## Technology Stack

### Runtime Environment
- [Runtime]: [Version] - [Purpose/Notes]
- [Container Platform]: [Version] - [Usage]

### Languages & Frameworks
- [Language]: [Version] - [Usage context]
- [Framework]: [Version] - [Purpose]

### Data Layer
- [Database]: [Version] - [Schema, migrations, ORM]
- [Cache]: [Version] - [Usage patterns]
- [Storage]: [Type] - [Purpose]

### API & Communication
- [API Type]: [Technology] - [Endpoints, schema location]
- [Protocol]: [Implementation] - [Usage]

### Infrastructure & Deployment
- [IaC Tool]: [Details]
- [Container Orchestration]: [Configuration]
- [CI/CD]: [Pipeline details]

### Development Tools
- [Build Tool]: [Configuration]
- [Testing Frameworks]: [Unit, integration, e2e]
- [Code Quality]: [Linters, formatters]

### External Services
- [Service Name]: [Integration details, credentials location]

## Recent Technology Changes

### [Date] - [Change Description]
- **What Changed**: [Brief description]
- **Reason**: [Why this technology was chosen]
- **Impact**: [What this affects]
- **Migration Notes**: [If applicable]
```

**Example Entry:**
```markdown
### 2026-01-15 - Added Redis for Session Management
- **What Changed**: Integrated Redis 7.2 for user session storage
- **Reason**: Need distributed session state for horizontal scaling
- **Impact**: Changed session storage from in-memory to Redis
- **Migration Notes**: Existing sessions will expire, users need to re-login
```

## `.sparkle/architecture.md` (if architecture changes)

**When to update:**
- New architectural patterns introduced
- Design patterns adopted
- System boundaries changed
- Component responsibilities changed
- New integration patterns
- Data flow patterns changed

**If file doesn't exist:**
- Copy template from `${CLAUDE_PLUGIN_ROOT}/templates/architecture-template.md`
- Replace template placeholders with actual project information

**Create/update sections:**
```markdown
## System Architecture

### High-Level Architecture
```
[ASCII or Mermaid diagram showing major components]
```

### Component Responsibilities
- **[Component Name]**: [Primary responsibility, dependencies]
- **[Component Name]**: [Primary responsibility, dependencies]

### Data Flow Patterns

#### [Pattern Name]
```
[Diagram showing data flow]
```
- **Trigger**: [What initiates this flow]
- **Steps**: [Key processing steps]
- **Output**: [Result or side effects]

### Design Patterns Used

#### [Pattern Name] - [Context]
- **Problem**: [What problem does this solve]
- **Implementation**: [Where/how it's implemented]
- **Trade-offs**: [Benefits and drawbacks]
- **Example**: `path/to/file.ts:123`

## Integration Patterns

### [Integration Name]
- **Type**: [API, Event-driven, Batch, etc.]
- **Protocol**: [HTTP, gRPC, Message Queue, etc.]
- **Direction**: [Inbound, Outbound, Bidirectional]
- **Contract**: [Schema location or documentation]

## Recent Architecture Changes

### [Date] - [Change Description]
- **What Changed**: [Architectural modification]
- **Reason**: [Why this pattern was chosen]
- **Trade-offs**: [What was gained vs lost]
- **Affected Components**: [List of components]
```

**Example Entry:**
```markdown
### 2026-01-15 - Introduced Event Sourcing for Audit Trail
- **What Changed**: Implemented event sourcing pattern for user actions
- **Reason**: Need immutable audit trail for compliance
- **Trade-offs**: More complexity but better auditability and replay capability
- **Affected Components**: User service, Audit service, Event store
```

## `.sparkle/standards.md` (if conventions changed)

**When to update:**
- A new code-organization or testing convention was established during the phase
- Test execution changed (new command, new scope split, new isolation requirement)
- A convention the codebase already followed was made explicit for the first time

**Guiding Principles Maintenance (IMPORTANT):**
1. **When adding new patterns**: Evaluate whether a new Guiding Principle should be added to the Guiding Principles table. A new principle is warranted when the pattern represents a foundational constraint that all future work must respect.
2. **When updating patterns**: Check that existing Guiding Principles still hold. If a pattern change invalidates a principle, flag this explicitly.
3. **When a new pattern appears to contradict an existing Guiding Principle**: Do NOT silently update. Flag the contradiction to the user and note which principle is affected.

**If file doesn't exist:**
- Copy template from `${CLAUDE_PLUGIN_ROOT}/templates/standards-template.md`
- Replace template placeholders with actual project information
- Include the Guiding Principles section from the template

## `.sparkle/product.md` (if product context changes)

**When to update:**
- New user-facing features or capabilities added
- New user personas or roles introduced
- Changes to authentication/authorization (security NFRs)
- New integrations with external systems
- Performance characteristics changed (new SLAs, caching, optimization)
- New compliance or regulatory requirements addressed
- Accessibility improvements made
- Internationalization changes (new languages, localization)
- New user flows introduced

**If file doesn't exist:**
- Copy template from `${CLAUDE_PLUGIN_ROOT}/templates/product-template.md`
- Fill in what's known from the implementation

**Sections to consider updating:**

| Section | Update When... |
|---------|----------------|
| Key Functionality | New features added |
| Key Personas | New user roles introduced |
| User Flows | New workflows implemented |
| Non-Functional Requirements | Performance, security, a11y, i18n changes |
| Integration Points | New external system integrations |
| Constraints & Assumptions | Constraints discovered during implementation |

**Example Entry:**
```markdown
## Key Functionality
- User authentication with OAuth 2.0 and MFA support (NEW)
- Dashboard analytics with real-time updates

## Non-Functional Requirements
### Security
- **Authentication**: OAuth 2.0 with Google, GitHub providers (UPDATED)
- **MFA**: TOTP-based multi-factor authentication (NEW)
```

**Important Notes for product.md:**
- Focus on business/product impact, not technical implementation details
- Use user-centric language, not developer jargon
- Update `## Last Refreshed` date when making changes
- Keep personas and user flows aligned with actual implementation

## Observability Documentation (Step 6, if applicable)

**Reference**: `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md`

**When to update:**
- New services added
- Observability configuration changed
- New metrics or custom spans introduced
- Logging patterns changed

### Update technology.md with Observability Section

```markdown
## Observability

### Logging
- **Library**: [e.g., @company/observability, pino, winston]
- **Configuration**:
  - `LOG_LEVEL`: Log verbosity (trace|debug|info|warn|error|fatal)
  - `LOG_FORMAT`: Output format (json|text)
  - `LOG_OUTPUT`: Destination (stdout|file|both)
  - `LOG_FILE_PATH`: File path when output includes file
- **Pattern**: Structured JSON with traceId, spanId, service, level

### Distributed Tracing
- **SDK**: OpenTelemetry
- **Propagation**: W3C Trace Context (traceparent header)
- **Configuration**:
  - `OTEL_EXPORTER_OTLP_ENDPOINT`: Collector endpoint
  - `OTEL_SERVICE_NAME`: Service identifier
  - `OTEL_TRACES_SAMPLER_ARG`: Sampling ratio

### Metrics
- **Format**: Prometheus/OpenTelemetry
- **Endpoint**: `/metrics` (port from `METRICS_PORT`)
- **Standard Metrics**:
  - `http_requests_total{method, route, status_code}`
  - `http_request_duration_seconds{method, route}`
- **Custom Metrics**: [list if any]

### Trace Context Propagation
- HTTP: `traceparent` header (W3C standard)
- Message Queues: Message attributes with trace context
- Background Jobs: Root span created at job start
```

### Document Custom Observability Patterns

If the implementation introduced custom observability patterns:

```markdown
### Custom Observability Patterns

#### [Pattern Name]
- **Purpose**: [Why this pattern exists]
- **Implementation**: [Where/how implemented]
- **Usage Example**:
  ```typescript
  // Example code
  ```
```

## API Documentation (Step 7, if applicable)

**For API work, verify and maintain documentation:**

### REST API Documentation

1. **Verify OpenAPI Spec Completeness**
   - Check spec location (common: `/api/openapi.yaml`, `/docs/api/openapi.yaml`)
   - Ensure all new/modified endpoints are documented
   - Verify request/response schemas have examples
   - Confirm error responses are documented

2. **Update technology.md with API information**
   ```markdown
   ## API & Communication

   ### REST API
   - **OpenAPI Spec**: `/api/openapi.yaml`
   - **Base URL**: Configured via `API_BASE_URL` environment variable
   - **Authentication**: Bearer token (JWT)
   - **Key Endpoints**:
     - `POST /api/users` - User creation
     - `GET /api/users/{id}` - User retrieval
   ```

3. **README Updates (if user-facing)**
   - Document new API endpoints in appropriate README
   - Include authentication requirements
   - Provide example requests/responses

### GraphQL API Documentation

1. **Verify Schema Documentation**
   - Check schema location (common: `/schema.graphql`, `/graphql/schema.graphql`)
   - Ensure all types have descriptions
   - Ensure all fields have descriptions
   - Verify queries/mutations are documented with examples

2. **Update technology.md with GraphQL information**
   ```markdown
   ## API & Communication

   ### GraphQL API
   - **Schema**: `/graphql/schema.graphql`
   - **Endpoint**: `/graphql`
   - **Authentication**: Bearer token in Authorization header
   - **Key Operations**:
     - Query: `user(id: ID!)` - Retrieve user by ID
     - Mutation: `createUser(input: CreateUserInput!)` - Create new user
   - **Introspection**: Enabled in development
   ```

3. **README Updates (if user-facing)**
   - Document GraphQL endpoint
   - Include example queries/mutations
   - Note authentication requirements

### API Documentation in Code

For inline documentation of API handlers/resolvers:

```typescript
/**
 * Creates a new user resource.
 *
 * @route POST /api/users
 * @param {CreateUserRequest} body - User creation payload
 * @returns {User} Created user object
 * @throws {ValidationError} 400 - Invalid input data
 * @throws {ConflictError} 409 - Email already exists
 *
 * @example
 * POST /api/users
 * {
 *   "name": "John Doe",
 *   "email": "john@example.com"
 * }
 */
```

For legacy format (basic markdown):

```markdown
### [Endpoint/Method Name]

**Type**: [GET/POST/Query/Mutation/RPC]

**Purpose**: [Brief description]

**Arguments/Parameters**:
- `arg1` (Type, required): Description
- `arg2` (Type, optional): Description

**Returns**: [Return type and description]

**Example**:
[Code example in appropriate format]

**Errors**:
- `ERROR_CODE`: When [condition]
```
