# GraphQL API Requirements

This context file defines the documentation and testing requirements for GraphQL APIs. Load this file when implementing or modifying GraphQL schemas, queries, mutations, or subscriptions.

## When to Load This File

Load this file when ANY of these conditions apply:
- Creating new GraphQL types, queries, mutations, or subscriptions
- Modifying existing GraphQL schema
- Adding/changing input types or response types
- Changing GraphQL authentication/authorization
- Modifying GraphQL error handling

## Documentation Requirements

### Schema Documentation

Publish every GraphQL schema and keep it accessible. The schema is the documentation in GraphQL, so an unpublished schema leaves clients with none.

#### Schema Location

```
Standard locations (check project for existing pattern):
- /schema.graphql (SDL format)
- /graphql/schema.graphql
- /api/graphql/schema.graphql
- Generated via introspection at /graphql endpoint
```

#### Required Schema Elements

Every type, field, query, mutation, and subscription has a description. Each description
says what the value is for, and where it applies, what access it needs:

```graphql
"""A user in the system. Users have roles and may belong to an organization."""
type User {
  """Unique identifier for the user"""
  id: ID!
  """Email address, used for authentication"""
  email: String!
}

extend type Subscription {
  """Updates to one user. Requires: authenticated user or admin role."""
  userUpdated(id: ID!): User!
}
```

#### Error Handling Pattern

Use union types or result types for operations that can fail. Payload types with an error field are
recommended:

```graphql
type CreateUserPayload {
  user: User
  error: CreateUserError
  message: String
}
```

Validation errors name the `field` that failed, a human `message` and a machine `code`.

### Schema Publishing

Keep the schema accessible for client development:

1. **Introspection enabled** (at least in development)
2. **SDL file exported** and version controlled
3. **Schema changes documented** in changelog

```bash
# Generate SDL from running server
npx get-graphql-schema http://localhost:4000/graphql > schema.graphql

# Or export programmatically
```

### Code-Level Documentation

Each resolver carries a doc comment naming its input, what it returns, and the errors it throws
(for example `@throws AuthenticationError - If not authenticated`).

## Testing Requirements

### Functional/Integration Tests

GraphQL APIs have tests that execute actual GraphQL operations against the server. Unit tests of resolvers are not enough: they pass even when the schema, the server wiring or the auth layer is broken.

#### Test Categories Required

1. **Query Tests** - Data retrieval
2. **Mutation Tests** - Data modification
3. **Subscription Tests** - Real-time updates (if applicable)
4. **Input Validation Tests** - Invalid inputs
5. **Authorization Tests** - Permission checks
6. **Error Handling Tests** - Error response formats

#### Test Structure Pattern

