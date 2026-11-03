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

### Schema Documentation (MANDATORY)

All GraphQL schemas MUST be published and accessible. The schema IS the documentation in GraphQL.

#### Schema Location

```
Standard locations (check project for existing pattern):
- /schema.graphql (SDL format)
- /graphql/schema.graphql
- /api/graphql/schema.graphql
- Generated via introspection at /graphql endpoint
```

#### Required Schema Elements

Every type, field, query, mutation, and subscription MUST include descriptions:

```graphql
"""
Represents a user in the system.
Users can have multiple roles and belong to organizations.
"""
type User {
  """Unique identifier for the user"""
  id: ID!

  """User's email address, used for authentication"""
  email: String!

  """User's display name"""
  name: String!

  """User's assigned roles for authorization"""
  roles: [Role!]!

  """Timestamp when the user was created"""
  createdAt: DateTime!

  """Timestamp of last user update"""
  updatedAt: DateTime!

  """
  Organization the user belongs to.
  Null for individual accounts.
  """
  organization: Organization
}

"""Input for creating a new user"""
input CreateUserInput {
  """User's email address (must be unique)"""
  email: String!

  """User's display name (1-100 characters)"""
  name: String!

  """Initial roles to assign (defaults to USER if not specified)"""
  roles: [Role!]

  """Organization ID to associate user with"""
  organizationId: ID
}

"""Possible errors when creating a user"""
enum CreateUserError {
  """Email address is already registered"""
  EMAIL_ALREADY_EXISTS

  """Provided organization ID does not exist"""
  ORGANIZATION_NOT_FOUND

  """Input validation failed"""
  VALIDATION_ERROR
}

"""Result of user creation operation"""
type CreateUserPayload {
  """The created user (null if error)"""
  user: User

  """Error code if creation failed"""
  error: CreateUserError

  """Human-readable error message"""
  message: String

  """Field-level validation errors"""
  validationErrors: [ValidationError!]
}

type Query {
  """
  Retrieve a user by their unique ID.
  Returns null if user does not exist.
  Requires: authenticated user or admin role.
  """
  user(id: ID!): User

  """
  List all users with optional filtering and pagination.
  Requires: admin role.
  """
  users(
    """Filter by organization ID"""
    organizationId: ID

    """Maximum number of results (default: 20, max: 100)"""
    first: Int

    """Cursor for pagination"""
    after: String
  ): UserConnection!
}

type Mutation {
  """
  Create a new user account.
  Requires: admin role or self-registration enabled.

  Possible errors:
  - EMAIL_ALREADY_EXISTS: Email is taken
  - ORGANIZATION_NOT_FOUND: Invalid organization ID
  - VALIDATION_ERROR: Input validation failed
  """
  createUser(input: CreateUserInput!): CreateUserPayload!

  """
  Update an existing user's information.
  Requires: admin role or owner of the account.
  """
  updateUser(id: ID!, input: UpdateUserInput!): UpdateUserPayload!

  """
  Delete a user account permanently.
  Requires: admin role.
  This action cannot be undone.
  """
  deleteUser(id: ID!): DeleteUserPayload!
}

type Subscription {
  """
  Subscribe to user creation events.
  Requires: admin role.
  """
  userCreated: User!

  """
  Subscribe to updates for a specific user.
  Requires: authenticated user or admin role.
  """
  userUpdated(id: ID!): User!
}
```

#### Error Handling Pattern

Use union types or result types for operations that can fail:

```graphql
"""Union type for operations that may fail"""
union CreateUserResult = User | CreateUserError

"""Or use payload types with error fields (recommended)"""
type CreateUserPayload {
  user: User
  error: CreateUserError
  message: String
}

"""Standard validation error type"""
type ValidationError {
  """Field that failed validation"""
  field: String!

  """Validation error message"""
  message: String!

  """Validation rule that was violated"""
  code: String!
}
```

### Schema Publishing

The schema MUST be accessible for client development:

1. **Introspection enabled** (at least in development)
2. **SDL file exported** and version controlled
3. **Schema changes documented** in changelog

```bash
# Generate SDL from running server
npx get-graphql-schema http://localhost:4000/graphql > schema.graphql

# Or export programmatically
```

### Code-Level Documentation

```typescript
/**
 * Resolver for creating a new user.
 *
 * @param input - User creation input
 * @returns CreateUserPayload with user or error
 *
 * @throws AuthenticationError - If not authenticated
 * @throws ForbiddenError - If not admin and self-registration disabled
 *
 * @example
 * mutation {
 *   createUser(input: { email: "john@example.com", name: "John" }) {
 *     user { id email name }
 *     error
 *     message
 *   }
 * }
 */
async function createUser(
  parent: unknown,
  { input }: { input: CreateUserInput },
  context: Context
): Promise<CreateUserPayload> { ... }
```

## Testing Requirements

### Functional/Integration Tests (MANDATORY)

GraphQL APIs MUST have tests that execute actual GraphQL operations against the server. Unit tests of resolvers are NOT sufficient.

#### Test Categories Required

