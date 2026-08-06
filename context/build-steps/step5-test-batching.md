### Step 5: Create Test Batches (Orchestrator Logic)

Group tests by file/component for focused execution. The orchestrator performs this grouping.

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State BEFORE batching:**
```markdown
### Current Build Step
**Step**: Step 5 - Create Test Batches
**Status**: RUNNING
**Started**: [timestamp]
```

**Batching Strategy:**
```
1. Collect all test files from TDD Agent output
2. For each test file, identify the source file(s) it tests
3. Group by:
   - Primary: Source file being tested (e.g., user-service.test.ts → user-service.ts)
   - Secondary: Feature/component area (e.g., all auth-related tests)
   - Fallback: Test file directory structure
4. Create batches of reasonable size (aim for 5-15 tests per batch)
```

**Batch Structure:**
```
TestBatch:
  batchId: string           # e.g., "batch-1-user-service"
  componentName: string     # e.g., "User Service"
  testFiles: list           # e.g., ["test_user_service.py", "user-service.test.ts"]
  sourceFiles: list         # e.g., ["user_service.py", "user-service.ts"]
  testCount: number         # e.g., 12
```

**Example Batching:**
```
Test Files Created:
- tests/test_user_service.py (8 tests) → tests user_service.py
- tests/test_auth_service.py (10 tests) → tests auth_service.py
- src/__tests__/user-resolver.test.ts (6 tests) → tests user-resolver.ts
- src/__tests__/auth-resolver.test.ts (7 tests) → tests auth-resolver.ts

Batches Created:
- Batch 1: "User Service (Python)" - test_user_service.py (8 tests)
- Batch 2: "Auth Service (Python)" - test_auth_service.py (10 tests)
- Batch 3: "Resolvers (TypeScript)" - user-resolver.test.ts, auth-resolver.test.ts (13 tests)
```

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State AFTER batching completes:**
```markdown
### Current Build Step
**Step**: Step 5 - Create Test Batches
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: Created [N] batches with [N] parallel groups

### Test Batch Configuration
**Total Batches**: [N]
**Parallel Groups**: [M]
**Batches**:
- Batch 1: [name] ([N] tests) → [source files]
- Batch 2: [name] ([N] tests) → [source files]
- ...

### Completed Steps
- ... (previous steps)
- Step 5 Create Test Batches: COMPLETE ([timestamp]) - [N] batches, [M] groups
```
