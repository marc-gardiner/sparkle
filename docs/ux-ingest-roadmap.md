# `/sparkle:ignite ux` and UAT — Roadmap Items & Open Questions

**Status**: Design notes. Nothing here is built, and **nothing here is scheduled** — none of
it appears in `ROADMAP.md`'s queue, so it has no phase number and no position. It is kept
because the design is worth not re-deriving, not because it is next.
**Origin**: Extracted 2026-08-20 from `docs/sparkle-uat-spec.md` §18. The rest of that spec —
the design for `/sparkle:verify uat` and `/sparkle:ignite uat`, both fully shipped — is archived;
this section is the one part of it that was never implemented, and it is still cited live from
`context/ignite/ux-ingest.md`.

**On the version labels this file used to carry.** Every item below was once tagged `v1.9`,
against a versioning scheme this repo never used: its releases run 1.0.0 → 2.0.0 → … → 6.x,
and no 1.8 or 1.9 was ever cut. The tags promised a release that could not arrive, so they
are gone. Order below is rough priority, not a schedule.

## Design items (unscheduled)

These are scoped future-work items with enough design detail to spin into discrete specs
if and when they are picked up.

---

### Robust `/sparkle:ignite ux`

**Driver**: The current stub only scaffolds a template and does a single-source live-walk.
Real teams need `ux-patterns.md` to stay in sync with multi-source design system inputs
(Figma + Storybook + design docs + live app) over time, with ambiguity resolved
interactively rather than by silent precedence rules. Without this, `ux-patterns.md` drifts
and either becomes noise (false positives in UAT) or gets ignored.

**Goal**: A `/sparkle:ignite ux` command that ingests from any combination of supported
sources, surfaces ambiguities and conflicts, runs a structured user-interview to resolve
them, and writes a `ux-patterns.md` with full provenance and freshness tracking.

**Scope**

1. **Multi-source ingestion**, with a defined merge precedence:
   - **Design doc** (`.md` / `.pdf` / `.html`) — highest precedence, treated as intent-of-record
   - **Figma** — via Figma REST API (`X-Figma-Token` from env / `.auth/figma-token`); extracts Variables (design tokens), Components, Styles, and named Frames; supports both single-file and library/team scopes
   - **Storybook** — crawl `/index.json` and per-story metadata; capture canvas screenshots; derive component-usage rules from story names + args; supports `static-storybook` (built dir) and `live-storybook` (URL)
   - **Live app walk** — reuse `uat-ux-walker-agent`; observe deployed patterns
   - **Token files** — Style Dictionary `tokens.json`, Tokens Studio export, or W3C Design Tokens (`*.tokens.json`) — direct parse
2. **User-interview loop** (the differentiator). After the initial multi-source pass, the
   command compiles an **open-questions list** and stops to ask the user:
   - **Conflicts**: same rule asserted differently by 2+ sources
   - **Ambiguities**: a rule observed inconsistently in one source
   - **Gaps**: rule categories the schema expects but no source covered
   - **Drift signals**: a rule from a previous `ux-patterns.md` no longer appears in any current source
   - **Cross-file reference candidates**: a topic whose canonical source is `technology.md` or `standards.md` — the interviewer asks whether to reference or override, default and recommended answer is "reference"

   Uses the same one-question-at-a-time pattern as `/sparkle:ignite uat` and `/sparkle:ignite`.
   Each answer is recorded in `ux-patterns.md` with provenance (`source: user-interview`,
   timestamp, question text). The interviewer never asks the user to confirm facts whose
   canonical source is `technology.md`, `standards.md`, or `product.md` — those are emitted
   as reference lines automatically.
3. **Resumable interview state** in `.sparkle/ux-ingest-state.md` — questions answered,
   questions remaining, source hashes when interview started. Re-running skips answered
   questions (unless `--re-ask`), surfaces new questions when source content changed since
   the last answer (stale-answer detection via source-hash diff), and re-asks any question
   whose answer references a now-missing source.
4. **Conflict block emission** — when a conflict cannot be resolved by interview (user
   explicitly defers), emit a `## Conflicts Requiring Resolution` block in `ux-patterns.md`
   with all source observations preserved.
5. **Drift detection report** — alongside the patterns file, emit `.sparkle/ux-patterns-drift.md`
   with a freshness score (days since last full ingest, count of UI-touching commits since),
   per-source last-ingest timestamps, and a list of orphan rules.
6. **`/sparkle:ship` integration** — when archiving a task whose changes touched UI files,
   the archive step checks `ux-patterns-drift.md` freshness and recommends re-ingesting if
   stale beyond a threshold (default: 30 days or 50 UI commits).

**Subagents (estimated)**

| Agent | Model | Responsibility |
|-------|-------|----------------|
| `ux-ingest-orchestrator` | Sonnet | Drives the multi-source pass, dispatches per-source workers, aggregates |
| `ux-ingest-figma-worker` | Sonnet | Figma API calls, token + component extraction |
| `ux-ingest-storybook-worker` | Sonnet | Storybook crawl, story-args parsing, screenshot capture |
| `ux-ingest-doc-parser` | Haiku | Mechanical parsing of design docs (markdown / HTML); structured PDF text extraction |
| `ux-ingest-live-walker` | Sonnet | Reused from the shipped stub — single-source live walk |
| `ux-ingest-synthesizer` | Sonnet | Merge precedence, conflict identification, ambiguity scoring |
| `ux-ingest-interviewer` | Sonnet | Compiles open-questions list, conducts interview, records answers with provenance |

