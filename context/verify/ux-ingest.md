# Verify — drafting `ux-patterns.md` on the first walk

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/context/verify/e2e.md` (Step 4.5) when the browser walk
ran with `ux_first_walk` set: the phase gate found no `.sparkle/ux-patterns.md`
(`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`, check 3). Verify sends
`e2e-walker-agent` through the live app in its draft mode and drafts the file, so the next walk's UX-conformance
pass has something to check against. There is no separate command for it.

> **What ships is a draft, deliberately.** One agent walks one live app and drafts the Dialogs /
> Drawer / Tabs / Forms / Empty-States / Toasts / Loading sections. It is a starting point for a
> human to correct, not an authority.
>
> The full multi-source ingest — Figma + Storybook + design-doc parsing,
> ambiguity-resolution interview, conflict blocks, drift detection — is **unbuilt**.
> It is listed, unscheduled, in `ROADMAP.md` Phase 55 ("E2E and `ux-patterns.md` ideas").
> Treat every mention of it below as "if it is ever built", not "in the next release".

A hand-written `ux-patterns.md` is a **first-class supported input** to `/sparkle:verify`. A
team that writes its own from `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` before the
first walk is never drafted over: the gate finds the file and `ux_first_walk` is never set.

---

## When it runs

All of these hold:

- `ux_first_walk` is set (no `ux-patterns.md` found by the gate's lookup).
- `--skip-ux-check` was not passed and `default_skip_ux_check` is not true. Either means the user
  wants no UX work, so there is no draft either.
- The walk reached Step 4: the base URL was reachable and the walkers ran.

It runs after the synthesizer, whatever the result was: how the screens look and behave does not
depend on whether the journey passed. The UX-conformance pass did not run in this walk (there was
nothing to conform to), and the report says so: the synthesizer is told to write
`Skipped: no ux-patterns.md yet. A draft is on the chore/sparkle-admin PR for review.` in its
UX Pattern Conformance section.

## Sparkle Integration

**Reads:**
- `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` — base scaffold
- `.sparkle/e2e-config.md` — base URL and the persona to walk as (looked up as `e2e-gate.md` says)
- `.sparkle/profile.md` and the project's own token file (`tailwind.config.*`, `tokens.json`) — for the cross-file consistency guardrail (the agent emits *reference* lines, not copies)

**Creates:**
- `.sparkle/ux-patterns.md`, committed on the rolling `chore/sparkle-admin` PR (§ Commit the Draft)

**Does not touch:**
- `.sparkle/profile.md` and the project's token files — these ARE the canonical sources for content this file references
- `.sparkle/e2e/` — the walk's own reports

## Workflow

### Resolve the persona

From `e2e-config.md`, pick a representative persona: the role with the broadest access (typically
`admin`). Ask only when the persona map has no clear broad-access role and someone can be asked
(the test is `e2e-init.md` § Who Can Be Asked). When nobody can be asked, take the first persona
in the map. Resolve its email and auth reference the way the walk does (token path or env var).

### Dispatch the walker in draft mode

Use the **Task tool** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
- `subagent_type: "sparkle:e2e-walker-agent"`
- `model: "sonnet"`
- `run_in_background: false`   # blocks; consume the agent's return directly (no polling, no notification wait)
- `description: "SH · E2E walker drafting ux-patterns.md from <base-url>"`
- the prompt must include:
  0. The first line `MODE: draft-ux-patterns` (the walker's draft mode; see `agents/e2e-walker-agent.md` § Draft mode)
  1. The base URL the walk used
  2. Resolved persona role + test account email + auth reference
  3. `e2e-config.md` content (auth strategy, login selectors, default timeout)
  4. **The profile's Stack, Testing, Architecture and Personas sections** (`profile-check.sh --print stack,testing,architecture,personas --ref <metadata_branch>`) **and the path of the project's token file** — for guardrail enforcement (the agent reads these and emits reference lines instead of copying)
  5. Output path: `.sparkle/.local/ux-patterns-draft.md` (the gitignored scratch folder: the draft must not dirty the task's tree)
  6. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md`

The dispatch returns synchronously. Read its `WALKER STATUS` line. On `INCOMPLETE` (auth failed,
for example), write nothing to Sparkle, say so in one line in the walk's closing report, and stop here: the
next walk finds no file and tries again.

### Commit the draft

On `COMPLETE`, copy the draft to `.sparkle/ux-patterns.md` on the rolling `chore/sparkle-admin` PR, with
the same mechanics as `e2e-init.md` § Write the Setup Files (Admin Write Path in
`${CLAUDE_PLUGIN_ROOT}/commands/roadmap.md`, from the primary checkout): ONE commit,
`verify(setup): ux-patterns draft from <slug>`, one line in the PR's `## Changes` list. The copy
is what is committed; the scratch file stays where it is.

### Show the hand-review note

Add this to the walk's closing report (Step 8 of `e2e.md`):

```
✓ ux-patterns.md drafted from this walk and put on the chore/sparkle-admin PR.

This is a DRAFT. Review it by hand before the next walk checks screens against it.
The UX-conformance pass was skipped in this run because there was nothing to conform to.

Pages walked: <N>
Sections drafted: <N>
Sections left as TODO: <N>
Cross-file references emitted: <N>

Next:
  - Open .sparkle/ux-patterns.md on that PR and review every section
  - Convert any remaining TODO placeholders to real rules
  - Check that cross-file references resolve to actual sections in
    the profile / the project's token file

Full multi-source ingest (Figma + Storybook + design-doc + interview loop) is
unbuilt — see ROADMAP.md Phase 55.
```

`ux-patterns.md` is a maintained document, not a one-shot artifact. Edit it by hand when you
introduce a new component pattern, ship a redesign that changes layout primitives, or catch
yourself overriding `/sparkle:verify` findings because "the rule is wrong": that is a sign the rule
needs an update. To have it drafted again, delete it and run the next walk.

---

## Out of Scope

The following belong to the full ingest, which is unbuilt
(see `ROADMAP.md` Phase 55). None of it is scheduled:

- **Multi-source ingestion** — Figma REST, Storybook crawl, design-doc parsing, token-file parsing
- **Merge precedence** — design-doc > Figma > Storybook > live walk
- **User-interview loop** — disambiguating conflicts and ambiguities
- **Conflict blocks** — auto-emitted `## Conflicts Requiring Resolution` entries
- **Drift detection** — `.sparkle/ux-patterns-drift.md` with freshness scoring and orphan-rule flagging
- **Provenance per rule** — `{source, source_hash, captured_at, confidence}` block per rule
- **A sharper `/sparkle:close` staleness check** — `context/close/ux-patterns-freshness.md` already warns when a task touches UI files; the full ingest would score freshness from the drift report

---

## Error Handling

| Situation                                      | Behavior                                                                          |
|------------------------------------------------|-----------------------------------------------------------------------------------|
| `ux-patterns.md` already exists                | Nothing runs: the gate never set `ux_first_walk`                                  |
| `--skip-ux-check` passed                       | Nothing runs, no draft                                                            |
| The walk stopped before Step 4                 | Nothing runs                                                                      |
| Live-walk auth fails                           | The agent returns `INCOMPLETE` and writes no file; the next walk tries again      |
| The admin PR cannot be opened                  | Leave the branch pushed, print its URL, carry on                                  |
| Nobody can be asked                            | Take the first persona in the map; the draft is written and committed all the same |
