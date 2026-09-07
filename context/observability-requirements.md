# Observability Requirements

This document defines the **mandatory observability standards** for all applications and services in this project. These requirements ensure consistent, production-grade observability across the entire system.

## Core Principles

1. **OpenTelemetry First** - Use OpenTelemetry SDK for all telemetry signals (logs, metrics, traces)
2. **Distributed Tracing Always** - Every request must have a traceable transaction ID
3. **Configuration Over Code** - All observability settings externalized via environment variables
4. **Reusable Abstractions** - Common logger/telemetry library shared across services
5. **Progressive Disclosure** - Verbosity and output targets configurable per environment

---

## 1. OpenTelemetry Standards

### 1.1 Required Signals

All services MUST implement these three pillars:

| Signal | Purpose | OpenTelemetry Component |
|--------|---------|------------------------|
| **Traces** | Distributed request tracing | `@opentelemetry/sdk-trace-*` |
| **Metrics** | Quantitative measurements | `@opentelemetry/sdk-metrics` |
| **Logs** | Structured event records | `@opentelemetry/sdk-logs` (or bridge to existing logger) |

### 1.2 Semantic Conventions

Follow OpenTelemetry Semantic Conventions for:
- **HTTP** attributes: `http.method`, `http.status_code`, `http.url`, `http.route`
- **Database** attributes: `db.system`, `db.name`, `db.operation`, `db.statement`
- **Messaging** attributes: `messaging.system`, `messaging.destination`, `messaging.operation`
- **Service** attributes: `service.name`, `service.version`, `service.instance.id`
- **Error** attributes: `exception.type`, `exception.message`, `exception.stacktrace`

### 1.3 Resource Attributes

Every service MUST set these resource attributes:

```typescript
// Required resource attributes
const resource = new Resource({
  [SemanticResourceAttributes.SERVICE_NAME]: process.env.SERVICE_NAME,
  [SemanticResourceAttributes.SERVICE_VERSION]: process.env.SERVICE_VERSION || 'unknown',
  [SemanticResourceAttributes.SERVICE_INSTANCE_ID]: process.env.HOSTNAME || generateInstanceId(),
  [SemanticResourceAttributes.DEPLOYMENT_ENVIRONMENT]: process.env.NODE_ENV || 'development',
});
```

---

## 2. Distributed Tracing

### 2.1 Transaction ID Requirements

**MANDATORY**: Every operation MUST have a unique, persistent transaction ID that:

1. **Persists** across the entire request lifecycle
2. **Propagates** across service boundaries (APIs, queues, events)
3. **Appears** in all logs related to that transaction
4. **Is externally settable** via incoming request headers

### 2.2 Context Propagation

Use W3C Trace Context standard for propagation:

| Protocol | Header | Format |
|----------|--------|--------|
| HTTP | `traceparent` | `00-{trace-id}-{span-id}-{flags}` |
| HTTP | `tracestate` | Vendor-specific key=value pairs |
| gRPC | `grpc-trace-bin` | Binary encoded trace context |
| Message Queue | Message attribute/header | Same W3C format |

### 2.3 Correlation ID Fallback

When integrating with systems that don't support W3C Trace Context:

```typescript
// Accept legacy correlation IDs and convert to trace context
const correlationId = req.headers['x-correlation-id']
  || req.headers['x-request-id']
  || generateNewTraceId();

// Include both in outgoing requests for backward compatibility
res.setHeader('x-correlation-id', correlationId);
res.setHeader('traceparent', formatTraceparent(correlationId));
```

### 2.4 Span Naming Conventions

Follow these patterns for span names:

| Operation Type | Pattern | Example |
|---------------|---------|---------|
| HTTP Server | `{method} {route}` | `GET /api/users/:id` |
| HTTP Client | `HTTP {method}` | `HTTP POST` |
| Database | `{db.operation} {db.name}.{table}` | `SELECT users` |
| Queue Publish | `{queue} send` | `orders-queue send` |
| Queue Process | `{queue} process` | `orders-queue process` |
| Internal | `{component}.{operation}` | `UserService.createUser` |

