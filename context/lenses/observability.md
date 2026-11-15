# Lens: observability

> *Can the people running it see what it is doing, through logs, traces and metrics?*
> One of `build-standards-agent`'s lenses. It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## When it applies

`scripts/quality-lenses.sh` loads this lens when the change has a `service` surface:

- Any code that handles HTTP/GraphQL/gRPC requests
- Background workers or job processors
- Code that makes external service calls

When the change touches none of these, skip this lens and omit its report section and its
summary block entirely.

## What to check

Read `${CLAUDE_PLUGIN_ROOT}/context/observability-checklist.md` and check the change against
its checklist. Its **Blocker violations** are Blocker; its **Major** items are Major. For the
reason behind a line, read that section of
`${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md`.

## Report section

```
## Observability Review
- Context Loaded: `${CLAUDE_PLUGIN_ROOT}/context/observability-checklist.md`

### Logger Compliance
- Logger Implementation: [Common logger / console.log (Blocker)]
- Structured Logging: [YES / NO (Blocker)]
- Sensitive Data: [NONE / FOUND (Blocker) - list file:line]

### Tracing Compliance
- Context Extraction: [Implemented / Missing (Blocker)]
- Context Propagation: [Implemented / Missing (Blocker)]
- Span Management: [Correct / Issues found - details]

### Metrics Compliance
- Standard Metrics: [Exposed / Missing]
- Label Cardinality: [OK / High-cardinality found (Blocker)]

### Configuration Compliance
- Environment Variables: [Used / Hardcoded values (Blocker)]
- Files with Issues: [list file:line or "None"]

### Observability Verdict
[PASS / Blocker - list issues]
```

The completion signal's **Observability Summary** block comes from this section.

## Result

The completion signal's `Lens results:` line gives `observability: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `observability: <N>`, the number of findings tagged
`observability`, under `advise`, and `observability: n/a` when the change touches no service
code; `scripts/quality-evidence.sh` reads it from the report the hook keeps.