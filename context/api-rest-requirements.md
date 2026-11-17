# REST API Requirements

This context file defines the documentation and testing requirements for REST APIs. Load this file when implementing or modifying REST API endpoints.

## When to Load This File

Load this file when ANY of these conditions apply:
- Creating new REST API endpoints
- Modifying existing REST API endpoints
- Adding/changing API request/response schemas
- Changing API authentication/authorization
- Modifying API error responses

## Documentation Requirements

### OpenAPI Specification

Every REST API has an OpenAPI (formerly Swagger) specification file, so clients and linters have one description to read.

#### Specification Location

```
Standard locations (check project for existing pattern):
- /api/openapi.yaml
- /docs/api/openapi.yaml
- /openapi/spec.yaml
- /swagger.yaml
```

#### OpenAPI documents per stack

Sparkle's API checks (`scripts/api-spec-lint.sh`, `scripts/api-breaking.sh`) read OpenAPI
documents that are **files in the repository**, found by their root `openapi: 3.x` or
`swagger: "2.0"` field, whatever their name. A document that exists only while the service
runs is invisible to them, and they read `not covered`. Commit the document, and regenerate it
in the same change as the code it describes:

| Stack | How the document is produced | What to commit |
|---|---|---|
| .NET (ASP.NET Core 9+) | `Microsoft.AspNetCore.OpenApi` generates it at run time; adding `Microsoft.Extensions.ApiDescription.Server` generates it at build time, into the app's output directory by default, named after the project file ([Microsoft Learn](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/aspnetcore-openapi#generate-openapi-documents-at-build-time)) | Set `<OpenApiDocumentsDirectory>` to a folder in the repository; `dotnet build` then rewrites the document there |
| Python (FastAPI) | The app builds it: `app.openapi()` returns the document, and `/openapi.json` serves it ([FastAPI docs](https://fastapi.tiangolo.com/how-to/extending-openapi/)) | Write `app.openapi()` to a JSON file from a small script, and run it whenever a route changes |
| TypeScript / Node (NestJS) | `@nestjs/swagger`'s `SwaggerModule.createDocument()` builds it; the docs say it can be saved "as a JSON or YAML file" ([NestJS docs](https://docs.nestjs.com/openapi/introduction)) | Save the created document to a file from a script |
| Any stack, spec-first | The document is written by hand and is the source of truth | The document itself |

Nothing yet tests the spec against the code (spec-versus-code drift); until then the Standards Agent's
checklist line below reads it.

#### Required Specification Elements

Every operation needs a `summary`, a unique `operationId`, `tags`, typed `parameters` (with an
`example`), a `requestBody` for POST/PUT/PATCH, a response schema with an `example` for the success
case, `ErrorResponse` for 400, and the 401, 403, 404 and 500 responses it can return, plus its
`security` requirement. A response example shows the rule:

```yaml
responses:
  '400':
    description: Bad request - validation errors
    content:
      application/json:
        schema:
          $ref: '#/components/schemas/ErrorResponse'
```

#### Schema Definitions (components/schemas)

Define request and response bodies under `components/schemas`, with `required`, length and format
limits, and an `example` on every field. Every API uses one error schema, and declares its
`securitySchemes`:

```yaml
ErrorResponse:
  type: object
  required: [error, message]
  properties:
    error:   { type: string, example: "VALIDATION_ERROR" }
    message: { type: string, example: "Email format is invalid" }
    details: { type: array, items: { type: object, properties: { field: {type: string}, message: {type: string} } } }
```

### Code-Level Documentation

In addition to OpenAPI, each handler carries a doc comment naming its route, its payload, what it
returns, and each error status it throws (for example `@throws {ConflictError} 409 - Email already exists`).

## Testing Requirements

### Functional/Integration Tests

REST APIs have tests that actually exercise the endpoints over HTTP. Unit tests of handlers are not enough: they pass even when routing, serialization or auth is broken.

#### Test Categories Required

1. **Happy Path Tests** - Successful operations
2. **Input Validation Tests** - Invalid/malformed requests
3. **Authentication Tests** - Auth required/optional scenarios
4. **Authorization Tests** - Permission checks
5. **Error Handling Tests** - Error response formats
6. **Edge Case Tests** - Boundary conditions

#### Test Structure Pattern

Group tests by endpoint, then by condition, and send real HTTP requests through the framework's
test client (Supertest, httpx, `httptest`). For each condition, assert the status and the body shape:

```typescript
describe('POST /api/users', () => {
  it('creates the user and returns 201', async () => {
    const res = await request(app).post('/api/users')
      .set('Authorization', `Bearer ${validToken}`)
      .send({ name: 'John Doe', email: 'john@example.com' });
    expect(res.status).toBe(201);
  });
  // also: 400 (invalid body), 401 (no token), 403 (read-only token), 404, 409 (duplicate)
});
```

### Minimum Test Coverage

| Endpoint Type | Required Tests |
|--------------|----------------|
| GET (list) | Happy path, pagination, filtering, empty result |
| GET (single) | Happy path, not found (404) |
| POST (create) | Happy path, validation errors, duplicate handling |
| PUT/PATCH | Happy path, not found, validation, partial updates |
| DELETE | Happy path, not found, cascade effects |

### Contract Testing (Recommended when other teams consume the API)

For APIs consumed by external clients:
- Use OpenAPI-based contract tests
- Validate responses match schema
- Consider tools like Dredd, Prism, or Schemathesis

```bash
# Example: Prism for schema validation
prism mock openapi.yaml  # Mock server from spec
prism proxy openapi.yaml http://localhost:3000  # Validate against spec
```

## API Design Rules

Ten rules. Eight can be read from the OpenAPI document, at least in part, so a linter reads
them: `templates/spectral-template.yaml`, which `/sparkle:ignite` writes to the project's
`.spectral.yaml`, and `scripts/api-spec-lint.sh` runs in the verifier and again in the Sparkle-files update when
`interoperability` is on. This section holds what no linter can read.

| # | Rule | The linter checks (rule name) | Still a judgment — the Standards Agent and the reviewer decide |
|---|------|-------------------------------|-----------------------------------------------------------------|
| 1 | Predictable endpoints | Lower-case kebab-case paths, `{params}` (`sparkle-path-kebab-case`); no trailing slash or query in a path (`spectral:oas`) | Nouns for resources, the HTTP method for the action (`POST /orders`, not `POST /create-order`); one resource name used the same way across the API |
| 2 | Version your APIs | A version in every server URL or at the start of every path (`sparkle-api-version`) | When a change needs a new version: any change `scripts/api-breaking.sh` reports at ERR does, unless every client is updated in the same release |
| 3 | Proper HTTP status codes | Each operation declares a 2xx or 3xx (`operation-success-response`) and a 4xx or `default` (`sparkle-error-response`) | That the code returns the declared codes: `201` with a `Location` for a create, `204` for an empty success, `400` for a bad request, `401` for no credential, `403` for no permission, `404` for an unknown resource, `409` for a conflict, `422` for a valid request the rules refuse, `429` when rate-limited. A test per declared error code (§ Testing Requirements) |
| 4 | Paginate large responses | A GET returning a JSON array takes a page parameter (`sparkle-list-paginated`) | The server enforces a maximum page size, whatever the client asks for (API4:2023 below) |
| 5 | Rate-limit sensitive operations | A write declares `429` (`sparkle-rate-limit-response`, a warning) | Which operations are sensitive: sign-in, password reset, token and sign-up routes always are; so is anything that sends email or SMS, costs money, or calls a paid third party. Those need the limit in code, a test that gets `429`, and the rule raised to `error` in `.spectral.yaml` once every write declares it |
| 6 | Document your API contracts | Descriptions, schemas on every request and response body, examples that match their schema (`sparkle-request-schema`, `sparkle-response-schema`, `spectral:oas`) | That the descriptions say what the operation does and when it fails, not restate its name |
| 7 | Make critical operations idempotent | A POST takes an `Idempotency-Key` header (`sparkle-idempotency-key`, a warning) | Which operations are critical: a payment, an order, a transfer, anything a retry must not repeat. Those store the key with the result and return the same result for the same key; a test sends one request twice and sees one effect. `PUT` and `DELETE` are idempotent by definition and must behave so |
| 8 | Validate every input | String parameters carry `maxLength`, `pattern`, `format` or `enum` (`sparkle-string-input-bounded`, a warning) | The server validates every input against the schema itself, and never trusts the document or the client to have done it: a request that breaks the schema gets `400` or `422` before it reaches any logic |
| 9 | Log important requests | Not readable from a document | `context/observability-checklist.md` (the observability lens): a request ID on every log line, and every write and every refusal logged |
| 10 | Never trust the client | Not readable from a document | § Security Requirements below (the API security lens) |

A rule set to `warn` never fails the lint; the project raises it to `error` in its own
`.spectral.yaml` once its judgment is made. Breaking changes between the document HEAD had and
the phase's are counted by `scripts/api-breaking.sh` (oasdiff) when `api-compatibility` is on.

## Security Requirements — OWASP API Security Top 10 (2023)

**Pinned standard:** [OWASP API Security Top 10, 2023 edition](https://api-security.owasp.org/editions/2023/en/0x11-t10)
(checked 2026-11-03; still the current edition). The IDs and names below are copied from that
page. A newer edition is a deliberate edit to this file, never a silent update.

Check every endpoint the phase adds or changes against each row. A finding cites the row's ID
(`API1:2023`) and the `file:line` where the check is missing. A row the diff cannot touch (no
outbound call, so no `API7:2023`) is `n/a`, not a pass.

| ID | Risk | What to check in the diff | Blocker when |
|----|------|---------------------------|--------------|
| API1:2023 | Broken Object Level Authorization | Every handler that takes an object ID (path, query or body) checks that the caller may access *that* object, not just that the caller is signed in | An ID from the request reaches a data read or write with no ownership/permission check |
| API2:2023 | Broken Authentication | Protected routes sit behind the auth middleware; tokens are verified (signature, expiry, audience); login, reset and token routes are rate-limited | A route meant to be protected is reachable without a verified credential |
| API3:2023 | Broken Object Property Level Authorization | Responses return an allow-listed set of fields (no raw model dump); writes bind only allow-listed fields (no mass assignment of `role`, `ownerId`, `isAdmin`) | A request can set, or a response returns, a field the caller should not see or change |
| API4:2023 | Unrestricted Resource Consumption | List endpoints have a maximum page size; request bodies and uploads have a size limit; costly or paid calls (email, SMS, third-party APIs) are rate-limited | A request can ask for an unbounded amount of work, data or paid calls |
| API5:2023 | Broken Function Level Authorization | Admin and privileged routes check the caller's role on the server; changing the HTTP method (`GET` → `DELETE`) does not skip the check | A privileged function is reachable by a normal user |
| API6:2023 | Unrestricted Access to Sensitive Business Flows | Flows that are worth automating (sign-up, checkout, booking, voting) have a guard against bulk use: per-user limits, device or captcha checks, or a review step | Major, not Blocker: whether a flow is sensitive is a product decision. Name the flow and ask |
| API7:2023 | Server Side Request Forgery | Any URL taken from the request and fetched by the server is checked against an allow-list (scheme, host, port); redirects are not followed blindly | A request-supplied URL is fetched with no allow-list |
| API8:2023 | Security Misconfiguration | CORS is not `*` on credentialed routes; error responses carry no stack trace or internal detail; security headers and TLS are set; unused HTTP methods are refused | A stack trace, secret or internal path reaches a response, or CORS allows any origin with credentials |
| API9:2023 | Improper Inventory Management | Every new or changed route is in the OpenAPI spec (§ OpenAPI Specification above); old versions and debug routes are listed or removed, never left reachable and undocumented | A debug, test or old-version route ships reachable and undocumented |
| API10:2023 | Unsafe Consumption of APIs | Data from third-party APIs is validated like user input; calls use TLS, timeouts and a size limit; redirects from them are not followed blindly | Third-party data reaches a query, file path or shell with no validation |

Each Blocker row also needs a test: an integration test that tries the attack (another user's
ID, a missing token, a forbidden field, an oversized page) and expects the refusal (`403`,
`401`, the field ignored, `400`). The Authorization Tests in § Test Categories Required are where
`API1`, `API3` and `API5` cases belong.

## Verification Checklist

Before completing API implementation:

### Documentation
- [ ] OpenAPI spec exists and is complete
- [ ] All endpoints documented with parameters, responses
- [ ] Request/response schemas defined with examples
- [ ] Error responses documented
- [ ] Authentication requirements documented
- [ ] OpenAPI spec validates (with `interoperability` on, Spectral's `oas3-schema` rule checks it in the verifier; otherwise a validator such as `swagger-cli validate`)
- [ ] The judgment half of § API Design Rules is met for every operation the phase adds or changes

### Testing
- [ ] Integration tests exist for all endpoints
- [ ] Tests actually call HTTP endpoints (not just handler functions)
- [ ] Happy path covered for all endpoints
- [ ] Validation error paths covered
- [ ] Authentication/authorization tested
- [ ] Error responses verified
- [ ] Tests can run in CI/CD pipeline

### Standards Check Checklist (for the Standards Agent, build's standards check)
- [ ] OpenAPI spec matches implementation (an agent's reading until a drift test exists)
- [ ] No undocumented endpoints
- [ ] No undocumented parameters or response fields
- [ ] Tests exercise actual HTTP layer
- [ ] Tests cover documented error codes
- [ ] Response schemas validated in tests
- [ ] Every OWASP API Security Top 10 (2023) row checked or marked `n/a`; each finding cites its ID

## Common Issues to Avoid

1. **Mock-only tests** - Tests that mock the HTTP layer don't catch routing, middleware, or serialization bugs
2. **Outdated specs** - OpenAPI spec doesn't match actual implementation
3. **Missing error documentation** - Only happy path documented
4. **Incomplete schemas** - Missing required fields, formats, or constraints
5. **No authentication tests** - Assuming auth works without testing it
