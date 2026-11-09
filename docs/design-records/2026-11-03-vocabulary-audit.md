# Vocabulary audit — which of Sparkle's own words stay

**Status**: Decided 2026-11-03 (Marc), every term below. Not built: the renames are queued as
`ROADMAP.md` Phases 102 and 103. This PR changed only `docs/` prose.
**Date**: 2026-11-03
**Roadmap**: `ROADMAP.md` Phase 65 (this audit), Phase 102 (the major rename), Phase 103 (the
internal rename), Phase 51 (the dictionary, which documents only the terms kept here).
**The test**: does industry already have a word for this exact thing? If yes, use theirs. A claim
that it does needs a source that was checked; no source means "no industry word found".

---

## 1. Decisions

Cost bands: **prose** = find-and-replace in Markdown. **names** = a file, directory, agent, config
key or probe key moves; `scripts/reference-guard.sh` checks the paths. **gated** = a Tier 0
script enforces the word, so old files fail a hard gate.

Counts are files, case-insensitive, over `commands/ agents/ context/ templates/ scripts/ hooks/
skills/ tests/ docs/ README.md CLAUDE.md`, on main at `0f25a9c`.

| Term | What it means in Sparkle | Files | Industry word + source | Cost | Verdict |
|---|---|---|---|---|---|
| *spike card* | One source's graded findings | 0 | evidence brief (7.0.0) | — | **Settled in 7.0.0.** Gone everywhere. |
| *spike artifact* | A research run's verdicts and decision register | 2 (docs only) | options analysis (7.0.0) | prose | **Replaced** with *options analysis*, in this PR. |
| `creative` cluster: `## Creative Phases`, `**Creative Phase Required**`, `### Creative Exploration Needed`, `taxonomy://CREATIVE_PHASE_TYPE`, `.sparkle/creative/` | The design step and the folder of design records it writes | 60 (47 outside `docs/`; no benchmark fixture) | *design*, already the command's name since 6.0.0; the folder holds design records ([ADR](https://adr.github.io/): "captures a single AD and its rationale") | **gated** — `TASK_SECTIONS` in `scripts/taxonomy-lint.sh`; also `scripts/lib/task-phases.awk`, `scripts/scout-ready.sh` | **Replace with *design*** — Phase 102, major. |
| *Memory* (the `.sparkle/` folder) | The project's Sparkle files | docs prose, plus `context/memory-manifest.md`, `context/ignite/memory-refresh.md`, probe key `memory_exists` (10 files cite them) | None for the folder. Collides with the host: Claude Code's [memory docs](https://code.claude.com/docs/en/memory) say "Claude Code has two complementary memory systems" (CLAUDE.md and auto memory) | names (internal) | **Retired.** Docs prose done in this PR; the files and key move in Phase 103. Say "the `.sparkle/` folder". |
| *archive* leftovers: `archive_strategy`, "archive" as a verb in close-out prose and `scripts/futures-ledger.sh` output | How `/sparkle:close` lands its PR; finishing a task | 7 (key); ~6 (prose) | None; 7.0.0 already chose *close-out*. `merge_strategy` was rejected: git uses "merge strategies" for its own algorithms ([git-scm](https://git-scm.com/docs/merge-strategies)) | names (consumer config key) | **Replace**: key → `close_strategy` (Phase 102, rides the same major); prose → *close-out* / *closed task* (Phase 103). |
| *entry lane* | The prologue every command runs first | 33; `context/entry-lane.md` | pre-flight checks — kubeadm init "Runs a series of pre-flight checks to validate the system state before making changes" ([kubernetes.io](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-init/)) | names (internal path) | **Replace with *preflight*** — `context/preflight.md`, Phase 103. The workflow graph's other lanes no longer ship. |
| *metadata lane* | The `sparkle-metadata` branch and its CI sync | 4 | None; the glossary already says *metadata branch* | prose | **Replace with *metadata branch*** — `docs/` done here, the rest Phase 103. |
| *term pack* | The glossary subset handed to build agents | 5 | None found | prose | **Replace with *glossary excerpt*** — Phase 103. |
| *walker* | Agent that walks one journey section in a browser | 34 | None found. Playwright's agents are planner, generator, healer ([playwright.dev](https://playwright.dev/docs/test-agents)); none walks a journey | names | **Keep.** |
| *synthesizer* | Agent that merges many agents' findings into one verdict or report | 54 | None found for the e2e one | names | **Keep.** |
| *Scout* | Splits a request into a graph of session-sized tasks | 63; 5 scripts | Closest: work breakdown structure, "a breakdown of a project into smaller components" ([Wikipedia](https://en.wikipedia.org/wiki/Work_breakdown_structure)) — a heavier, project-wide artifact | names | **Keep.** A component name, not a concept. |
| *Iron Law* | No fix without a root cause first | 17 | Root-cause analysis is the method ([Wikipedia](https://en.wikipedia.org/wiki/Root-cause_analysis)); the Iron Law is the rule that requires it | names | **Keep.** |
| *Trust Ledger* / *trust package* | Per-phase evidence record; its one-screen PR summary | 46 | Closest: SLSA *attestation*, "an authenticated statement (metadata) about a software artifact" ([slsa.dev](https://slsa.dev/spec/v1.0/attestation-model)) — signed; this is not | gated (`TASK_SECTIONS`) | **Keep.** |
| *phase gate* | Checks a command must clear before it starts | 41 | Phase-gate process: stages "separated by decision points (known as gates)" ([Wikipedia](https://en.wikipedia.org/wiki/Phase-gate_process)) | — | **Keep** — already the industry word. |
| *close-out* | The document that marks a task done | 29 | No checked source (PMI's page refused the fetch); plain English | — | **Keep.** |
| *capture* | Verify's short record of a task | 72 (mostly ordinary English) | None found | — | **Keep.** |
| *futures ledger* | One structural reading per closed task | 9 | *Futures* is Kent Beck's word; *ledger* is plain English | — | **Keep.** |
| *Tier 0* | A gate that is a script with an exit code | 15 | None; Sparkle's own determinism ladder | — | **Keep.** |
| *rolling admin PR* | The `chore/sparkle-admin` PR that collects admin writes | 9 | None found | — | **Keep.** |

## 2. What this hands on

- **Phase 102 (major, gated):** the `creative` cluster → *design*, and `archive_strategy` →
  `close_strategy`. Both change files a project owns, so they share one major bump.
- **Phase 103 (minor, names + prose, internal):** `memory-manifest.md` → `sparkle-manifest.md`,
  `ignite/memory-refresh.md` → `ignite/refresh.md`, `memory_exists` → `sparkle_exists`,
  `entry-lane.md` → `preflight.md`, and the prose renames (*metadata branch*, *glossary
  excerpt*, *close-out* for the archive verb). No project file moves.
- **Phase 51's dictionary** gets only the kept terms: walker, synthesizer, Scout, Iron Law, Trust
  Ledger / trust package, phase gate, close-out, capture, futures ledger, Tier 0, rolling admin
  PR — plus *design* and *preflight* once 102 and 103 ship.

## 3. Rejects — do not reintroduce

*spike card*, *spike artifact*, *creative phase*, *Memory* (for `.sparkle/`), *archive* (for
closing a task), *entry lane*, *metadata lane*, *term pack*. Each row above says what it became.
