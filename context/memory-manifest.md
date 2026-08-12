# Memory Manifest — Canonical v2 Structure

The single source of truth for the canonical layout and filenames of a v2 Memory. `/sparkle:doctor` (drift detection + `--normalize`) and `/sparkle:init` (creation) both read this file so the structure has exactly one definition and cannot drift between them.

Keep this list and `templates/CLAUDE-template.md` § "Memory Files" in sync — if you add or rename a canonical file, change it here first.

---

## Canonical Root Directory

The directory itself is `.sparkle/` (a brand-named dotfolder, matching `.claude/`). `memory-bank/`
is the legacy name from before the v4 rename; every command reads `.sparkle/` and treats a
surviving `memory-bank/` as drift, not as a second valid location — see Rule 0 below.

## Canonical Root Files

Exact names — all lower-case, kebab-case where multi-word, `.md` extension:

| File | Purpose | Required |
|---|---|---|
| `sparkle-config.md` | **Machine-config only**: version stamp, v2 git keys (incl. sync_automation), team roster, UAT defaults. Holds **no** prose/reference content. | yes |
| `product.md` | **Product & project context**: project foundation/objectives/repo structure **and** product functionality, markets, personas, NFRs | yes |
| `standards.md` | **How we build and how we test**: guiding principles, code organization, testing patterns, and test execution | yes |
| `architecture.md` | **How the system is shaped**: component structure, system architecture, design/integration patterns, C4 architecture | yes |
| `technology.md` | **What we build it with**: technology stack, external services, API & communication, development commands, C4 references | yes |
| `uat-config.md` | `/sparkle:uat` configuration | optional (UAT projects) |
| `ux-patterns.md` | Component-usage / behavioral-UI rules | optional (UI projects) |

> **Single-home rules — one subject, one file (no duplication):**
> - **Anything about tests lives in `standards.md`** — how they are written, organized, named, grouped, isolated, discovered, **and the commands that run them**. There is no "how tests run" / "how tests are written" split; that split had no filename carrying it and agents guessed which side a fact belonged on.
> - **Anything structural lives in `architecture.md`** — component paths and languages as much as diagrams and patterns. Descriptive ("what the layout is") and prescriptive ("what shape a new module takes") are the same subject and the same file.
> - **`technology.md` names things and the commands that drive them** — versions, services, endpoints, and the lint/type-check/build commands. Test commands are the exception and live in `standards.md` per the first rule.
> - **`sparkle-config.md` is machine-config only** (settings sparkle reads); it carries no narrative or reference prose. The name says whose file it is.
> - **`product.md` is the only file about users and the business** — personas, markets, NFR targets, project foundation.

**Why the cut falls here:** the boundary is the read boundary, not a doc-type taxonomy. `context/batched-context-loading.md` records that the TDD, Code Reviewer, and Documentation agents receive guiding principles + testing/code-organization patterns as **one injected block** — so that bundle is one file. The earlier descriptive-vs-prescriptive rule split structural facts across two files by a line no filename carried, which is why nothing could predict where a fact would land.

## Canonical Directories

| Directory | Contents | Tracked-empty placeholder |
|---|---|---|
| `tasks/` | `<slug>.md` per task (the listing IS the registry) | `.gitkeep` |
| `roadmap/` | `<feat-slug>.md` per feature | `.gitkeep` |
| `roadmap/versions/` | `<version-slug>.md` per version | `.gitkeep` |
| `creative/` | `<slug>-<feature>.md` design docs | `.gitkeep` |
| `reflection/` | `<slug>-reflection.md` | `.gitkeep` |
| `archive/` | `<slug>-*.md` completed-task archives | `.gitkeep` |
| `agent-rules/_learned/` | auto-learned rule files | `.gitkeep` |
| `c4/` | C4 docs + `c4-manifest.md` | optional (C4 projects) |
| `.local/` | advisory cache | **gitignored** — never tracked, no `.gitkeep` |

## Merged-Away Names (content moves, never deleted)

