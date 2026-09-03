# Init — the `ux` subcommand

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/init.md` when `/sparkle:init ux` is
invoked. Scaffolds `.sparkle/ux-patterns.md` so `/sparkle:verify uat`'s
UX-conformance pass has something to check against.

> **What ships is a STUB, deliberately.** It does ONE thing: scaffold the template
> (always) and optionally drive a single-source live-walk to draft the Dialogs /
> Drawer / Tabs / Forms / Empty-States / Toasts / Loading sections.
>
> The full multi-source ingest — Figma + Storybook + design-doc parsing,
> ambiguity-resolution interview, conflict blocks, drift detection — is **designed
> but unbuilt**. Its design lives in `docs/ux-ingest-roadmap.md`, which is not a
> queue entry: it has no position in `ROADMAP.md` and no scheduled version. Treat
> every mention of it below as "if it is ever built", not "in the next release".

A hand-written `ux-patterns.md` is a **first-class supported input** to
`/sparkle:verify uat`. Teams that prefer to author by hand can skip this subcommand
entirely; the scaffolded template leads with the cross-file consistency guardrail so
hand authors see the rule on first contact.

**Graph node**: `ops.ux-ingest`. `commands/init.md` has already run the entry lane
and classified the subcommand before loading this file; `entry.phase-gate` executed
the **Phase Gate: /sparkle:init ux** section of `phase-gates.md`.

---

## Memory Integration

**Reads:**
- `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` — base scaffold
- `.sparkle/uat-config.md` — for persona credentials when `--live-walk` is used
- `.sparkle/technology.md`, `standards.md`, `product.md` — for cross-file consistency guardrail (the agent emits *reference* lines, not copies)

**Creates / overwrites (with `--force`):**
- `.sparkle/ux-patterns.md`

**Does not touch:**
- `technology.md`, `standards.md`, `product.md` — these ARE the canonical sources for content this file references
- `.sparkle/uat/` — UAT's domain

## Workflow

### Step 0: Parse Args

`commands/init.md` has already consumed the `ux` token. What remains:

```
Modes (mutually exclusive):
  --scaffold              # template-only scaffold (default when no flag given)
  --live-walk <base-url>  # template scaffold + single-source live walk

Common flags:
  --force                 # overwrite an existing ux-patterns.md
```

If no mode flag is given, treat as `--scaffold`.

If both `--scaffold` and `--live-walk` are given, STOP with usage error.

### Step 0.1: What the Phase Gate Covers

`entry.phase-gate` checks:

1. **Mode-specific input** — `--live-walk` requires a URL AND `.sparkle/uat-config.md` (for persona credential resolution); STOPs if missing.
2. **Existing file protection** — if `.sparkle/ux-patterns.md` exists AND `--force` is not set, STOPs with options.
3. (full-ingest only, so not enforced today) At least one source flag from the full set.

### Step 1: Scaffold Mode (`--scaffold`, default)

Read `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` and copy verbatim to `.sparkle/ux-patterns.md`. Replace the date placeholder with today's date and set `**Source(s)**: hand-written`.

The template's leading comment block — the **CROSS-FILE CONSISTENCY GUARDRAIL** — is preserved. Hand authors see the canonical-source map immediately.

Display:

```
✓ .sparkle/ux-patterns.md scaffolded.

This is a TEMPLATE. Edit by hand to capture your team's UX patterns.

The leading comment block contains the CROSS-FILE CONSISTENCY GUARDRAIL —
read it before adding content. The short version:

  - Component-usage rules (AlertDialog vs Dialog, Drawer vs Modal, Tabs vs
    Sections, Toast placement, empty-state requirements) — AUTHORITATIVE here
  - Tech stack, design tokens, architecture, personas — REFERENCE the canonical
    source (technology.md, standards.md, product.md), don't copy

The /sparkle:verify uat synthesizer follows references and applies the resolved
content as the rule. Missing references become Recommended findings.

Next:
  - Edit .sparkle/ux-patterns.md by hand, OR
  - Re-run with --live-walk <base-url> to draft from observations of the
    deployed app.

