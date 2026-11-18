# Sparkle Manifest — Canonical v2 Structure

The single source of truth for the canonical layout and filenames of a v2 Sparkle setup. `/sparkle:doctor` (drift detection + `--normalize`) and `/sparkle:ignite` (creation) both read this file so the structure has exactly one definition and cannot drift between them.

---

## Canonical Root Files

Exact names — all lower-case, kebab-case where multi-word, `.md` extension:

| File | Purpose | Required |
|---|---|---|
| `sparkle-config.md` | **Machine-config only**: version stamp, v2 git keys, E2E defaults (written by `/sparkle:verify`'s first browser run), the opt-in Story Complete `universe_path`, and Scout's per-model context budgets. Holds **no** prose/reference content. | yes |
| `profile.md` | **The project profile**: one section per question a reader asks (purpose, personas, principles, architecture, layout, testing, stack, external systems, commands, known failures) and a `## Sources` table saying where each answer came from. A section exists only when it holds an answer. From `templates/profile-template.md`; checked by `scripts/profile-check.sh` (`/sparkle:doctor`'s `project-profile` check) | yes |
| `quality.md` | **The quality topology**: per quality dimension the project has a view on, its mode (`enforce`, `advise`, `off`, `n/a — <reason>`), standard and any threshold or cadence override, in a `dimensions:` YAML block, plus free-text notes. From `templates/quality-template.md`; checked by `scripts/quality-topology-check.sh` (`/sparkle:doctor`'s `quality-topology` check). Absent = the registry's defaults | optional (written by `/sparkle:ignite` when the human accepts its proposal) |
| `e2e-config.md` | `/sparkle:verify` configuration | optional (E2E projects) |
| `ux-patterns.md` | Component-usage / behavioral-UI rules | optional (UI projects) |
| `futures-ledger.md` | Append-only structural reading per closed task, written by `/sparkle:close`'s close-out (`commands/close.md` § Futures Ledger). Never edit or delete a row — the series is the signal. | optional (generated; present once a task has been closed) |
| `agent-rules-index.md` | Generated index of `agent-rules/` — written by `scripts/rules-index.sh`, read by `scripts/agent-rules-select.sh`, whose output is pasted into each TDD and standards dispatch (`context/agent-rules-loading.md`). Regenerate rather than hand-edit. | optional (generated; present once `scripts/rules-index.sh` has run) |

> **Single-home rules — one subject, one file (no duplication):**
> - **A fact about the project lives in the project's own docs.** The profile holds a short digest of such a doc, marked derived, with the doc's path and its git blob id, and never a second copy to keep in step. A fact no doc holds (who uses it, a rule the owner states) is written into the profile as owner-given.
> - **Commands and known failures live in `profile.md`** (`## Commands`, `## Known Failures`). They are Sparkle's own: no project doc holds them in a shape a script can read.
> - **`sparkle-config.md` is machine-config only** (settings sparkle reads); it carries no narrative or reference prose. The name says whose file it is.
> - **Quality targets live only in `quality.md`** — which dimensions are enforced, their standards and thresholds (`docs/quality-programme-design.md § Where acceptance criteria live`, `docs/quality-programme-design.md § Where the topology lives`); a task file names a dimension id and does not restate its threshold.

**Why the cut falls here:** the boundary is the read boundary, not a doc-type taxonomy. `context/batched-context-loading.md` records that the TDD, Standards and Adversarial Verifier agents receive principles, testing and layout as **one block**, which `scripts/profile-check.sh --print principles,testing,layout` prints from the profile — so those three sections are one file.

## Canonical Directories

| Directory | Contents |
|---|---|
| `tasks/` | `<slug>.md` per task (the listing IS the registry) |
| `roadmap/` | `<feat-slug>.md` per feature |
| `roadmap/versions/` | `<version-slug>.md` per version |
| `design/` | `<slug>-<feature>.md` design docs, written by `/sparkle:spec`'s options stage |
| `research/` | `/sparkle:spec` research-stage artifacts, all prefixed `<work-slug>-`: the `-options-analysis.md` verdict artifact plus its `-framing`, `-staging-*-evidence-brief`, `-DRP-*`, `-decisions-pending` and `-handoff` files, and `_interrupted/` (optional: research projects) |
| `reflection/` | `<slug>-reflection.md`, and `<slug>-capture.md` written by `/sparkle:verify` |
| `bug-hunt/` | `bug-hunt-<date>.md`: one hunt's remediation document and record, written by `/sparkle:bug-hunt` and committed on `sparkle/bug-hunt-<date>` (Work-Specific, `context/branch-routing.md` § Sparkle File Taxonomy); the next hunt reads the newest one for its `NOT SWEPT:` and `KNOWN NOT BUG:` lines (optional: written by the first hunt) |
| `completed/` | `<slug>-*.md` completed-task close-out docs |
| `agent-rules/` | user-authored rule files (`<topic>.md`) |
| `agent-rules/_learned/` | auto-learned rule files |
| `c4/` | C4 docs + `c4-manifest.md` (optional: C4 projects) |
| `.local/` | advisory cache — **gitignored**, never tracked |

**`design/` moves with its whole cluster.**
The directory is one member of a
task-file *schema* cluster: `## Design Decisions` and `**Design Required**` are
entries in `taxonomy://TASK_SECTIONS` and `taxonomy://DESIGN_TYPE`, read by
`scripts/taxonomy-lint.sh`, `scripts/lib/task-phases.awk` and `scripts/scout-ready.sh`.
Renaming the directory alone would split one vocabulary across two names, so
the directory, the section, the field, the spec sub-header and the taxonomy anchor
change together.

---

## Drift Classification Rule (general — do not special-case individual files)

Build the canonical name set from the tables above. For every path tracked under `.sparkle/` (enumerate with `git ls-files -- .sparkle/`, **not** a working-tree glob — git is case-sensitive and on a case-insensitive filesystem the working tree can hide one side of a collision):

1. **Exact canonical match** → OK.
2. **Case-fold collision** — two tracked paths whose names are equal under Unicode case-folding but differ byte-for-byte (e.g. `profile.md` + `Profile.md`) → **COLLISION**.
3. **Mis-cased variant** — a single path that case-folds to a canonical name but is not byte-equal to it (e.g. `Profile.md` → `profile.md`, `Quality.md` → `quality.md`) → **VARIANT**.
4. **Misplaced** — a file whose basename is canonical but whose directory is wrong (e.g. `.sparkle/tasks/profile.md`) → **MISPLACED**.
5. **Missing required** — a `Required: yes` file absent → **MISSING**. A canonical directory is never MISSING: Sparkle creates no `.gitkeep` or other placeholder, so a folder appears when something is first written into it (`mkdir -p` before a shell write; the Write tool creates parents itself), and an empty folder is not tracked.
6. **Unknown** — none of the above and not a known per-entity/optional file → **STRAY** (advisory only; never auto-deleted).

Comparison is on the basename only and is case-fold based, so the rule generalizes to any future canonical file without per-file code.