These were canonical in an earlier structure but their content now lives elsewhere. Normalize **merges** them into the new home (appending under a clearly-labelled heading) and then removes the old file — it never discards content.

A row with a `Sections` value moves only the named sections; a row whose `Sections` is `(all)` moves the whole file. When one old file has several rows, **exactly one of them is marked `remainder`** — any content normalize cannot match to a named section goes there, so an unrecognized hand-added heading is relocated rather than dropped:

| Old name (any casing) | Sections | Merge into | Heading used |
|---|---|---|---|
| `projectbrief.md` / `projectBrief.md` | (all) | `product.md` | `## Project Foundation (merged from projectbrief.md)` |
| `productBrief.md` | (all) | `product.md` | `## Product Context (merged from productBrief.md)` |
| `projectConfig.md` | (all) | `sparkle-config.md` | `## Configuration (merged from projectConfig.md)` |
| `systemPatterns.md` | Guiding Principles, Code Organization Patterns, Testing Patterns | `standards.md` | `## Standards (merged from systemPatterns.md)` |
| `systemPatterns.md` | System Architecture, Design Patterns Used, Integration Patterns, C4 Architecture, Recent Architecture Changes — **remainder** | `architecture.md` | `## Architecture (merged from systemPatterns.md)` |
| `techContext.md` | Test Execution Strategy, Development Commands § Testing | `standards.md` | `## Test Execution (merged from techContext.md)` |
| `techContext.md` | Component Structure | `architecture.md` | `## Component Structure (merged from techContext.md)` |
| `techContext.md` | Technology Stack, Development Commands, External Services, C4 References, Recent Technology Changes — **remainder** | `technology.md` | `## Technology (merged from techContext.md)` |

> `techContext.md` carried `### Test Execution Strategy` **and** `## Test Execution Strategy` — a file created to end a duplication had begun duplicating internally. Normalize collapses both into the single `standards.md` § Test Execution Strategy; matching is on the heading text, not its level.

> Distinguish carefully — these case-fold differently:
> - `projectbrief.md` / `projectBrief.md` / `productBrief.md` / `productbrief.md` → all **merged-away** → merge into `product.md`.
> - `Product.md` / `PRODUCT.md` → case-folds to `product` → **mis-cased VARIANT** of canonical `product.md` → rename to canonical (per the rule below).

---

## Drift Classification Rule (general — do not special-case individual files)

**Rule 0 — directory name**, checked before anything below: `.sparkle/` exists and `memory-bank/`
doesn't → proceed. `memory-bank/` exists and `.sparkle/` doesn't → **LEGACY-DIR** (fix: whole-
directory `git mv memory-bank .sparkle`, then continue with rules 1–7 below against the renamed
directory). Both exist → **DIR-COLLISION** (manual resolution — never auto-merged). Neither exists
→ not yet initialized, out of scope for this rule.

Once the directory name is settled, build the canonical name set from the tables above. For every path tracked under `.sparkle/` (enumerate with `git ls-files -- .sparkle/`, **not** a working-tree glob — git is case-sensitive and on a case-insensitive filesystem the working tree can hide one side of a collision):

1. **Exact canonical match** → OK.
2. **Case-fold collision** — two tracked paths whose names are equal under Unicode case-folding but differ byte-for-byte (e.g. `product.md` + `Product.md`) → **COLLISION**.
3. **Mis-cased variant** — a single path that case-folds to a canonical name but is not byte-equal to it (e.g. `Standards.md` → `standards.md`, `Technology.md` → `technology.md`) → **VARIANT**.
4. **Misplaced** — a file whose basename is canonical but whose directory is wrong (e.g. `.sparkle/tasks/product.md`) → **MISPLACED**.
5. **Missing required** — a `Required: yes` file or canonical directory (sans `.gitkeep`) absent → **MISSING**.
6. **Merged-away name** present → **MERGED** (normalize merges content into the new home, then removes the old file — see table above).
7. **Unknown** — none of the above and not a known per-entity/optional file → **STRAY** (advisory only; never auto-deleted).

Comparison is on the basename only and is case-fold based, so the rule generalizes to any future canonical file without per-file code.