---

## 3. Logging Standards

### 3.1 Structured Logging

ALL logs MUST be structured JSON with these fields:

```typescript
interface LogEntry {
  // Required fields
  timestamp: string;        // ISO 8601 format
  level: LogLevel;          // trace, debug, info, warn, error, fatal
  message: string;          // Human-readable message

  // Trace correlation (MANDATORY when in request context)
  traceId?: string;         // OpenTelemetry trace ID
  spanId?: string;          // OpenTelemetry span ID
  transactionId?: string;   // Business transaction ID (if different)

  // Service identification
  service: string;          // Service name
  version: string;          // Service version
  environment: string;      // deployment environment

  // Optional context
  [key: string]: unknown;   // Additional structured data
}
```

### 3.2 Log Levels

| Level | When to Use | Production Default |
|-------|------------|-------------------|
| `trace` | Fine-grained debugging, method entry/exit | OFF |
| `debug` | Detailed debugging information | OFF |
| `info` | Normal operational events | ON |
| `warn` | Potentially harmful situations | ON |
| `error` | Error events that allow continued operation | ON |
| `fatal` | Severe errors causing premature termination | ON |

### 3.3 Never Log

**BLOCKING VIOLATIONS** - Never log these:

- Passwords, tokens, API keys, secrets
- Full credit card numbers (mask to last 4 digits)
- Social Security Numbers or government IDs
- Full authentication headers
- PII in unmasked form (configure masking)
- Stack traces at info level (error/fatal only)

---

## 4. Configuration Requirements

### 4.1 Environment Variables

All observability behavior MUST be configurable via environment variables:

```bash
# Log Configuration
LOG_LEVEL=info                    # trace|debug|info|warn|error|fatal
LOG_FORMAT=json                   # json|text (text for local dev only)
LOG_OUTPUT=stdout                 # stdout|file|both
LOG_FILE_PATH=/var/log/app.log   # Required if LOG_OUTPUT includes file
LOG_FILE_MAX_SIZE=100M           # Max file size before rotation
LOG_FILE_MAX_FILES=5             # Number of rotated files to keep

# Trace Configuration
OTEL_EXPORTER_OTLP_ENDPOINT=http://collector:4318
OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf  # http/protobuf|grpc
OTEL_SERVICE_NAME=my-service
OTEL_SERVICE_VERSION=1.0.0
OTEL_TRACES_SAMPLER=parentbased_traceidratio
OTEL_TRACES_SAMPLER_ARG=0.1     # 10% sampling in production

# Metrics Configuration
METRICS_ENABLED=true
METRICS_PORT=9090                # Prometheus scrape port
METRICS_PATH=/metrics

# Feature Flags
OTEL_SDK_DISABLED=false          # Disable all telemetry (testing)
LOG_INCLUDE_CALLER=true          # Include file:line in logs
LOG_REDACT_PATTERNS=password,secret,token,apiKey  # Fields to redact
```

### 4.2 Configuration Defaults

Provide sensible defaults for development:

```typescript
const defaultConfig: ObservabilityConfig = {
  log: {
    level: 'debug',              // More verbose in dev
    format: 'text',              // Human-readable in dev
    output: 'stdout',
    includeTimestamp: true,
    includeCaller: true,
  },
  trace: {
    enabled: true,
    samplingRatio: 1.0,          // 100% in dev
    exporterEndpoint: undefined, // Console exporter in dev
  },
  metrics: {
    enabled: true,
    port: 9090,
  },
};
```

### 4.3 Configuration Validation

Fail fast on invalid configuration:

