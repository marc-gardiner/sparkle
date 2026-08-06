# Changelog

All notable changes to Sparkle will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Phase 0 of `ROADMAP.md` — backwards compatibility deleted. Sparkle has never
been installed in any project, so there was no memory bank in the wild to
migrate and every migration path led from a version that never shipped under
this name. Net: 51 files changed, 1,353 lines removed.

**Breaking**: `/sparkle:upgrade` no longer exists, and `worktree_root` is now a
required config key.

### Changed

- Install instructions in `README.md`, `CLAUDE.md`, and `AGENTS.md` now name one marketplace consistently. They previously mixed both distribution routes — `marketplace add marc-gardiner/sparkle` (which registers a marketplace named `sparkle`) followed by `install sparkle@marc-gardiner-plugins` (a different marketplace) — and could not work as written. Step 1 is now `marketplace add marc-gardiner/claude-marketplace`.
- `worktree_root` in `projectConfig.md` is **required**. `/sparkle:doctor` C1 now validates all four git keys unconditionally and reports RED when `worktree_root` is absent, rather than skipping the check on projects that predate it.
- Version-mismatch and missing-version-stamp messages across `brainstorm`, `plan`, `roadmap`, `doctor`, and the auto-build orchestrator now point at `/sparkle:init`, which already owns the memory-bank refresh path.
- The `sparkle:migration` PR label is attributed to `/sparkle:doctor --normalize`, the only remaining command that rewrites memory-bank structure.

### Fixed

- **The install instructions, corrected against a real install.** Sparkle was installed and enabled for the first time on 2026-08-05, and the documented steps did not work as written. Three defects: (1) a `github`-source plugin **clones over SSH by default**, so an HTTPS-authenticated `gh` user hits `Permission denied (publickey)` — the docs claimed "no extra configuration" and now document `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1`; (2) `claude plugin enable sparkle` fails on the bare name and requires `sparkle@marc-gardiner-plugins`; (3) installing does **not** auto-enable, so the enable step is mandatory rather than conditional. The docs also now warn that `enable` prints `✔ Successfully enabled` for a plugin that was never installed, so `claude plugin list` is the check that means something.
- Session logs are grouped under `.agent-logs/claude/by-task/<slug>/` again. `templates/claude_transcript_to_md.py` scanned transcripts for `(TASK|FEAT)-\d+` only, so the symlinks it wrote could never match the `by-task/<slug>/` path `/sparkle:reflect` reads — the feature could not fire on a v2 project. It now detects slugs in unambiguous contexts: a task-file path, a `feature/`/`task/` branch name, or a sparkle command argument.
- Two stale cross-references in `context/init/` — `brownfield-exploration.md`'s "Skip to Step 1.3" and `memory-bank-refresh.md`'s "Proceed to Step 1.4 (Git Environment Detection)" — now resolve correctly. Removing init Step 1.3 renumbered the steps below it into agreement with what those files already said.

### Removed

- **18 superseded design records moved out of `docs/`** (12,114 lines) to `.untracked/docs-archive-2026-08-06/`, cutting the directory from 26 files to 8. Moved, not edited or deleted — the record is preserved locally and unmodified, it just no longer ships with the plugin or answers repo searches. The archived set is `docs/plans/` (2), `docs/superpowers/plans/` (8), six of the seven `docs/superpowers/specs/`, and the two remaining 2.0 design essays (`improvements-plan-2.0.md`, `dynamic-workflows-adoption-2.0.md`). `docs/` was larger than the plugin it documented, and every search of the repo returned the current behaviour plus two historical proposals for it with no way to tell which was live.

  **Five documents were deliberately kept** because the live surface cites them as the design rationale of record, not as history: `performance-optimization-2.0.md` (12 citations across `commands/`, `agents/`, `context/`, and the benchmark skill), `parallelization-redesign-v0.4.md` (8), `sparkle-uat-spec.md` (2), and `superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md` (1). `agent-rules-examples.md` (6 citations), `automation-notes.md`, `research-prompt.md`, and `comparison-sparkle.md` are live reference docs, not design records. All 330-odd cross-references were re-checked after the move: **zero dangling links.**

  This also resolves the Phase 7b unbalanced-fences item — the only file in the repo with an odd fence count (`2026-06-18-sparkle-brainstorm-command.md`, 49 fences) was in the archived set.