1. **Query Tests** - Data retrieval
2. **Mutation Tests** - Data modification
3. **Subscription Tests** - Real-time updates (if applicable)
4. **Input Validation Tests** - Invalid inputs
5. **Authorization Tests** - Permission checks
6. **Error Handling Tests** - Error response formats

#### Test Structure Pattern

```typescript
describe('GraphQL: User Operations', () => {
  describe('Query: user', () => {
    it('should return user by ID when authenticated', async () => {
      const query = `
        query GetUser($id: ID!) {
          user(id: $id) {
            id
            email
            name
          }
        }
      `;

      const response = await graphqlRequest({
        query,
        variables: { id: testUser.id },
        headers: { authorization: `Bearer ${authToken}` }
      });

      expect(response.errors).toBeUndefined();
      expect(response.data.user).toMatchObject({
        id: testUser.id,
        email: testUser.email,
        name: testUser.name
      });
    });

    it('should return null for non-existent user', async () => {
      const query = `
        query GetUser($id: ID!) {
          user(id: $id) {
            id
          }
        }
      `;

      const response = await graphqlRequest({
        query,
        variables: { id: 'non-existent-id' },
        headers: { authorization: `Bearer ${authToken}` }
      });

      expect(response.errors).toBeUndefined();
      expect(response.data.user).toBeNull();
    });

    it('should return error when not authenticated', async () => {
      const query = `
        query GetUser($id: ID!) {
          user(id: $id) {
            id
          }
        }
      `;

      const response = await graphqlRequest({
        query,
        variables: { id: testUser.id }
        // No authorization header
      });

      expect(response.errors).toBeDefined();
      expect(response.errors[0].extensions.code).toBe('UNAUTHENTICATED');
    });
  });

  describe('Mutation: createUser', () => {
    it('should create user with valid input', async () => {
      const mutation = `
        mutation CreateUser($input: CreateUserInput!) {
          createUser(input: $input) {
            user {
              id
              email
              name
            }
            error
            message
          }
        }
      `;

      const response = await graphqlRequest({
        query: mutation,
        variables: {
          input: {
            email: 'new@example.com',
            name: 'New User'
          }
        },
        headers: { authorization: `Bearer ${adminToken}` }
      });

      expect(response.errors).toBeUndefined();
      expect(response.data.createUser.user).toMatchObject({
        email: 'new@example.com',
        name: 'New User'
      });
      expect(response.data.createUser.error).toBeNull();
    });

    it('should return error for duplicate email', async () => {
      const mutation = `
        mutation CreateUser($input: CreateUserInput!) {
          createUser(input: $input) {
            user { id }
            error
            message
          }
        }
      `;

      const response = await graphqlRequest({
        query: mutation,
        variables: {
          input: {
            email: existingUser.email,  // Already exists
            name: 'Duplicate User'
          }
        },
        headers: { authorization: `Bearer ${adminToken}` }
      });

      expect(response.errors).toBeUndefined();  // No GraphQL errors
      expect(response.data.createUser.user).toBeNull();
      expect(response.data.createUser.error).toBe('EMAIL_ALREADY_EXISTS');
    });

    it('should return validation errors for invalid input', async () => {
      const mutation = `
        mutation CreateUser($input: CreateUserInput!) {
          createUser(input: $input) {
            user { id }
            error
            validationErrors {
              field
              message
            }
          }
        }
      `;

      const response = await graphqlRequest({
        query: mutation,
        variables: {
          input: {
            email: 'not-an-email',
            name: ''
          }
        },
        headers: { authorization: `Bearer ${adminToken}` }
      });

      expect(response.data.createUser.error).toBe('VALIDATION_ERROR');
      expect(response.data.createUser.validationErrors).toContainEqual(
        expect.objectContaining({ field: 'email' })
      );
    });
  });
});
```

#### Test Framework Patterns

**JavaScript/TypeScript (Apollo Server Testing):**
```typescript
import { ApolloServer } from '@apollo/server';
import { createTestClient } from 'apollo-server-testing';

const server = new ApolloServer({ typeDefs, resolvers });
const { query, mutate } = createTestClient(server);

// Or with HTTP layer (recommended)
import request from 'supertest';

async function graphqlRequest({ query, variables, headers = {} }) {
  const response = await request(app)
    .post('/graphql')
    .set(headers)
    .send({ query, variables });

  return response.body;
}
```

**Python (Strawberry/Ariadne):**
```python
import pytest
from httpx import AsyncClient
from app.main import app

@pytest.fixture
async def graphql_client():
    async with AsyncClient(app=app, base_url="http://test") as client:
        yield client

@pytest.mark.asyncio
async def test_query_user(graphql_client):
    query = """
        query GetUser($id: ID!) {
            user(id: $id) {
                id
                email
            }
        }
    """
    response = await graphql_client.post(
        "/graphql",
        json={"query": query, "variables": {"id": "123"}}
    )
    assert response.status_code == 200
    data = response.json()
    assert "errors" not in data
    assert data["data"]["user"]["id"] == "123"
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

### Standards Check Checklist (for the Standards Agent, build Step 8a)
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
