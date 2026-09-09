# C4 Manifest

## Run Metadata

- **Plugin Version**: [eval-fixture]
- **Last Run ID**: eval-run-0000
- **Last Run At**: 2026-09-01T00:00:00Z
- **Hash Strategy**: file-signature
- **Scope**: full
- **Levels Built**: code,component,container,context

## Code-Level Entries

<!-- AUTO-MANAGED: code-entries -->

| Directory | Hash Strategy | Content Hash | Last Walked | Status | Doc |
|-----------|--------------|--------------|-------------|--------|-----|
| src/orders | file-signature | deadbeef | 2026-09-01T00:00:00Z | up-to-date | .sparkle/c4/code/c4-code-src-orders.md |

<!-- /AUTO-MANAGED: code-entries -->

## Component-Level Entries

<!-- AUTO-MANAGED: component-entries -->

| Component | Constituent Code Docs | Lifecycle Hash | Last Synthesized | Status | Doc |
|-----------|----------------------|----------------|------------------|--------|-----|
| Order Management | .sparkle/c4/code/c4-code-src-orders.md | cafebabe | 2026-09-01T00:00:00Z | up-to-date | .sparkle/c4/components/c4-component-order-management.md |

<!-- /AUTO-MANAGED: component-entries -->

## Container-Level Entries

<!-- AUTO-MANAGED: container-entries -->

| Container | Class | Primary IaC Resource | Image Trace | Components | Last Synthesized | Status | Doc |
|-----------|-------|---------------------|-------------|------------|------------------|--------|-----|
| orders-api | service | orders-api-deployment | traced | Order Management | 2026-09-01T00:00:00Z | up-to-date | .sparkle/c4/containers/c4-container-orders-api.md |

<!-- /AUTO-MANAGED: container-entries -->