```typescript
function validateObservabilityConfig(config: ObservabilityConfig): void {
  // Validate log level
  if (!VALID_LOG_LEVELS.includes(config.log.level)) {
    throw new ConfigurationError(
      `Invalid LOG_LEVEL: ${config.log.level}. Must be one of: ${VALID_LOG_LEVELS.join(', ')}`
    );
  }

  // Validate file output configuration
  if (config.log.output.includes('file') && !config.log.filePath) {
    throw new ConfigurationError(
      'LOG_FILE_PATH required when LOG_OUTPUT includes file'
    );
  }

  // Validate OTLP endpoint when tracing enabled
  if (config.trace.enabled && process.env.NODE_ENV === 'production' && !config.trace.exporterEndpoint) {
    throw new ConfigurationError(
      'OTEL_EXPORTER_OTLP_ENDPOINT required in production when tracing enabled'
    );
  }
}
```

---

## 5. Reusable Logger Library

### 5.1 Logger Interface

All services MUST use a common logger abstraction:

```typescript
interface Logger {
  // Core logging methods
  trace(message: string, context?: LogContext): void;
  debug(message: string, context?: LogContext): void;
  info(message: string, context?: LogContext): void;
  warn(message: string, context?: LogContext): void;
  error(message: string, error?: Error, context?: LogContext): void;
  fatal(message: string, error?: Error, context?: LogContext): void;

  // Child logger with bound context
  child(context: LogContext): Logger;

  // Request-scoped logger (automatically includes trace context)
  withTraceContext(traceContext: TraceContext): Logger;
}

interface LogContext {
  [key: string]: unknown;
}

interface TraceContext {
  traceId: string;
  spanId: string;
  transactionId?: string;
}
```

### 5.2 Logger Factory

```typescript
// Create logger instance - used once at service startup
const logger = createLogger({
  service: process.env.SERVICE_NAME,
  version: process.env.SERVICE_VERSION,
});

// Create request-scoped child logger
app.use((req, res, next) => {
  const span = trace.getActiveSpan();
  req.logger = logger.withTraceContext({
    traceId: span?.spanContext().traceId,
    spanId: span?.spanContext().spanId,
    transactionId: req.headers['x-transaction-id'],
  });
  next();
});
```

### 5.3 Logger Implementation Location

The common logger library SHOULD be:
- In a shared package (monorepo) or separate npm package
- Located at: `packages/observability/` or `libs/observability/`
- Exported types and factory function

---

## 6. Metrics Requirements

### 6.1 Standard Metrics

All services MUST expose these metrics:

**HTTP Server Metrics:**
```
http_requests_total{method, route, status_code}     # Counter
http_request_duration_seconds{method, route}        # Histogram
http_requests_in_flight{method, route}              # Gauge
```

**Process Metrics:**
```
process_cpu_seconds_total                           # Counter
process_resident_memory_bytes                       # Gauge
nodejs_eventloop_lag_seconds                        # Histogram (Node.js)
nodejs_active_handles_total                         # Gauge (Node.js)
```

**Custom Business Metrics:**
```
{service}_operations_total{operation, status}       # Counter
{service}_operation_duration_seconds{operation}     # Histogram
{service}_queue_depth{queue}                        # Gauge
```

### 6.2 Metric Naming Conventions

Follow Prometheus naming conventions:
- Use snake_case
- Use base units (seconds, bytes, not milliseconds, megabytes)
- Suffix with unit: `_seconds`, `_bytes`, `_total`
- Prefix with service/subsystem name

### 6.3 Cardinality Limits

**BLOCKING**: Avoid high-cardinality labels:
- Never use user IDs, session IDs, or request IDs as labels
- Never use unbounded strings as labels
- Limit enum-like labels to <100 values
- Use histograms for timing, not labels

---

## 7. Service Interface Propagation

### 7.1 HTTP/REST APIs

```typescript
// Server: Extract and set context
app.use((req, res, next) => {
  const context = propagation.extract(ROOT_CONTEXT, req.headers);
  context.with(context, () => next());
});

// Client: Inject context into outgoing requests
async function makeRequest(url: string, options: RequestOptions) {
  const headers = {};
  propagation.inject(context.active(), headers);
  return fetch(url, { ...options, headers: { ...options.headers, ...headers } });
}
```

### 7.2 GraphQL APIs

