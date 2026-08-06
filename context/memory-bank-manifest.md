# Memory Bank Manifest — Canonical v2 Structure

The single source of truth for the canonical layout and filenames of a v2 memory bank. `/sparkle:doctor` (drift detection + `--normalize`) and `/sparkle:init` (creation) both read this file so the structure has exactly one definition and cannot drift between them.

Keep this list and `templates/CLAUDE-template.md` § "Memory Bank Files" in sync — if you add or rename a canonical file, change it here first.

---

## Canonical Root Files

Exact names — **casing is significant** (`productBrief`, `techContext`, `systemPatterns`, `projectConfig` are camelCase; the `.md` extension is lower-case):

| File | Purpose | Required |
|---|---|---|
| `projectConfig.md` | **Machine-config only**: version stamp, v2 git keys (incl. sync_automation), team roster, UAT defaults. Holds **no** prose/reference content. | yes |
| `productBrief.md` | **Product & project context**: project foundation/objectives/repo structure **and** product functionality, markets, personas, NFRs (absorbs the former `projectbrief.md`) | yes |
| `techContext.md` | **Sole home** for tech stack, infra, component structure, dev commands, and test execution strategy | yes |
| `systemPatterns.md` | System architecture patterns (prescriptive enforcement doc) | yes |
| `uat-config.md` | `/sparkle:uat` configuration | optional (UAT projects) |
| `ux-patterns.md` | Component-usage / behavioral-UI rules | optional (UI projects) |

> **Single-home rules (no duplication):**
> - Component Structure, Development Commands, and Test Execution Strategy live in `techContext.md` only — never in `projectConfig.md`.
> - `projectConfig.md` is machine-config only (settings sparkle reads); it carries no narrative or reference prose.
> - `techContext.md` (factual reference: what we use) and `systemPatterns.md` (prescriptive: how we must build) are deliberately separate doc types — do not merge.
> - `projectbrief.md` no longer exists: its content was merged into `productBrief.md`. Any surviving `projectbrief.md` is **drift** — normalize merges it into `productBrief.md` (see Merged-Away Names below).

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

These were canonical in an earlier structure but their content now lives elsewhere. Normalize **merges** them into the new home (appending under a clearly-labelled heading) and then removes the old file — it never discards content:

| Old name (any casing) | Merge into | Heading used |
|---|---|---|
| `projectbrief.md` / `projectBrief.md` | `productBrief.md` | `## Project Foundation (merged from projectbrief.md)` |

> Distinguish carefully — these two case-fold differently:
> - `projectbrief.md` / `projectBrief.md` → case-folds to `projectbrief` → **merged-away** → merge into `productBrief.md`.
> - `productbrief.md` / `ProductBrief.md` → case-folds to `productbrief` → **mis-cased VARIANT** of canonical `productBrief.md` → rename to canonical (per the rule below).

---

## Drift Classification Rule (general — do not special-case individual files)

Build the canonical name set from the tables above. For every path tracked under `memory-bank/` (enumerate with `git ls-files -- memory-bank/`, **not** a working-tree glob — git is case-sensitive and on a case-insensitive filesystem the working tree can hide one side of a collision):

1. **Exact canonical match** → OK.
2. **Case-fold collision** — two tracked paths whose names are equal under Unicode case-folding but differ byte-for-byte (e.g. `productBrief.md` + `productbrief.md`) → **COLLISION**.
3. **Mis-cased variant** — a single path that case-folds to a canonical name but is not byte-equal to it (e.g. `projectBrief.md` → `projectbrief.md`, `TechContext.md` → `techContext.md`) → **VARIANT**.
4. **Misplaced** — a file whose basename is canonical but whose directory is wrong (e.g. `memory-bank/tasks/productBrief.md`) → **MISPLACED**.
5. **Missing required** — a `Required: yes` file or canonical directory (sans `.gitkeep`) absent → **MISSING**.
6. **Merged-away name** present → **MERGED** (normalize merges content into the new home, then removes the old file — see table above).
7. **Unknown** — none of the above and not a known per-entity/optional file → **STRAY** (advisory only; never auto-deleted).

Comparison is on the basename only and is case-fold based, so the rule generalizes to any future canonical file without per-file code.