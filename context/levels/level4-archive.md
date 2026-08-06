# Level 4 Archive: Enterprise Archive

Archiving is **mandatory** for Level 4 tasks.

## Governance Principle

```
Level 4 archives are PERMANENT INSTITUTIONAL KNOWLEDGE.
Future enterprise work will reference this.
Complete, comprehensive documentation required.
```

## Archive Steps

### 1. System Documentation
- Complete system overview
- Architecture documentation
- Integration points

### 2. Architecture Documentation
- Final architecture with diagrams
- Component relationships
- Data flows

### 3. Design Decisions Compilation
- All creative phase decisions
- Rationales
- Trade-offs accepted

### 4. Implementation Details
- Technical specifications
- Key algorithms
- Configuration details

### 5. Testing Documentation
- Test strategy
- Test results
- Coverage metrics

### 6. Deployment Documentation
- Deployment procedures
- Environment configuration
- Rollback procedures

### 7. Maintenance Guide
- Operational procedures
- Monitoring setup
- Troubleshooting guide

### 8. Create Archive Package
Comprehensive archive with all artifacts.

## Archive Template

Create `memory-bank/archive/<slug>-archive.md`:

```markdown
# Archive: [System/Feature Name]

## Metadata
- Task: <slug>
- Complexity: Level 4
- Started: YYYY-MM-DD
- Completed: YYYY-MM-DD
- Duration: [X weeks/months]
- Roadmap Link: [<feat-slug>]

## Executive Summary
[High-level overview for stakeholders]

## System Overview
### Purpose
[What the system does and why]

### Scope
[What's included and excluded]

### Key Capabilities
- [Capability 1]
- [Capability 2]

## Architecture
### Overview
[Architecture description]

### Component Diagram
[Diagram or reference]

### Data Flow
[Data flow description]

### Integration Points
- [System 1]: [How integrated]
- [System 2]: [How integrated]

## Design Decisions
### [Decision 1]
- **Decision**: [What was decided]
- **Rationale**: [Why]
- **Alternatives Considered**: [What else]
- **Reference**: `memory-bank/creative/<slug>-[name].md`

### [Decision 2]
...

## Implementation
### Phases
| Phase | Duration | Outcome |
|-------|----------|---------|
| [Phase 1] | [Duration] | [Outcome] |

### Key Components
[Detailed component descriptions]

### Technical Specifications
[Key technical details]

## Testing
### Strategy
[Testing approach]

### Results
| Test Type | Count | Pass Rate |
|-----------|-------|-----------|
| Unit | [N] | [%] |
| Integration | [N] | [%] |
| E2E | [N] | [%] |

### Coverage
[Coverage metrics]

## Deployment
### Procedures
[Step-by-step deployment]

### Configuration
[Environment configuration]

### Rollback
[Rollback procedures]

## Maintenance
### Monitoring
[What to monitor]

### Common Issues
| Issue | Resolution |
|-------|------------|
| [Issue 1] | [Resolution] |

### Operational Procedures
[Regular maintenance tasks]

## Lessons Learned
[Key lessons from reflection]

Reference: `memory-bank/reflection/<slug>-reflection.md`

## References
- Reflection: `memory-bank/reflection/<slug>-reflection.md`
- Architecture Docs: `memory-bank/creative/<slug>-[*]-architecture.md`
- All Creative Docs: [List]
- Implementation Timeline: `git log <pr_target>..feature/<slug>` (the feature base ref; collapsed, == `<metadata_branch>`)

## Future Considerations
[Technical debt, enhancements, considerations]
```

## Checkpoint

```
✓ LEVEL 4 ARCHIVE COMPLETE
- System documentation created? [YES/NO]
- Architecture documented? [YES/NO]
- Design decisions compiled? [YES/NO]
- Implementation detailed? [YES/NO]
- Testing documented? [YES/NO]
- Deployment documented? [YES/NO]
- Maintenance guide prepared? [YES/NO]
- Archive package complete? [YES/NO]
- tasks/<slug>.md status COMPLETE (on the feature branch)? [YES/NO]
- PR to pr_target opened or extended? [YES/NO]

→ Next likely: merge the PR, then /sparkle:task or /sparkle:plan for the next item.
```