Group tests by operation, then by condition, and send real GraphQL operations through the server
(Apollo's `executeOperation`, or a test client for your framework). Assert the data, and the
`errors` array for the failure cases:

```typescript
describe('Query: user', () => {
  it('returns the user by ID when authenticated', async () => {
    const res = await graphqlRequest({
      query: `query GetUser($id: ID!) { user(id: $id) { id email name } }`,
      variables: { id: userId },
      token: validToken,
    });
    expect(res.errors).toBeUndefined();
    expect(res.data.user.id).toBe(userId);
  });
  // also: unauthenticated, forbidden, not found, invalid input, and each mutation's error payload
});
```

### Minimum Test Coverage

| Operation Type | Required Tests |
|---------------|----------------|
| Query (single) | Happy path, not found, auth required |
| Query (list) | Happy path, pagination, filtering, empty result |
| Mutation | Happy path, validation errors, business rule violations, auth/authz |
| Subscription | Connection, message receipt, disconnection (if applicable) |

### Schema Validation Testing (Recommended)

Validate that the schema is consistent and follows best practices:

```typescript
import { buildSchema, validateSchema } from 'graphql';
import fs from 'fs';

describe('GraphQL Schema', () => {
  it('should be valid', () => {
    const schemaString = fs.readFileSync('schema.graphql', 'utf8');
    const schema = buildSchema(schemaString);
    const errors = validateSchema(schema);
    expect(errors).toHaveLength(0);
  });

  it('should have descriptions on all types', () => {
    // Custom validation for documentation
  });
});
```

## Security Requirements — OWASP API Security Top 10 (2023)

**Pinned standard:** [OWASP API Security Top 10, 2023 edition](https://api-security.owasp.org/editions/2023/en/0x11-t10)
(checked 2026-11-03; still the current edition). The IDs and names below are copied from that
page. A newer edition is a deliberate edit to this file, never a silent update.

The list is written for every API style. In GraphQL one endpoint carries every operation, so
the checks move from routes to resolvers, fields and query shape. Check every type, field,
query, mutation and subscription the phase adds or changes against each row. A finding cites
the row's ID (`API1:2023`) and the `file:line` where the check is missing. A row the diff cannot
touch is `n/a`, not a pass.

| ID | Risk | What to check in the diff | Blocker when |
|----|------|---------------------------|--------------|
| API1:2023 | Broken Object Level Authorization | Every resolver that loads an object by ID (`node(id:)`, `user(id:)`, a mutation's input ID) checks the caller may access *that* object; nested resolvers check too, not only the root | An ID from the operation reaches a data read or write with no ownership/permission check |
| API2:2023 | Broken Authentication | The context builder verifies the token before any resolver runs; login and token mutations are rate-limited, counting each operation in a batched or aliased request | An operation meant to be protected runs without a verified credential |
| API3:2023 | Broken Object Property Level Authorization | Sensitive fields carry field-level auth (a directive or a resolver check), not just type-level; input types expose only fields the caller may set | A field the caller should not see resolves, or an input field the caller should not set is accepted |
| API4:2023 | Unrestricted Resource Consumption | Query depth and complexity limits are set; list fields have a maximum `first`/`limit`; batching and aliases are capped; costly resolvers (paid calls, heavy joins) are rate-limited | One operation can ask for unbounded depth, size or paid work |
| API5:2023 | Broken Function Level Authorization | Admin mutations and queries check the caller's role on the server; hiding them from the client's schema is not a check | A privileged operation runs for a normal user |
| API6:2023 | Unrestricted Access to Sensitive Business Flows | Mutations that are worth automating (sign-up, checkout, booking, voting) have a guard against bulk use, including through aliases in one request | Major, not Blocker: whether a flow is sensitive is a product decision. Name the flow and ask |
| API7:2023 | Server Side Request Forgery | Any URL argument a resolver fetches is checked against an allow-list (scheme, host, port) | An argument-supplied URL is fetched with no allow-list |
| API8:2023 | Security Misconfiguration | Introspection and the playground are off in production unless the API is public on purpose; errors carry no stack trace (`extensions.exception`) or internal detail; CORS is not `*` on credentialed requests | A stack trace or internal detail reaches a response, or introspection is on in production for a private API |
| API9:2023 | Improper Inventory Management | Every new or changed field is in the published schema with a description (§ Schema Documentation above); deprecated fields carry `@deprecated(reason:)` and a removal plan | A field or operation ships reachable and undocumented |
| API10:2023 | Unsafe Consumption of APIs | Data from third-party APIs and federated subgraphs is validated like user input; calls use TLS, timeouts and a size limit | Third-party data reaches a query, file path or shell with no validation |

Each Blocker row also needs a test: an integration test that sends the attack (another user's
ID, a missing token, a forbidden field, a too-deep query) and expects the refusal. The
authorization cases in § Test Categories Required are where `API1`, `API3` and `API5` belong.

## Verification Checklist

Before completing GraphQL API implementation:

### Documentation
- [ ] All types have descriptions in schema
- [ ] All fields have descriptions
- [ ] All query/mutation arguments documented
- [ ] Error types/codes documented
- [ ] Auth requirements documented per operation
- [ ] Schema file is exported and committed

### Testing
- [ ] Integration tests exist for all queries
- [ ] Integration tests exist for all mutations
- [ ] Tests execute actual GraphQL operations (not just resolver functions)
- [ ] Happy path covered
- [ ] Error scenarios covered
- [ ] Authentication/authorization tested
- [ ] Input validation tested
- [ ] Tests can run in CI/CD pipeline

### Standards Check Checklist (for the Standards Agent, build's standards check)
- [ ] Schema descriptions are complete and accurate
- [ ] No undocumented types, fields, or arguments
- [ ] Error handling follows consistent pattern
- [ ] Tests exercise actual GraphQL layer
- [ ] Tests cover documented error scenarios
- [ ] N+1 query issues addressed (dataloaders, etc.)
- [ ] Every OWASP API Security Top 10 (2023) row checked or marked `n/a`; each finding cites its ID

## Common Issues to Avoid

1. **Resolver-only tests** - Tests that call resolvers directly don't catch schema issues, middleware, or context problems
2. **Missing descriptions** - Schema without descriptions is poor documentation
3. **Inconsistent error handling** - Mix of exceptions and error fields
4. **No input validation** - Trusting client input
5. **N+1 queries** - Not using dataloaders for nested resolvers
6. **No schema versioning** - Breaking changes without migration strategy
