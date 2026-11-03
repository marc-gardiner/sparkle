# Sparkle Manifest — Canonical v2 Structure

The single source of truth for the canonical layout and filenames of a v2 Sparkle setup. `/sparkle:doctor` (drift detection + `--normalize`) and `/sparkle:ignite` (creation) both read this file so the structure has exactly one definition and cannot drift between them.

Keep this list and `templates/CLAUDE-template.md` § "Sparkle Files" in sync — if you add or rename a canonical file, change it here first.

---

## Canonical Root Files

Exact names — all lower-case, kebab-case where multi-word, `.md` extension:

| File | Purpose | Required |
|---|---|---|
| `sparkle-config.md` | **Machine-config only**: version stamp, v2 git keys (incl. sync_automation), team roster, E2E defaults, glossary policy, the opt-in Story Complete `universe_path`, and Scout's per-model context budgets. Holds **no** prose/reference content. | yes |
| `product.md` | **Product & project context**: project foundation/objectives/repo structure **and** product functionality, markets, personas, NFRs | yes |
| `standards.md` | **How we build and how we test**: guiding principles, code organization, testing patterns, and test execution | yes |
| `architecture.md` | **How the system is shaped**: component structure, system architecture, design/integration patterns, C4 architecture | yes |
| `technology.md` | **What we build it with**: technology stack, external services, API & communication, development commands, C4 references | yes |
| `e2e-config.md` | `/sparkle:verify` configuration | optional (E2E projects) |
| `ux-patterns.md` | Component-usage / behavioral-UI rules | optional (UI projects) |
| `futures-ledger.md` | Append-only structural reading per archived task, written by `/sparkle:close`'s close-out (`commands/close.md` § Futures Ledger). Never edit or delete a row — the series is the signal. | optional (generated; present once a task has been archived) |
| `agent-rules-index.md` | Generated index of `agent-rules/` — written by `/sparkle:rules-index`, read by every subagent via `context/agent-rules-loading.md`. Regenerate rather than hand-edit. | optional (generated; present once `/sparkle:rules-index` has run) |

> **Single-home rules — one subject, one file (no duplication):**
> - **Anything about tests lives in `standards.md`** — how they are written, organized, named, grouped, isolated, discovered, **and the commands that run them**. There is no "how tests run" / "how tests are written" split; that split had no filename carrying it and agents guessed which side a fact belonged on.
> - **Anything structural lives in `architecture.md`** — component paths and languages as much as diagrams and patterns. Descriptive ("what the layout is") and prescriptive ("what shape a new module takes") are the same subject and the same file.
> - **`technology.md` names things and the commands that drive them** — versions, services, endpoints, and the lint/type-check/build commands. Test commands are the exception and live in `standards.md` per the first rule.
> - **`sparkle-config.md` is machine-config only** (settings sparkle reads); it carries no narrative or reference prose. The name says whose file it is.
> - **`product.md` is the only file about users and the business** — personas, markets, NFR targets, project foundation.

**Why the cut falls here:** the boundary is the read boundary, not a doc-type taxonomy. `context/batched-context-loading.md` records that the TDD, Standards, Adversarial Verifier, and Documentation agents receive guiding principles + testing/code-organization patterns as **one injected block** — so that bundle is one file. The earlier descriptive-vs-prescriptive rule split structural facts across two files by a line no filename carried, which is why nothing could predict where a fact would land.

## Canonical Directories

| Directory | Contents | Tracked-empty placeholder |
|---|---|---|
| `tasks/` | `<slug>.md` per task (the listing IS the registry) | `.gitkeep` |
| `roadmap/` | `<feat-slug>.md` per feature | `.gitkeep` |
| `roadmap/versions/` | `<version-slug>.md` per version | `.gitkeep` |
| `creative/` | `<slug>-<feature>.md` design docs, written by `/sparkle:design` | `.gitkeep` |
| `research/` | `/sparkle:research` artifacts, all prefixed `<work-slug>-`: the `-options-analysis.md` verdict artifact plus its `-framing`, `-staging-*-evidence-brief`, `-DRP-*`, `-decisions-pending` and `-handoff` files, and `_interrupted/` | optional (research projects) |
| `reflection/` | `<slug>-reflection.md`, and `<slug>-capture.md` written by `/sparkle:verify` | `.gitkeep` |
| `completed/` | `<slug>-*.md` completed-task close-out docs | `.gitkeep` |
| `agent-rules/` | user-authored rule files (`<topic>.md`) | `.gitkeep` |
| `agent-rules/_learned/` | auto-learned rule files | `.gitkeep` |
| `c4/` | C4 docs + `c4-manifest.md` | optional (C4 projects) |
| `.local/` | advisory cache, incl. `.local/learning/` — Learner Loop SBOM/toolchain/skill-map (`docs/learner-loop-design.md` § 6, `context/ignite/sbom-init.md`) | **gitignored** — never tracked, no `.gitkeep` |

**`creative/` keeps its name, and that is a decision rather than an oversight.**
`/sparkle:creative` became `/sparkle:design` in v6.0.0, so the directory no longer
matches the command that writes it. Renaming it looks like a one-line fix and is
not: the directory is one member of a task-file *schema* cluster —
`## Creative Phases` and `**Creative Phase Required**` are entries in
`taxonomy://TASK_SECTIONS` and `taxonomy://CREATIVE_PHASE_TYPE`, enforced by
`scripts/taxonomy-lint.sh`, which gates `/sparkle:spec` and `/sparkle:build`.
Renaming the directory alone splits one vocabulary across two names; renaming
the cluster invalidates every task file ever written, through a hard gate rather
than an advisory one. The cluster moves together in its own change, or not at
all. ROADMAP.md Phase 65 (Vocabulary audit) decides which.

---

## Drift Classification Rule (general — do not special-case individual files)

Build the canonical name set from the tables above. For every path tracked under `.sparkle/` (enumerate with `git ls-files -- .sparkle/`, **not** a working-tree glob — git is case-sensitive and on a case-insensitive filesystem the working tree can hide one side of a collision):

1. **Exact canonical match** → OK.
2. **Case-fold collision** — two tracked paths whose names are equal under Unicode case-folding but differ byte-for-byte (e.g. `product.md` + `Product.md`) → **COLLISION**.
3. **Mis-cased variant** — a single path that case-folds to a canonical name but is not byte-equal to it (e.g. `Standards.md` → `standards.md`, `Technology.md` → `technology.md`) → **VARIANT**.
4. **Misplaced** — a file whose basename is canonical but whose directory is wrong (e.g. `.sparkle/tasks/product.md`) → **MISPLACED**.
5. **Missing required** — a `Required: yes` file or canonical directory (sans `.gitkeep`) absent → **MISSING**.
6. **Unknown** — none of the above and not a known per-entity/optional file → **STRAY** (advisory only; never auto-deleted).

Comparison is on the basename only and is case-fold based, so the rule generalizes to any future canonical file without per-file code.