**Schema additions**

`ux-patterns.md` gains a per-rule `provenance` block (`{source, source_hash, captured_at,
confidence}`, `source: user-interview` allowed), a `## Drift Signals` section, and an
`## Open Interview Questions` section (`/sparkle:verify uat` warns if non-empty). A new
`ux-ingest-state.md` tracks open/answered questions, source content hashes, and the
re-ask schedule.

**Phase gates**: at least one source declared; Figma needs `FIGMA_TOKEN`/`.auth/figma-token`,
Storybook needs a reachable URL; if `ux-patterns.md` already exists, merge into it rather
than overwrite.

**Acceptance**: a team can run ingestion against any combination of sources and end with a
`ux-patterns.md` whose rules carry provenance, with unresolved conflicts surfaced as
interview questions; re-running merges rather than replaces; a teammate can trust the file
without re-running ingestion; `/sparkle:verify uat`'s synthesizer pass works identically against
hand-written, stub-generated, and full-ingested `ux-patterns.md` — this work changes how the
file is *populated*, not how it's *consumed*.

**Open design questions**
- Should the interview run interactively in `/sparkle:ignite ux`, or be deferred to a
  separate `/sparkle:ux-resolve` so ingestion can be unattended in CI? Recommended: optional
  `--interactive` flag, default on for local invocation, default off for CI with conflicts
  written to file for later human pass.
- Should we vendor a minimal Figma SDK or use raw `WebFetch` against the Figma REST API?
- Storybook crawl: `index.json` static parse vs Playwright-driven canvas capture?

---

### Healer companion agent

**Driver**: When `/sparkle:verify` runs a `/sparkle:build`-implemented E2E test and it fails,
the failure is most often a selector drift, not a regression. The Healer agent observes the
failure, replays the failing step in Claude-in-Chrome, captures the actual DOM, suggests a
selector patch, and re-emits an updated E2E spec.

**Scope**: A `uat-healer-agent.md` (Sonnet) invoked from `/sparkle:verify` on E2E failure
(opt-in via `--heal` flag). Reads the failing test, reproduces the step in browser, captures
DOM, proposes a selector patch with confidence. Does NOT auto-apply — surfaces the patch as
a PR suggestion.

---

### Playwright Test Agents generator handoff

**Driver**: Microsoft Playwright Test Agents ship their own Generator that produces
`.spec.ts` from a markdown plan. Sparkle's framework-agnostic spec is exactly the right
input shape. When `standards.md` declares Playwright, `/sparkle:build` should optionally
hand the spec to Playwright Agents Generator rather than writing tests from scratch.

**Scope**: A `--prefer-native-generator` flag in `/sparkle:build` and detection logic to
identify when the project has Playwright Agents installed. Falls back to the existing
test-writer path otherwise.

---

### Visual-diff layer (furthest out)

**Driver**: Pixel diff is semantically blind but mechanically precise; LLM judgment is fuzzy
but semantic — they're complements. Once UAT walker artifacts include consistent
screenshots, adding a Chromatic/Lost-Pixel-style baseline pass is a `--baseline <run-id>`
flag away.

**Scope**: A `--baseline` flag on `/sparkle:verify uat`; baseline management in
`.sparkle/uat/baselines/`; per-step diff with an LLM noise filter; diff findings emit at
`severity: Recommended` with `confidence: medium`.

---

## Open questions

1. **Performance signals**: Lighthouse audits during walk. Sidecar to UAT or a separate `/sparkle:perf` command?
2. **Non-web UAT**: React Native, Electron, native mobile — out of scope until MCP plugins exist for those surfaces.
3. **CI integration**: Headless UAT runs would need a `login` auth strategy with CI-secret-injected credentials; `uat-config.md` would declare a `ci` environment.
4. **Streaming report updates**: currently the report is written once at the end; for long runs, a streaming report would let the user tail progress.
5. **Persona fatigue / load balancing**: if a single account is used across many parallel sections, the backend may rate-limit — auto-create throwaway test accounts per walker?
6. **Cross-journey UAT**: a feature that spans multiple journeys — UAT a curated set in one command invocation.
7. **AI-assisted journey authoring**: a command that generates a journey doc from a task's acceptance criteria, which UAT then validates. (`design-user-journey-agent` already partially covers this; the open question is whether to specialize it for UAT-walkable output.)
8. **Learning-log integration**: recurring Required findings (e.g., "native browser dialog" appears across several journeys) should surface to `agent-rules/_learned/` during `/sparkle:reflect`.
9. **Incognito support in Claude-in-Chrome MCP**: the current MCP surface does not expose incognito tab or window creation — all MCP-managed tabs live in a single shared-cookie window. If a future release adds an incognito-capable tab/window creation call, the incognito isolation strategy becomes viable and should become the new default for `auto`. Tracked upstream at `ChromeDevTools/chrome-devtools-mcp#926`. Until then, same-persona-only is the working default.
