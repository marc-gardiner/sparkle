# Lens: api-security

> *Does the API resist the OWASP API Security Top 10 risks?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6b). It is loaded
> when `scripts/quality-lenses.sh` lists it, which it does only when `scripts/api-surface.sh`
> says the change is API work (or cannot tell). Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## What to check

The `Lenses:` line for this lens quotes `api-surface.sh`'s answer. Read the checklist for the
API the change touches, and only its **Security Requirements — OWASP API Security Top 10
(2023)** section:

- a REST flag or an OpenAPI/Swagger schema → `${CLAUDE_PLUGIN_ROOT}/context/api-rest-requirements.md`
- a GraphQL flag or a GraphQL schema → `${CLAUDE_PLUGIN_ROOT}/context/api-graphql-requirements.md`
- both, an AsyncAPI or protobuf schema, or `uncertain` → both files

Check every endpoint or operation the phase adds or changes against each row of the table. A
finding cites the row's ID (`API1:2023`) and the `file:line` where the control is missing, and
takes its severity from the table's "Blocker when" column. A row the diff cannot touch is
`n/a`, not a pass. Each Blocker row also needs a test that tries the attack; a missing one is a
finding on that row.

The rest of those files (the OpenAPI or schema documentation, the integration tests) is not
this lens: the documentation-accuracy lens applies it.

## Report section

```
## API Security Review (OWASP API Security Top 10 2023)
- Context Loaded: [api-rest-requirements.md / api-graphql-requirements.md]
- Findings: [ID — file:line — what is missing, one per line, or "None"]
- Rows n/a: [IDs]

### API Security Verdict
[PASS / Blocker - list IDs]
```

## Result

The completion signal's `Lens results:` line gives `api_security: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `api_security: <N>`, the number of findings tagged
`api-security`, under `advise`; the build session copies it into the Trust Ledger as
`standards.api_security` (`n/a` there when this lens was not loaded).