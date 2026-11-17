# Observability checklist

What a change that serves requests, runs background jobs or calls other services is checked
against. The Standards Agent (build's standards check) applies it; the options stage's architecture lens designs to
it. The full requirements, with the reasons and implementation patterns behind each line, are in
`${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` — read the section you need from
there, not the whole file.

## When it applies

- Any code that handles HTTP/GraphQL/gRPC requests
- Background workers or job processors
- Code that makes external service calls

## Core principles

1. **OpenTelemetry first** - Use the OpenTelemetry SDK for all telemetry signals (logs, metrics, traces)
2. **Distributed tracing always** - Every request has a traceable transaction ID
3. **Configuration over code** - All observability settings externalized via environment variables
4. **Reusable abstractions** - A common logger/telemetry library shared across services
5. **Progressive disclosure** - Verbosity and output targets configurable per environment

## Checklist

```
□ Logger Usage
  □ Uses common logger (NOT console.log/console.error)
  □ Logs are structured JSON format
  □ Log levels appropriate (not everything at info)
  □ No sensitive data in logs (passwords, tokens, PII)

□ Trace Context
  □ Request handlers extract trace context from headers
  □ Request-scoped logger includes traceId and spanId
  □ Long operations have dedicated spans
  □ Spans are properly ended (no memory leaks)
  □ Exceptions recorded with span.recordException()
  □ OpenTelemetry semantic conventions followed

□ Context Propagation
  □ Outgoing HTTP requests include traceparent header
  □ Message queue publishes include trace context
  □ Background jobs create root spans

□ Metrics
  □ Standard HTTP metrics exposed (requests_total, duration)
  □ No high-cardinality labels (no user IDs, request IDs)
  □ Custom metrics follow naming conventions

□ Configuration
  □ LOG_LEVEL configurable via environment
  □ LOG_OUTPUT configurable (stdout/file/both)
  □ OTEL_* variables used for tracing config
  □ No hardcoded log levels or destinations
```

## Blocker violations

These must be fixed before merge:
- `console.log` or `console.error` in production code
- Missing trace context in request handlers
- Missing context propagation in service calls (HTTP clients, message publishes)
- Sensitive data in logs
- Hardcoded log levels or output destinations
- High-cardinality metric labels

## Major (non-blocking)

- Missing spans for long database operations
- Metrics could be more granular
- Log messages could be more descriptive

## Quick reference

| Requirement | Implementation |
|-------------|----------------|
| Logger | Use `createLogger()` from `@company/observability` |
| Log Format | Structured JSON with traceId, spanId, service, level |
| Config | All via environment variables (LOG_LEVEL, etc.) |
| Tracing | OpenTelemetry SDK with W3C Trace Context |
| Propagation | HTTP headers (traceparent), message attributes |
| Metrics | Prometheus format, OpenTelemetry SDK |
| Error Recording | `span.recordException(error)` + structured log |
| Never Log | Passwords, tokens, PII, full auth headers |