```typescript
// Apollo Server context injection
const server = new ApolloServer({
  plugins: [{
    requestDidStart() {
      return {
        didResolveOperation(requestContext) {
          const span = trace.getActiveSpan();
          requestContext.contextValue.traceId = span?.spanContext().traceId;
          requestContext.contextValue.logger = logger.withTraceContext({...});
        }
      };
    }
  }]
});
```

### 7.3 Message Queues / Events

```typescript
// Producer: Inject context into message
function publishMessage(queue: string, message: Message) {
  const carrier: Record<string, string> = {};
  propagation.inject(context.active(), carrier);

  return queueClient.publish(queue, {
    ...message,
    headers: { ...message.headers, ...carrier },
  });
}

// Consumer: Extract context from message
function processMessage(message: Message) {
  const ctx = propagation.extract(ROOT_CONTEXT, message.headers);
  return context.with(ctx, async () => {
    const span = tracer.startSpan(`${queue} process`);
    try {
      await handleMessage(message);
    } finally {
      span.end();
    }
  });
}
```

### 7.4 Background Jobs / Cron

```typescript
// Create root span for background job
function runScheduledJob(jobName: string, handler: () => Promise<void>) {
  const span = tracer.startSpan(jobName, {
    attributes: {
      'job.type': 'scheduled',
      'job.name': jobName,
    }
  });

  return context.with(trace.setSpan(context.active(), span), async () => {
    const jobLogger = logger.withTraceContext({
      traceId: span.spanContext().traceId,
      spanId: span.spanContext().spanId,
    });

    try {
      jobLogger.info(`Starting scheduled job: ${jobName}`);
      await handler();
      jobLogger.info(`Completed scheduled job: ${jobName}`);
    } catch (error) {
      jobLogger.error(`Failed scheduled job: ${jobName}`, error);
      span.recordException(error);
      span.setStatus({ code: SpanStatusCode.ERROR });
      throw error;
    } finally {
      span.end();
    }
  });
}
```

---

## 8. Error Handling & Exceptions

### 8.1 Exception Recording

All caught exceptions MUST be recorded in the active span:

```typescript
try {
  await riskyOperation();
} catch (error) {
  const span = trace.getActiveSpan();
  span?.recordException(error);
  span?.setStatus({ code: SpanStatusCode.ERROR, message: error.message });

  logger.error('Operation failed', error, { operation: 'riskyOperation' });
  throw error; // or handle appropriately
}
```

### 8.2 Error Context

Include relevant context in error logs:

```typescript
logger.error('Database query failed', error, {
  query: 'SELECT * FROM users WHERE id = ?',  // Sanitized query
  params: ['user-123'],                        // Safe parameters only
  duration_ms: 150,
  database: 'users-db',
});
```

---

## 9. Testing Requirements

### 9.1 Observability Tests

The TDD Agent MUST include tests for:

```typescript
describe('Observability', () => {
  describe('Logger', () => {
    it('should include traceId in log output when in request context');
    it('should respect LOG_LEVEL configuration');
    it('should write to file when LOG_OUTPUT=file');
    it('should redact sensitive fields matching LOG_REDACT_PATTERNS');
    it('should fail fast on invalid configuration');
  });

  describe('Tracing', () => {
    it('should propagate trace context through HTTP requests');
    it('should create child spans for nested operations');
    it('should record exceptions in spans');
    it('should respect sampling configuration');
  });

  describe('Metrics', () => {
    it('should expose http_requests_total metric');
    it('should expose http_request_duration_seconds metric');
    it('should include correct labels on metrics');
  });
});
```

### 9.2 Integration Test Verification

Verify trace propagation in integration tests:

```typescript
it('should propagate trace context across service calls', async () => {
  const response = await request(app)
    .get('/api/users/123')
    .set('traceparent', '00-abc123-def456-01');

  expect(response.headers['traceparent']).toMatch(/^00-abc123-/);
  expect(mockExternalService).toHaveBeenCalledWith(
    expect.objectContaining({
      headers: expect.objectContaining({
        traceparent: expect.stringContaining('abc123'),
      }),
    })
  );
});
```

---

## 10. Standards Check Checklist

