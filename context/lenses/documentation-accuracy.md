# Lens: documentation-accuracy — API documentation and tests

> *Do the project's docs still match what the code does?* This lens checks the part the
> standards agent always checked: that an API the phase adds or changes is documented, and
> tested through its real interface.
> One of `build-standards-agent`'s lenses. It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## What the script checks, and what you check

documentation-accuracy has two halves (`docs/quality-programme-design.md § Documentation accuracy, read from the docs`):

- **The script's half is the reading.** `scripts/doc-accuracy.sh`, run by
  `scripts/quality-evidence.sh` for every phase, counts the references in the project's README,
  CONTRIBUTING and `docs/` Markdown that do not resolve after the change: repo paths, links,
  anchors, `npm run` / `pnpm run` scripts and `bash`/`python`/`node` file arguments. That count
  is the dimension's evidence line. Do not re-check those references, and do not count them.
- **Your half is what a script cannot judge:** whether the docs still say what the code does.
  Here that means the API work below: is the API documented, and does the documentation match
  the code. A finding you raise still blocks under `enforce`, at the standards check.

## When it applies

Only when the phase is API work. A script decides that, not you: `scripts/quality-lenses.sh`
lists this lens as `skip` unless `scripts/api-surface.sh` says yes (the task file flags
`REST API: Yes` or `GraphQL API: Yes`, or a changed file is an interface schema), so you are
handed this lens only for API work. Its `Lenses:` line quotes the answer. Read the checklist for
the API it names:

- a REST flag or an OpenAPI/Swagger schema → `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md`
- a GraphQL flag or a GraphQL schema → `${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md`
- both, an AsyncAPI or protobuf schema, or `uncertain` → both files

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
`blocking-<N>` (its Blockers) under `enforce`, and `documentation_accuracy: <N>`, the number of
findings tagged `documentation-accuracy`, under `advise`; `scripts/standards-report-check.sh`
checks it against your findings. It is not the evidence line's reading: that is
`scripts/doc-accuracy.sh`'s count (above). Never `n/a`: the script already found API
work. When it found none, this lens was not handed to you, and you leave the field out.