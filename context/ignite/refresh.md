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

3. **Proceed to `§ Learner Loop — SBOM Refresh`** if `.sparkle/.local/learning/skill-map.yaml`
   exists, else `context/ignite/ignite-flow.md § Git Environment Detection`.

---

#### Learner Loop — SBOM Refresh (only when learner files already exist)

Per `docs/learner-loop-design.md` § 4.0: SBOM regeneration rides this same refresh pass rather
than inventing a second cadence. **Skip this sub-step entirely** (no message, proceed straight
to `context/ignite/ignite-flow.md § Git Environment Detection`) when
`.sparkle/.local/learning/skill-map.yaml` does not exist — a project that never opted into the
Learner Loop (`context/ignite/sbom-init.md`) is unaffected.

**1. Regenerate the SBOMs.** Re-run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/licence-scan.sh --sources .`
and, for each `build:` line, the tool `context/ignite/sbom-init.md § Pick the Ecosystem and SBOM Tool`
names for that ecosystem, run in the folder the line names, overwriting
`.sparkle/.local/learning/sbom/<name>`. If any tool is missing or any command errors, report
`Learner Loop: SBOM refresh skipped (<ecosystem> <folder or file>: <reason>)`
in the refresh summary and stop here — leave `skill-map.yaml` untouched rather than diffing
against a stale or partial set of SBOMs.

**2. Diff direct components.** Take the refreshed SBOMs' pooled direct-dependency list (the root
component's `dependsOn` graph, same as `context/ignite/sbom-init.md § Derive the Skill Map` describes) and
compare it against the union of every arm's `components:` list in `skill-map.yaml`:

- **New component that heuristically matches an existing arm** (shares an npm scope or
  name-prefix family with one of that arm's current components, or the SBOM's own `group`
  field ties it to the same origin — e.g. `express-session` alongside an `express` already on
  the `web-framework` arm) → **fold in silently**: append it to that arm's `components:` list,
  no confirmation needed (mirrors this flow's own low-stakes-update handling above).
- **New component with no heuristic match to any arm** → **surface as a candidate new arm**
  for the human to confirm or reassign, in the same refresh summary:
  ```
  Learner Loop: new component <pkg> doesn't match an existing arm.
    1. Create a new arm for it
    2. Assign it to an existing arm: <list of arm-ids>
    3. Skip for now (leave unassigned; asked again next refresh)
  Choose [1/2/3]:
  ```
  On (1), prompt for the new arm's display name and write it with the same placeholder
  scores `context/ignite/sbom-init.md § Derive the Skill Map` uses (`steer: 3, hands: 1, confidence: L`). If this component
  matches a `future_arms` entry's expected arrival, promote that entry to a real arm instead of
  creating a duplicate (§ 3.5 — "turns solid the day the SBOM actually gains it").
- **A component previously listed on an arm that's gone from the direct-dependency list** →
  **flag the arm, never delete it or the component**: append an evidence line
  `"[DATE]: <pkg> no longer in the dependency graph — arm may need review"` to that arm.
  Removing the arm or the component entry is a human edit, never automatic (§ 4.0 — "retiring
  an arm changes what the human is being taught to justify and shouldn't happen without them
  seeing it").

**3. Update `as_of`** in both the SBOMs' refresh (implicit, they're regenerated) and
`skill-map.yaml` to today's date, then write.

**4. Add to the refresh summary**:
```
- Learner Loop (skill-map.yaml): [N new components folded in / N new-arm candidates / N arms flagged / No changes]
```

5. **Proceed to** `context/ignite/ignite-flow.md § Git Environment Detection`.
