# Documentation Update Templates

Disclosed reference for `agents/build-documentation-agent.md` Steps 6 and 7. Each
section below is gated by its own "When to update" precondition. Read only the section(s)
whose precondition your phase's changes actually trigger. Sparkle's own file, `.sparkle/profile.md`,
has no template here: its format is `${CLAUDE_PLUGIN_ROOT}/templates/profile-template.md`.

## Observability Documentation (Step 6, if applicable)

**Reference**: `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md`

**When to update:**
- New services added
- Observability configuration changed
- New metrics or custom spans introduced
- Logging patterns changed

### Document Custom Observability Patterns

If the implementation introduced custom observability patterns, document them in the
project's own docs (a README beside the code or its architecture doc):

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

2. **Update the project's own API docs** (the OpenAPI spec is the home; a README beside it
   names its location and the authentication)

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

2. **Update the project's own API docs** (the schema is the home; a README beside it names
   its endpoint and the authentication)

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
