# Level 3 Implementation: Intermediate Feature

## Workflow Overview

```
REVIEW DOCS → SETUP → BUILD MODULES → INTEGRATE → TEST → DOCUMENT
```

Level 3 builds significant features. Balance detailed planning with efficient execution.

## Phase 1: Review All Documentation

1. Review feature plan in `memory-bank/tasks/<slug>.md` (in the active feature-branch checkout)
2. Review ALL `memory-bank/creative/<slug>-*.md` decision documents
3. Review `memory-bank/style-guide.md` (if exists)
4. Understand component interactions

**Checkpoint:**
```
✓ DOCUMENTATION REVIEW
- Feature plan reviewed? [YES/NO]
- Creative decisions reviewed? [YES/NO]
- Component interactions understood? [YES/NO]
```

## Phase 2: Setup Development Environment

1. Create feature branch (if not already)
2. Install any new dependencies
3. Configure tools as needed

## Phase 3: Build Modules/Components Iteratively

For each module/component in the plan:

### 3a. Select Module
- Follow planned order from `memory-bank/tasks/<slug>.md`
- Check dependencies are complete

### 3b. Code Module
**Key Considerations:**
- **Modularity**: Well-defined, loosely coupled modules
- **Adherence to Design**: Strictly follow creative decisions
- **State Management**: Implement state strategy correctly
- **API Interactions**: Handle requests/responses including errors
- **Error Handling**: User-friendly messages, robust handling
- **Performance**: Avoid N+1 queries, inefficient algorithms
- **Security**: Best practices for input, auth, sensitive data

### 3c. Write & Run Unit Tests
- Test main functionality
- Test edge cases
- Test error handling
- Tests MUST pass before proceeding

### 3d. Self-Review
- Code quality check
- Run linting: `npm run lint:fix`

### 3e. Update Sparkle State
- Mark module complete in `memory-bank/tasks/<slug>.md`
- Commit the module to the feature branch with a descriptive message (the branch's `git log` is the implementation timeline — there is no progress log in v2)

**Repeat for all modules**

## Phase 4: Integration

1. Integrate all feature modules/components
2. Verify modules work together
3. Test integration points with existing system

## Phase 5: Testing

### Unit Tests
- Each function/method has tests
- Good coverage of core logic

### Integration Tests
- Test module interactions (crucial for L3)
- Test integration with existing system

### End-to-End Feature Testing
- Validate against requirements
- Test user scenarios

```bash
# Run all unit tests
npm run test:unit

# Run integration tests
SKIP_OLLAMA_TESTS=1 npm run test:integration
```

## Phase 6: Accessibility & Style (if UI involved)

- Ensure UI adheres to `memory-bank/style-guide.md`
- Check responsiveness
- Verify accessibility

## Phase 7: Documentation

1. Update `memory-bank/tasks/<slug>.md`:
   - Mark all work items complete
   - Document any deviations from plan with rationale
   - Note key decisions made during implementation and test results

2. Commit to the feature branch with a message capturing modules completed and files modified (the branch's `git log` is the implementation timeline — there is no progress log in v2)

## Final Checkpoint

```
LEVEL 3 COMPLETE
- Feature implemented per plan? [YES/NO]
- Creative designs followed? [YES/NO]
- UI adheres to style guide? [YES/NO]
- Unit tests passing? [YES/NO]
- Integration tests passing? [YES/NO]
- E2E testing successful? [YES/NO]
- Sparkle State updated? [YES/NO]

-> Next: /sparkle:reflect <slug> to create reflection document
-> Then: /sparkle:archive <slug> (recommended)
```

**Note**: For Level 3 tasks, `/sparkle:reflect` is recommended and `/sparkle:archive` is recommended for comprehensive documentation.