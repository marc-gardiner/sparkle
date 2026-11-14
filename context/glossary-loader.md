# The glossary loader — the glossary excerpt, authored once

Five commands hand their agents the project's canonical vocabulary before any writing starts:
`/sparkle:spec`, `/sparkle:roadmap` and `/sparkle:build`.
This file is the procedure. Each command's own file says only what differs for it: the
**scope**, **who receives the block**, and **where to look for new terms** afterwards.

It is the **ratification path** the build-time enforcement (`context/lenses/naming-glossary.md`,
`scripts/glossary-lint.sh`) points at for a genuinely new term.
`NEW_TERMS_INTRODUCED:` is where a new term gets surfaced and, via
`/sparkle:c4 --refresh-from glossary`, ratified into the glossary, instead of being blocked at
review time with no way forward.

It never blocks. A missing glossary skips the step; a new term is reported, not refused.

---

## 1. Read the glossary

`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/c4/c4-glossary.md` — the metadata branch, never the
working tree. Parse its `## Canonical Terms` per-category tables and its `## Bounded Contexts`
table.

If the file is absent on the metadata branch, log this and skip the rest of the file:

```
ℹ Glossary not built (run /sparkle:c4 to enable canonical-term enforcement). Proceeding without Naming Conventions context.
```

## 2. Resolve the scope

The command names one of two rules:

- **System-wide** — no component scope.
- **Component-scoped when resolvable** — the command says where the component comes from
  (the task file, the phase's Implementation Roadmap entry, or a component name in the request
  that matches `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/c4/c4-component.md`). One or more
  components resolved → component-scoped; none → system-wide.

## 3. Build the glossary excerpt

Cap it at about 2KB.

- **System-wide:** the top 30 most-frequent canonicals across all categories, and every
  bounded-context row.
- **Component-scoped:** the in-scope components' glossaries in full, the system-wide top 30
  canonicals, and every bounded-context row for the in-scope components.

When truncating, never drop a bounded-context entry or an `is_canonical_persona=true` role.

## 4. Inject it

Put this block where the command says: into a subagent's dispatch prompt (in its stable prefix,
per `cacheable-prompt-layout.md`), or into the command's own working context when it edits
without a subagent.

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     <Canonical> (preferred over: <variants>)
  action:     <canonical> (preferred over: <variants>)
  qualifier:  <canonical>
  role:       <canonical> (canonical persona)
  event:      <Canonical>

BOUNDED CONTEXTS (term has component-specific meaning):
  - In `<component>`, `<term>` = <definition>. Does NOT refer to <other component context>.

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block at the end:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

## 5. Report new terms

When the work is done, look for `NEW_TERMS_INTRODUCED:` where the command says. Gather the
blocks from every agent the command dispatched, and show:

```
⚠ N new term(s) introduced this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

It is informational and never blocks. The standards agent treats non-canonical naming as a
soft finding.