The Standards Agent (build Step 8a) MUST verify:

### Observability Compliance (MANDATORY)

- [ ] **Logger Usage**: Uses common logger, not console.log/console.error
- [ ] **Trace Context**: All logs include traceId when in request context
- [ ] **Structured Logging**: Logs are structured JSON, not string concatenation
- [ ] **Appropriate Level**: Log levels match severity (not everything at info)
- [ ] **No Sensitive Data**: No secrets, tokens, or PII in logs
- [ ] **Configuration**: All settings read from environment variables
- [ ] **Span Creation**: Long operations have dedicated spans
- [ ] **Error Recording**: Exceptions recorded in spans with span.recordException()
- [ ] **Context Propagation**: Outgoing requests include trace headers
- [ ] **Semantic Conventions**: OpenTelemetry semantic conventions followed

### Blocking Violations

These MUST be fixed before merge:
- `console.log` or `console.error` in production code
- Hardcoded log levels or output destinations
- Missing trace context in request handlers
- Sensitive data in logs
- Missing context propagation in service calls
- High-cardinality metric labels

---

## 11. Implementation Patterns

### 11.1 Express.js

```typescript
import { trace, context, propagation } from '@opentelemetry/api';
import { createLogger } from '@company/observability';

const logger = createLogger({ service: 'api-gateway' });

// Middleware: Extract trace context and create request logger
app.use((req, res, next) => {
  const ctx = propagation.extract(ROOT_CONTEXT, req.headers);
  context.with(ctx, () => {
    const span = trace.getActiveSpan();
    req.logger = logger.withTraceContext({
      traceId: span?.spanContext().traceId,
      spanId: span?.spanContext().spanId,
    });
    next();
  });
});

// Route handler
app.get('/api/users/:id', async (req, res) => {
  req.logger.info('Fetching user', { userId: req.params.id });
  // ...
});
```

### 11.2 GraphQL Resolvers

```typescript
const resolvers = {
  Query: {
    user: async (_, { id }, context) => {
      context.logger.info('Resolving user', { userId: id });

      const span = tracer.startSpan('UserService.getById');
      try {
        return await userService.getById(id);
      } finally {
        span.end();
      }
    }
  }
};
```

### 11.3 Background Workers

```typescript
async function processJob(job: Job) {
  // Extract context from job metadata
  const ctx = propagation.extract(ROOT_CONTEXT, job.metadata);

  return context.with(ctx, async () => {
    const span = tracer.startSpan(`process-${job.type}`);
    const jobLogger = logger.withTraceContext({
      traceId: span.spanContext().traceId,
      spanId: span.spanContext().spanId,
      jobId: job.id,
    });

    try {
      jobLogger.info('Processing job', { jobType: job.type });
      await handleJob(job, jobLogger);
      jobLogger.info('Job completed');
    } catch (error) {
      jobLogger.error('Job failed', error);
      span.recordException(error);
      throw error;
    } finally {
      span.end();
    }
  });
}
```

---

## 12. Dependency Recommendations

### Node.js / TypeScript

```json
{
  "dependencies": {
    "@opentelemetry/api": "^1.x",
    "@opentelemetry/sdk-node": "^0.x",
    "@opentelemetry/auto-instrumentations-node": "^0.x",
    "@opentelemetry/exporter-trace-otlp-http": "^0.x",
    "@opentelemetry/exporter-metrics-otlp-http": "^0.x",
    "@opentelemetry/semantic-conventions": "^1.x",
    "pino": "^8.x"
  }
}
```

### Python

```
opentelemetry-api
opentelemetry-sdk
opentelemetry-exporter-otlp
opentelemetry-instrumentation
structlog
```

### Go

```
go.opentelemetry.io/otel
go.opentelemetry.io/otel/sdk
go.opentelemetry.io/otel/exporters/otlp/otlptrace
go.uber.org/zap
```

---

## Quick Reference Card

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

---

*This document is referenced by: TDD Agent, Standards Agent, Documentation Agent, and Architecture Design Agent.*
