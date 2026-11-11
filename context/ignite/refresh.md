# Sparkle Refresh (Existing Repos)

**Purpose**: When Sparkle is already set up, launch parallel explorer subagents to review the current codebase and update key Sparkle files.

**When to run**: Sparkle is set up AND any of these conditions:
- Last refresh was more than 7 days ago (check `## Last Refreshed` in files)
- User explicitly requests refresh
- Significant changes detected (many new files, new dependencies)

#### Launch Refresh Agents in Parallel

Use the Task tool with the `Explore` agent type for each agent. Each names its own `model` and `effort`, so none inherits the session's model.

**Agent R1: Tech Stack Refresh**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore tech stack refresh"`
```
Prompt: "Review and update the technology stack information. Compare current codebase against
.sparkle/technology.md and identify:
1. New dependencies or frameworks added
2. Removed or deprecated technologies
3. Version changes
4. New development commands or scripts
5. Infrastructure changes

Read the existing technology.md first, then scan the codebase.
Output ONLY the changes/additions needed, or 'NO CHANGES' if current."
```

**Agent R2: Standards + Architecture Refresh**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore standards and architecture refresh"`
```
Prompt: "Review and update conventions and architecture patterns. Compare the current
codebase against .sparkle/standards.md and .sparkle/architecture.md and identify:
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
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore product brief refresh"`
```
Prompt: "Review and update the product brief. Compare current codebase against
.sparkle/product.md and identify:
1. New features or functionality added
2. Changes to user personas or roles
3. New market indicators or domain concepts
4. New user flows or capabilities

Quality targets (performance, security, availability, accessibility and the like) are not
product.md's: they live in .sparkle/quality.md. Report any you find, and any surface the
project gained (a UI, an API, a model call, a data store), in a separate QUALITY block, one
line each with the file that shows it.

Read the existing product.md first, then analyze the codebase.
Output ONLY the changes/additions needed, or 'NO CHANGES' if current."
```

#### Apply Refresh Updates

After all refresh agents complete:

1. **For each file with changes**:
   - Apply the identified updates. Agent R3's QUALITY block is not applied to product.md:
     hold it for `context/ignite/quality-topology.md`, which runs later in the flow.
   - Add/update `## Last Refreshed: [date]` at the bottom of the file

2. **Log refresh summary**:
   ```
   SPARKLE REFRESH COMPLETE
   - technology.md: [Updated/No changes]
   - standards.md: [Updated/No changes]
   - architecture.md: [Updated/No changes]
   - product.md: [Updated/No changes]
   ```

3. **Proceed to** `context/ignite/ignite-flow.md § Git Environment Detection`.
