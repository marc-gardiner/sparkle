---
description: Scaffold ux-patterns.md (v1.8 stub — template + optional single-source live-walk; full multi-source ingest is v1.9)
---

# SPARKLE-UX-INGEST Command — UX Patterns Scaffolding (v1.8 stub)

Scaffolds `memory-bank/ux-patterns.md` so `/sparkle:uat`'s UX-conformance pass has something to check against.

> **v1.8 ships a STUB**. This stub does ONE thing: scaffold the template (always) and optionally drive a single-source live-walk to draft the Dialogs / Drawer / Tabs / Forms / Empty-States / Toasts / Loading sections.
>
> The full multi-source ingest — Figma + Storybook + design-doc parsing, ambiguity-resolution interview, conflict blocks, drift detection — is the **v1.9 roadmap item** (see CHANGELOG and `docs/sparkle-uat-spec.md` §18).

A hand-written `ux-patterns.md` is a **first-class supported input** to `/sparkle:uat`. Teams that prefer to author by hand can skip this command entirely; the scaffolded template leads with the cross-file consistency guardrail so hand authors see the rule on first contact.

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Memory Bank Integration

**Reads:**
- `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` — base scaffold
- `memory-bank/uat-config.md` — for persona credentials when `--live-walk` is used
- `memory-bank/techContext.md`, `systemPatterns.md`, `productBrief.md` — for cross-file consistency guardrail (the agent emits *reference* lines, not copies)

**Creates / overwrites (with `--force`):**
- `memory-bank/ux-patterns.md`

**Does not touch:**
- `techContext.md`, `systemPatterns.md`, `productBrief.md` — these ARE the canonical sources for content this file references
- `memory-bank/uat/` — UAT's domain

## Workflow

### Step 0: Parse Args

```
Modes (mutually exclusive):
  --scaffold              # template-only scaffold (default when no flag given)
  --live-walk <base-url>  # template scaffold + single-source live walk

Common flags:
  --force                 # overwrite an existing ux-patterns.md
```

If no mode flag is given, treat as `--scaffold`.

If both `--scaffold` and `--live-walk` are given, STOP with usage error.

### Step 0.1: Phase Gate

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:ux-ingest** section.

The gate covers:

1. **Mode-specific input** — `--live-walk` requires a URL AND `memory-bank/uat-config.md` (for persona credential resolution); STOPs if missing.
2. **Existing file protection** — if `memory-bank/ux-patterns.md` exists AND `--force` is not set, STOPs with options.
3. (v1.9 only) At least one source flag from the v1.9 set.

### Step 1: Scaffold Mode (`--scaffold`, default)

Read `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` and copy verbatim to `memory-bank/ux-patterns.md`. Replace the date placeholder with today's date and set `**Source(s)**: hand-written`.

The template's leading comment block — the **CROSS-FILE CONSISTENCY GUARDRAIL** — is preserved. Hand authors see the canonical-source map immediately.

Display:

```
✓ memory-bank/ux-patterns.md scaffolded.

This is a TEMPLATE. Edit by hand to capture your team's UX patterns.

The leading comment block contains the CROSS-FILE CONSISTENCY GUARDRAIL —
read it before adding content. The short version:

  - Component-usage rules (AlertDialog vs Dialog, Drawer vs Modal, Tabs vs
    Sections, Toast placement, empty-state requirements) — AUTHORITATIVE here
  - Tech stack, design tokens, architecture, personas — REFERENCE the canonical
    source (techContext.md, systemPatterns.md, productBrief.md), don't copy

The /sparkle:uat synthesizer follows references and applies the resolved
content as the rule. Missing references become Recommended findings.

Next:
  - Edit memory-bank/ux-patterns.md by hand, OR
  - Re-run with --live-walk <base-url> to draft from observations of the
    deployed app.

Full multi-source ingest (Figma + Storybook + design-doc + interview loop) is
on the v1.9 roadmap.
```

### Step 2: Live-Walk Mode (`--live-walk <base-url>`)

Spawn the `uat-ux-walker-agent` to walk the live app and draft an initial `ux-patterns.md`.

#### Step 2a: Resolve Persona

From `uat-config.md`, pick a representative persona. Default: the persona role that has the broadest access (typically `admin`). Prompt the user only if the persona map has no clear "broad-access" role:

```
Which persona should the UX walk run as?

Available roles (from uat-config.md):
  1. admin
  2. user
  3. ...

Choose [1-N]:
```

Resolve the persona's email + auth reference per the same logic `/sparkle:uat` uses (token path OR env var).

#### Step 2b: Spawn UX Walker Agent

Use the **Task tool** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
- `subagent_type: "general-purpose"`
- `model: "sonnet"`
- `run_in_background: false`   # blocks; consume the agent's return directly (no polling, no notification wait)
- `description: "UX walker scaffolding ux-patterns.md from <base-url>"`
- prompt MUST include:
  1. The walker's full methodology — read from `${CLAUDE_PLUGIN_ROOT}/agents/uat-ux-walker-agent.md`
  2. Live-walk URL (from `--live-walk <base-url>`)
  3. Resolved persona role + test account email + auth reference
  4. `uat-config.md` content (auth strategy, login selectors, default timeout)
  5. **Full content of** `techContext.md`, `systemPatterns.md`, `productBrief.md` — for guardrail enforcement (the agent reads these and emits reference lines instead of copying)
  6. Output path: `memory-bank/ux-patterns.md`
  7. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md`

The dispatch returns synchronously — verify the file exists.

#### Step 2c: Display Hand-Review Note

```
✓ memory-bank/ux-patterns.md drafted from live walk.

This is a DRAFT. Review by hand before relying on it for /sparkle:uat
UX-conformance findings.

Pages walked: <N>
Sections drafted: <N>
Sections left as TODO: <N>
Cross-file references emitted: <N>

Next:
  - Open memory-bank/ux-patterns.md and review every section
  - Convert any remaining TODO placeholders to real rules
  - Verify cross-file references resolve to actual sections in
    techContext.md / systemPatterns.md / productBrief.md
  - Then run /sparkle:uat to validate against the patterns

Full multi-source ingest (Figma + Storybook + design-doc + interview loop) is
on the v1.9 roadmap.
```

### Step 3: Recommend Adding to Maintenance Cycle

After either mode:

```
Tip: ux-patterns.md is a maintained document, not a one-shot artifact. Re-run
this command (or hand-edit) when:

  - You introduce a new component pattern (new dialog kind, new layout shape)
  - You ship a redesign that changes layout primitives
  - You catch yourself overriding /sparkle:uat findings because "the rule is
    wrong" — that's a sign the rule needs an update, not a workaround
```

---

## Usage

```
/sparkle:ux-ingest                                       # scaffold (default)
/sparkle:ux-ingest --scaffold                            # explicit scaffold
/sparkle:ux-ingest --live-walk https://dev.example.com   # scaffold + live-walk draft
/sparkle:ux-ingest --scaffold --force                    # overwrite existing
```

---

## Out of Scope (v1.8)

The following are deferred to v1.9 (see `docs/sparkle-uat-spec.md` §18 roadmap items):

- **Multi-source ingestion** — Figma REST, Storybook crawl, design-doc parsing, token-file parsing
- **Merge precedence** — design-doc > Figma > Storybook > live walk
- **User-interview loop** — disambiguating conflicts and ambiguities; resumable interview state
- **Conflict blocks** — auto-emitted `## Conflicts Requiring Resolution` entries
- **Drift detection** — `memory-bank/ux-patterns-drift.md` with freshness scoring and orphan-rule flagging
- **Provenance per rule** — `{source, source_hash, captured_at, confidence}` block per rule
- **`/sparkle:archive` integration** — staleness check on UI-touching change sets

---

## Error Handling

| Situation                                                 | Behavior                                                                          |
|-----------------------------------------------------------|------------------------------------------------------------------------------------|
| `--live-walk` without `uat-config.md`                     | Phase gate STOPs with: "Run /sparkle:uat-init first"                               |
| `ux-patterns.md` exists and no `--force`                  | Phase gate STOPs with options                                                     |
| Live-walk auth fails                                      | Walker writes a stub file with the auth-failure note; user re-runs after fixing  |
| Both `--scaffold` and `--live-walk`                       | STOP with usage error                                                              |
| Unknown source flag (e.g., `--figma`)                     | STOP with: "v1.8 stub does not support multi-source ingest. See v1.9 roadmap."    |