# Sparkle State Refresh (Existing Repos)

**Purpose**: When Sparkle State already exists, launch parallel explorer sub-agents to review the current codebase and update key Sparkle State files.

**When to run**: Sparkle State exists AND any of these conditions:
- Last refresh was more than 7 days ago (check `## Last Refreshed` in files)
- User explicitly requests refresh
- Significant changes detected (many new files, new dependencies)

#### 1.2.1: Launch Refresh Agents IN PARALLEL

Use the Task tool with `subagent_type: "Explore"` for each agent.

**Agent R1: Tech Stack Refresh**
```
Prompt: "Review and update the technology stack information. Compare current codebase against
memory-bank/technology.md and identify:
1. New dependencies or frameworks added
2. Removed or deprecated technologies
3. Version changes
4. New development commands or scripts
5. Infrastructure changes

Read the existing technology.md first, then scan the codebase.
Output ONLY the changes/additions needed, or 'NO CHANGES' if current."
```

**Agent R2: Standards + Architecture Refresh**
```
Prompt: "Review and update conventions and architecture patterns. Compare the current
codebase against memory-bank/standards.md and memory-bank/architecture.md and identify:
1. New architectural patterns introduced
2. New components or services added
3. Changed component relationships
4. New integration patterns
5. Directory structure changes
6. Guiding Principles updates:
   - Are existing Guiding Principles still accurate?
   - Should new Guiding Principles be added based on patterns that have emerged?
   - Do any code patterns suggest a principle has been violated or evolved?
   If the Guiding Principles section does not exist, identify foundational constraints
   from the codebase and add the section.
7. Testing Patterns updates:
   - Has the test framework, location, or naming convention changed?
   - Are new test grouping patterns emerging (e.g., shift from per-function to per-behavior)?
   - Has the test-to-source ratio changed significantly?
   - Are there new test utilities, fixtures, or factories?
   If the Testing Patterns section does not exist, analyze existing tests and add the section
   (covering: location, file mapping, naming, grouping, framework, scope emphasis, and
   what is deliberately not tested).

Read the existing standards.md and architecture.md first, then analyze the codebase.
Output two labelled blocks — one per file. Output ONLY the changes/additions needed,
or 'NO CHANGES' if current."
```

**Agent R3: Product Brief Refresh**
```
Prompt: "Review and update the product brief. Compare current codebase against
memory-bank/product.md and identify:
1. New features or functionality added
2. Changes to user personas or roles
3. New market indicators or domain concepts
4. Updated non-functional requirements
5. New user flows or capabilities

Read the existing product.md first, then analyze the codebase.
Output ONLY the changes/additions needed, or 'NO CHANGES' if current."
```

#### 1.2.2: Apply Refresh Updates

After all refresh agents complete:

1. **For each file with changes**:
   - Apply the identified updates
   - Add/update `## Last Refreshed: [date]` at the bottom of the file

2. **Log refresh summary**:
   ```
   SPARKLE STATE REFRESH COMPLETE
   - technology.md: [Updated/No changes]
   - standards.md: [Updated/No changes]
   - architecture.md: [Updated/No changes]
   - product.md: [Updated/No changes]
   ```

3. **Proceed to Step 1.4** (Git Environment Detection)
