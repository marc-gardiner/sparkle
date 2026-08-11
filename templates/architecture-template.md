# System Architecture

This file documents the shape of the system — where its components live, how they are wired, and the design and integration patterns that hold across them. It is the single home for structural facts, whether descriptive (what the layout is) or prescriptive (what shape new work takes).

## Component Structure

### Components/Modules
List your project's components with their directory paths:

```
Component Name: [e.g., API Server, Web Frontend, Database Service]
- Path: [e.g., apps/api, src/frontend, services/db]
- Language: [e.g., TypeScript, Python, Go]
- Source extensions: [e.g., .ts / .tsx (React) — NEW files use these; .js/.jsx NOT permitted]
- Test Directory: [e.g., apps/api/__tests__, tests/api]
- Test Framework: [e.g., Jest, Pytest, Go testing]
```

Example:
```
API Server:
- Path: apps/api
- Language: TypeScript
- Source extensions: .ts (no JSX); .js NOT permitted for new files
- Test Directory: apps/api/src/__tests__
- Test Framework: Jest

Frontend:
- Path: apps/web
- Language: TypeScript (React)
- Source extensions: .tsx for components, .ts for hooks/utils/schemas; .js/.jsx NOT permitted for new files
- Test Directory: apps/web/src/__tests__
- Test Framework: Vitest
```

### Shared/Common Code
Document any shared libraries or common code:
- Location: [e.g., packages/common, lib/shared]
- Purpose: [e.g., Shared utilities, Type definitions]

## System Architecture

### High-Level Architecture
```
[ASCII or Mermaid diagram showing major components]

Example:
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   Client    │────▶│     API     │────▶│  Database   │
└─────────────┘     └─────────────┘     └─────────────┘
                           │
                           ▼
                    ┌─────────────┐
                    │   Service   │
                    └─────────────┘
```

### Component Responsibilities
- **[Component Name]**: [Primary responsibility, dependencies]
- **[Component Name]**: [Primary responsibility, dependencies]

### Data Flow Patterns

#### [Pattern Name]
```
[Diagram showing data flow]

Example:
User Input → Validation → Service → Database → Response
```
- **Trigger**: [What initiates this flow]
- **Steps**: [Key processing steps]
- **Output**: [Result or side effects]

## Design Patterns Used

### [Pattern Name] - [Context]
- **Problem**: [What problem does this solve]
- **Implementation**: [Where/how it's implemented]
- **Trade-offs**: [Benefits and drawbacks]
- **Example**: `path/to/file.ts:123`

## Integration Patterns

### [Integration Name]
- **Type**: [API, Event-driven, Batch, etc.]
- **Protocol**: [HTTP, gRPC, Message Queue, etc.]
- **Direction**: [Inbound, Outbound, Bidirectional]
- **Contract**: [Schema location or documentation]

<!-- AUTO-MANAGED: c4-architecture-start -->
## C4 Architecture

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to populate or refresh.
  Until /sparkle:c4 has been run for the first time, this section is a placeholder.
  Do not hand-edit between the AUTO-MANAGED markers — edits will be overwritten.
-->

C4 architecture documentation has not been generated for this project yet.

To populate this section, run `/sparkle:c4`. The command builds a complete bottom-up architecture model (Code → Component → Container → Context) and stores it under `memory-bank/c4/`. After it runs, this section will contain pointers to the generated docs and guidance on how agents should use them.

`/sparkle:c4` is idempotent — re-running only re-walks source directories whose content has changed. It is recommended for **large brownfield codebases** (≥3 components or ≥50 source files) and is auto-prompted at the end of `/sparkle:init` for projects that meet the threshold.

<!-- AUTO-MANAGED: c4-architecture-end -->

## Recent Architecture Changes

### [Date] - [Change Description]
- **What Changed**: [Architectural modification]
- **Reason**: [Why this pattern was chosen]
- **Trade-offs**: [What was gained vs lost]
- **Affected Components**: [List of components]

---

## Notes

- Keep this file updated during the BUILD phase when architectural changes occur
- Document patterns and trade-offs to help future developers understand design decisions
- Link to specific code locations where patterns are implemented
- Update diagrams to reflect current architecture
- Update Component Structure when adding new modules or services
