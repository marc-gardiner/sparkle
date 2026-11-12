# UI/UX design — a lens of the options stage

`context/spec/design-options.md` loads this file when a task has an open **UI/UX** decision.
The shared rules (what to read first, the file name, 2-4 real options, the decision marker) are
in that file; this one holds what is specific to interface design.

Output: `.sparkle/design/<slug>-<feature>-uiux.md`

## Read first

Beyond what `design-options.md` has you read, take the profile's Principles, Layout, Architecture,
Stack and Personas sections, and `.sparkle/quality.md` (the accessibility level, WCAG, and any
other target the design is held to). The profile does not record existing journeys, language
support or browser support: read the code and the project's own docs, or ask.

The design has to:

- follow the profile's Principles and the frontend patterns in use;
- serve the personas, and fit the existing user journeys;
- meet the accessibility level;
- support the required languages and platforms.

## Method

1. **Users.** Who they are, their goals, the key use cases, the accessibility requirements, the
   devices and screen sizes.
2. **Flow.** Entry points, key interactions, decision points, exit points, error states.
3. **Options.** 2-4 distinct approaches. For each: approach, user flow, key UI elements, pros,
   cons, and Usability, Accessibility and Implementation Complexity rated High, Medium or Low.
4. **Evaluate.** Usability, accessibility (WCAG), consistency with existing patterns,
   responsiveness, performance, implementation effort.
5. **Decide.** A choice that traces to user benefit, with accessibility notes, guidance for the
   developer and the limits you accept.

## Output template

```markdown
# UI/UX Decision: [Feature Name]

**Created**: [Date]
**Status**: DECIDED
**Decision Type**: UI/UX

## User Context

### Target Users
- **Primary**: [User type and characteristics]
- **Secondary**: [User type and characteristics]

### User Goals
1. [Goal]

### Use Cases
| Use Case | User | Goal | Frequency |
|----------|------|------|-----------|
| [UC1] | [Who] | [What] | [How often] |

### Constraints
- **Devices**: [Supported devices and breakpoints]
- **Accessibility**: [WCAG level, specific requirements]
- **Existing Patterns**: [UI patterns that must be followed]

## User Flow

### Flow Diagram
```
[Entry] → [Step 1] → [Step 2] → [Decision Point]
                                      ↓
                              [Option A] / [Option B]
                                      ↓
                                  [Exit]
```

### Flow Description
1. **Entry**: [How users arrive]
2. **Step 1**: [First interaction]
3. **Decision Point**: [Where users choose]
4. **Exit**: [How users complete]

### Error States
| Error | Cause | User Recovery |
|-------|-------|---------------|
| [Error] | [Why] | [How to fix] |

## Options Explored

### Option 1: [Name]
- **Approach**: [Detailed description]
- **Wireframe/Layout**:
  ```
  ┌─────────────────────────────┐
  │  [Header]                   │
  ├─────────────────────────────┤
  │  [Main Content Area]        │
  ├─────────────────────────────┤
  │  [Actions/Footer]           │
  └─────────────────────────────┘
  ```
- **User Flow**: [Step-by-step interaction]
- **Pros**:
  - [Pro]
- **Cons**:
  - [Con]
- **Usability**: [High/Medium/Low]
- **Accessibility**: [High/Medium/Low]
- **Implementation Complexity**: [High/Medium/Low]

### Option 2: [Name]
[Same structure]

## Evaluation Matrix

| Criteria | Option 1 | Option 2 | Option 3 |
|----------|----------|----------|----------|
| Usability | | | |
| Accessibility | | | |
| Consistency | | | |
| Responsiveness | | | |
| Performance | | | |
| Implementation | | | |

## Decision

**Chosen**: Option [N] - [Name]

### Rationale
[Why this design, in terms of user benefit]

### Trade-offs Accepted
- [Trade-off and mitigation]

## Design Specifications

### Layout
- **Desktop**: [Layout]
- **Tablet**: [Layout]
- **Mobile**: [Layout]

### Key Components
| Component | Purpose | Behavior |
|-----------|---------|----------|
| [Name] | [Why] | [How it works] |

### Interactions
| Trigger | Action | Feedback |
|---------|--------|----------|
| [User action] | [What happens] | [Visual or audio feedback] |

### Responsive Behavior
| Breakpoint | Changes |
|------------|---------|
| < 640px | [Mobile adaptations] |
| 640-1024px | [Tablet adaptations] |
| > 1024px | [Desktop layout] |

### Accessibility Requirements
- [ ] Keyboard navigation
- [ ] Screen reader compatibility
- [ ] Color contrast (WCAG AA)
- [ ] Visible focus indicators
- [ ] Accessible error messages

## Implementation Guidelines

### For Developers
1. [Guideline]

### Component Structure
```
[ComponentName]/
├── [Component].tsx
├── [Component].test.tsx
├── use[Something].ts
└── [helper].ts
```
Every node in this tree carries an explicit, correct extension, hooks, utilities, types and
schemas included. Take each extension from the profile's Layout table (its `New files` column,
by directory and role), not from the neighbouring component. This tree is the pin the build
agent follows, so a missing or wrong extension here becomes a guess at build time.

### Recommended Libraries/Patterns
- [Library or pattern, and why]

## Validation Checklist

- [ ] Meets all user goals
- [ ] Accessible per requirements
- [ ] Consistent with existing patterns
- [ ] Follows the profile's Principles and component architecture
- [ ] Responsive across devices
- [ ] Performance acceptable
- [ ] Implementation feasible

## Next Steps

1. [Step]
```

## Notes

- Every decision traces back to a user benefit.
- Design for accessibility from the start, not as a later pass.
- Be specific. A vague design becomes guesswork at build time.
- Cover empty, error and loading states.
- Respect the existing patterns: consistency helps usability.
