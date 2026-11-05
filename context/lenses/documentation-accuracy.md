# Lens: documentation-accuracy — API documentation and tests

> *Do the project's docs still match what the code does?* This lens checks the part the
> standards agent always checked: that an API the phase adds or changes is documented, and
> tested through its real interface.
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## When it applies

Read `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md` when `.sparkle/tasks/<slug>.md`
says `REST API: Yes` or mentions REST endpoints, and
`${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md` when it says `GraphQL API: Yes` or
mentions GraphQL. When it does neither, the phase has no API work: skip this lens, omit its
report section and its summary block, and report `n/a`.

## What to check

Apply each loaded file's § Verification Checklist (documentation and testing). Its OWASP table
belongs to the api-security lens, not this one.

**Blocker** when:
- a REST endpoint has no OpenAPI spec
- a GraphQL schema has no descriptions
- the API layer has only unit tests (no integration tests)
- an endpoint or operation is undocumented

## Report section

```
## API Documentation & Testing Review
- Context Loaded: [api-rest-requirements.md / api-graphql-requirements.md]
- API Type: [REST / GraphQL / Both]

### REST API Review — omit this subsection if the API is not REST
- OpenAPI Spec: [EXISTS at path / MISSING]
- Spec Completeness: [COMPLETE / INCOMPLETE - list missing items]
- Spec Validation: [PASSED / FAILED - errors]
- Integration Tests: [YES - N tests / NO - only unit tests]
- Test Coverage:
  - Happy path: [YES/NO]
  - Validation errors: [YES/NO]
  - Auth tests: [YES/NO]
  - Error format tests: [YES/NO]

### GraphQL API Review — omit this subsection if the API is not GraphQL
- Schema Location: [path / MISSING]
- Schema Descriptions: [COMPLETE / INCOMPLETE - list missing]
- Integration Tests: [YES - N tests / NO - only resolver tests]
- Test Coverage:
  - Happy path: [YES/NO]
  - Validation errors: [YES/NO]
  - Auth tests: [YES/NO]
  - Error format tests: [YES/NO]

### API Verdict
[PASS / Blocker - list issues]
```

The completion signal carries an **API Review Summary** block from it:

```
API Review Summary:
- API Type: [REST / GraphQL / Both]
- Documentation: [COMPLETE / INCOMPLETE]
- Integration Tests: [PASS - N tests covering N endpoints / MISSING]
- OpenAPI/Schema: [Validated / MISSING]
```

## Result

The completion signal's `Lens results:` line gives `documentation_accuracy: pass` or
`blocking-<N>`, or `n/a` when the phase has no API work; the build session copies it into the
Trust Ledger as `standards.documentation_accuracy`.