- **`.claude-plugin/marketplace.json`** — Sparkle no longer self-hosts a marketplace. It is distributed through `marc-gardiner/claude-marketplace` (registered as `marc-gardiner-plugins`) via a `github` source entry, so the plugin metadata has one home instead of two.
- **`/sparkle:upgrade`** (`commands/upgrade.md`, 1,075 lines) — the second-largest command in the plugin, existing solely to migrate consumer memory-bank structures. **19 slash commands** remain.
- **`context/init/legacy-migration.md`** (48 lines) and the init step that loaded it.
- **The v1-structure guard** from every command and both build orchestrators — each opened with a Glob for `memory-bank/tasks.md` and halted with "run `/sparkle:upgrade`" — along with the `tasks.md` existence checks throughout.
- **Legacy `TASK-XXX` / `FEAT-XXX` ID resolution** and the `legacy_id` frontmatter field that resolved them, including its section in `context/slug-rules.md` and its slot in the task and roadmap-feature templates. Slugs are now the only identifier form.
- **The `task_id` path convention**, including the literal `tasks/[task_id].md` path that pointed at a directory shape that does not exist. `memory-bank/tasks/<slug>.md` is the only task path.
- **The pre-v2 worktree fallback** — the legacy in-repo `.claude-worktrees/` location and the "projects without a `worktree_root` key" branches.
- **`/sparkle:doctor --pre-flight`**, whose only caller was upgrade's structural migrations; the **LEGACY** drift class in doctor C8 and the manifest's Legacy v1 Names section, both of which deferred to it; and the **`sparkle:upgrade`** PR label.
- **`activeContext` and the pre-v2 conditional branches** across discovery, phase gates, and doctor's severity vocabulary.

### Notes

The `docs/` v1-vocabulary question is settled: those records left the repo on 2026-08-06 (see Removed). The earlier decision to leave them as written still holds — they were **moved, not edited**, so the historical record is intact; it simply no longer sits in the shipped tree.

## [1.0.0] - 2026-08-05

First release as Sparkle — an agentic build workflow plugin for Claude Code.

### Added

- **20 slash commands** covering the task lifecycle: `/sparkle:go` (inference entrypoint), `/sparkle:brainstorm` (conversational front-end), `/sparkle:auto-build` (autonomous multi-phase build), plus `init`, `task`, `roadmap`, `plan`, `spike`, `creative`, `build`, `reflect`, `archive`, `verify`, `doctor`, `upgrade`, `c4`, `uat`, `uat-init`, `ux-ingest`, and `rules-index`.
- **40 specialized sub-agents** with per-agent model and effort assignment, dispatched as native agents so each methodology is a framework-cached system prompt.
- **Complexity-driven routing** (Levels 1–4) matching workflow depth to task scope.
- **TDD enforcement** — tests written and confirmed failing (RED) before implementation (GREEN), batched test execution, and a code-review gate before commit.
- **Git-backed state** — no mutable registry files. The task registry is `git ls-tree`, the progress timeline is `git log`, and in-flight work lives on branch tips.
- **Protected-branch hygiene** — every memory-bank write reaches a protected branch via PR only; routed branches per work type, centralized worktrees, and an optional CI-synced metadata lane.
- **Interruption recovery** — execution state committed to the task branch, resumable at step level.
- **Continuous learning** — reflections extract reusable rules into `memory-bank/agent-rules/_learned/` with evidence counts and supersession tracking.
- **Progressive context loading** — commands load only the context files the current step needs.

### Notes

Developed previously under a different name and owner. That history is not carried forward; this is the first release under the Sparkle name, and the command namespace (`/sparkle:*`), plugin identity, and metadata branch name all date from it.

No migration path is provided from the earlier naming, and none is needed — there were no installations to migrate.