Full multi-source ingest (Figma + Storybook + design-doc + interview loop) is
designed but unbuilt — see docs/ux-ingest-roadmap.md.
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

Resolve the persona's email + auth reference per the same logic `/sparkle:verify uat` uses (token path OR env var).

#### Step 2b: Spawn UX Walker Agent

Use the **Task tool** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
- `subagent_type: "sparkle:uat-ux-walker-agent"`
- `model: "sonnet"`
- `run_in_background: false`   # blocks; consume the agent's return directly (no polling, no notification wait)
- `description: "UX walker scaffolding ux-patterns.md from <base-url>"`
- prompt MUST include:
  1. Live-walk URL (from `--live-walk <base-url>`)
  2. Resolved persona role + test account email + auth reference
  3. `uat-config.md` content (auth strategy, login selectors, default timeout)
  4. **Full content of** `technology.md`, `standards.md`, `product.md` — for guardrail enforcement (the agent reads these and emits reference lines instead of copying)
  5. Output path: `.sparkle/ux-patterns.md`
  6. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md`

The dispatch returns synchronously — verify the file exists.

#### Step 2c: Display Hand-Review Note

```
✓ .sparkle/ux-patterns.md drafted from live walk.

This is a DRAFT. Review by hand before relying on it for /sparkle:verify uat
UX-conformance findings.

Pages walked: <N>
Sections drafted: <N>
Sections left as TODO: <N>
Cross-file references emitted: <N>

Next:
  - Open .sparkle/ux-patterns.md and review every section
  - Convert any remaining TODO placeholders to real rules
  - Verify cross-file references resolve to actual sections in
    technology.md / standards.md / product.md
  - Then run /sparkle:verify uat to validate against the patterns

Full multi-source ingest (Figma + Storybook + design-doc + interview loop) is
designed but unbuilt — see docs/ux-ingest-roadmap.md.
```

### Step 3: Recommend Adding to Maintenance Cycle

After either mode:

```
Tip: ux-patterns.md is a maintained document, not a one-shot artifact. Re-run
this command (or hand-edit) when:

  - You introduce a new component pattern (new dialog kind, new layout shape)
  - You ship a redesign that changes layout primitives
  - You catch yourself overriding /sparkle:verify uat findings because "the rule
    is wrong" — that's a sign the rule needs an update, not a workaround
```

---

## Usage

```
/sparkle:init ux                                       # scaffold (default)
/sparkle:init ux --scaffold                            # explicit scaffold
/sparkle:init ux --live-walk https://dev.example.com   # scaffold + live-walk draft
/sparkle:init ux --scaffold --force                    # overwrite existing
```

---

## Out of Scope

The following belong to the full ingest, which is designed but unbuilt
(see `docs/ux-ingest-roadmap.md`). None of it is scheduled:

- **Multi-source ingestion** — Figma REST, Storybook crawl, design-doc parsing, token-file parsing
- **Merge precedence** — design-doc > Figma > Storybook > live walk
- **User-interview loop** — disambiguating conflicts and ambiguities; resumable interview state
- **Conflict blocks** — auto-emitted `## Conflicts Requiring Resolution` entries
- **Drift detection** — `.sparkle/ux-patterns-drift.md` with freshness scoring and orphan-rule flagging
- **Provenance per rule** — `{source, source_hash, captured_at, confidence}` block per rule
- **`/sparkle:ship` integration** — staleness check on UI-touching change sets

---

## Error Handling

| Situation                                                 | Behavior                                                                          |
|-----------------------------------------------------------|------------------------------------------------------------------------------------|
| `--live-walk` without `uat-config.md`                     | Phase gate STOPs with: "Run /sparkle:init uat first"                               |
| `ux-patterns.md` exists and no `--force`                  | Phase gate STOPs with options                                                     |
| Live-walk auth fails                                      | Walker writes a stub file with the auth-failure note; user re-runs after fixing  |
| Both `--scaffold` and `--live-walk`                       | STOP with usage error                                                              |
| Unknown source flag (e.g., `--figma`)                     | STOP with: "multi-source ingest is not built. See docs/ux-ingest-roadmap.md."     |