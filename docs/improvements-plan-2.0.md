# Sparkle — 2.0 Improvements Plan

**Status**: Proposed
**Source**: Findings from the nested-Claude UAT of `feature/parallelization-redesign-v0.4` (2026-06-18)
**Related**: [parallelization-redesign-v0.4.md](parallelization-redesign-v0.4.md)

---

## How these were found

A full lifecycle was exercised against a throwaway private GitHub repo using a **nested `claude` session** (`--plugin-dir` pointed at the v0.4 branch) driven through tmux, with two simulated teammates' `feature/*` branches. The redesign's headline behaviors all held up:

- per-entity task files merged **conflict-free** in parallel (the core goal),
- every memory-bank change reached `main` **only via a PR merge commit** (no direct commits to the protected branch),
- the rolling `chore/sparkle-admin` PR **appended** a second admin op instead of opening a new PR,
- discovery / team-status / context-line / owner-attribution rendered correctly,
- `/sparkle-doctor` graded 7 green / 1 yellow / 0 red,
- invariant 7 (clean-tree gate), slug-collision detection, and product-scope guards all fired.

The items below are the gaps and ergonomic rough edges that surfaced. None block the v2.0 release; they are quality/DX follow-ups.

---

## Issues to fix

### I1 — PR labels are never applied (Section 9 partially unimplemented)
**Severity**: Medium (cosmetic + breaks label-based routing/automation)

Every sparkle-opened PR (init `#1`, feature `#2/#3`, chore-admin `#4`) came out with `labels: []`. The command correctly *notices* the label is undefined and degrades gracefully ("title prefix conveys it"), but the spec's `sparkle:feature` / `sparkle:chore-admin` / `sparkle:learning-consolidation` labels never materialize. Any CODEOWNERS-or-label-based review routing or PR filtering the team builds on top of these labels silently won't work.

**Fix**: Before `gh pr create --label <x>`, ensure the label exists idempotently:
```
gh label create "<label>" --color <hex> --description "<desc>" 2>/dev/null || true
```
Do this once per category (feature/chore-admin/learning/init/upgrade/migration). Alternatively, `/sparkle-init` and `/sparkle-doctor` can provision the full label set up front, and `--normalize` can backfill it.
**Where**: `context/pr-conventions.md` (label provisioning step), referenced from `sparkle-init.md`, `sparkle-archive.md`, `sparkle-roadmap.md`. Add a `/sparkle-doctor` check (C9: "sparkle PR labels defined").

### I2 — `/sparkle-init` overwrites a pre-existing `.claude/settings.local.json` instead of merging
**Severity**: Medium

Init writes hardened permission defaults + the SessionEnd logging hook into `.claude/settings.local.json`. The spec (`context/init/permissions-setup.md`) describes *merge rules*, but in practice, when the file already exists, init proposed a full **overwrite** prompt. Declining leaves session logging un-wired. (Surfaced partly because the test harness pre-created that file, but the overwrite-vs-merge path is real.)

**Fix**: Make the settings write a true deep-merge (preserve existing `allow`/`deny`/`defaultMode`, add only sparkle's entries that are missing). Never present a wholesale overwrite of a user-authored settings file. If unmergeable, show a diff of *only the additions* and ask to apply those.
**Where**: `context/init/permissions-setup.md`.

### I3 — Inconsistent interactive prompting in `/sparkle-roadmap feature create`
**Severity**: Low

One invocation surfaced a full Slug/Complexity/Priority form; another silently defaulted to Level 2 / medium priority with no form. The difference (collision present vs not) is defensible but the UX is unpredictable.

**Fix**: Pick one rule and document it — e.g. "always confirm complexity+priority unless `--level`/`--priority` flags are passed (or `--yes` accepts defaults)." Add the flags so scripted/non-interactive use is deterministic.
**Where**: `commands/sparkle-roadmap.md` (feature create section).

---

## Improvement suggestions

### S1 — Shorten the command namespace to `sparkle` ⭐
**Severity**: Medium DX win

Plugin commands are namespaced from the plugin name, so the fully-qualified form today is `/sparkle:sparkle-roadmap`. That matters because **typing the unqualified `/sparkle-roadmap` with arguments fails** ("Unknown command") — args only work after the qualified name is accepted from autocomplete. The qualified name is long and the `sparkle-` prefix is doubled (`sparkle:sparkle-roadmap`).

**Proposal**: Rename the plugin to **`sparkle`** so commands become `/sparkle:sparkle-init`, `/sparkle:sparkle-roadmap`, etc. Optionally also drop the redundant `sparkle-` from command files so the surface is `/sparkle:init`, `/sparkle:roadmap`, `/sparkle:build`, `/sparkle:doctor`, `/sparkle:plan` — short, memorable, and the namespace already says "sparkle."
- `.claude-plugin/plugin.json` `name: "sparkle"` → `"sparkle"`
- `.claude-plugin/marketplace.json` plugin `name` + install instructions
- README / CLAUDE.md / CLAUDE-template install + command tables
- No aliases needed (2.0.0 is unreleased — nothing to keep backward-compatible); the marketplace listing can still read "Sparkle."

**Caveat to verify**: confirm the install command and any docs that hardcode `sparkle@sparkle` are updated together, and that `${CLAUDE_PLUGIN_ROOT}` references are name-independent (they are — they're path-based).

### S2 — Auto-provision labels + CODEOWNERS as a first-class init/doctor step
Folds in I1. `/sparkle-init` should offer (and `/sparkle-doctor --normalize` should backfill) the full `sparkle:*` label set and, when multi-contributor, a starter `CODEOWNERS`. This closes both the C3 yellow and the empty-labels gap in one motion.

### S3 — Idempotent `gh label create` helper in PR conventions
A single documented snippet (used by every PR-opening command) that ensures a label exists before attaching it. Prevents the silent label drop and is the minimal version of S2.

### S4 — Deterministic / non-interactive flags across mutating commands
`--level`, `--priority`, `--slug` (exists), and a global `--yes` to accept inferred defaults. Makes the commands scriptable and CI-friendly, and resolves I3. Pairs well with the future "CI runs `/sparkle doctor` on projectConfig PRs" idea in the redesign's open-questions.

### S5 — Document the namespaced-command + ghost-text gotchas for automation
For anyone scripting sparkle (or replicating this UAT): (a) plugin slash-commands must be invoked by the **qualified** name when passing args verbatim; (b) the Claude Code TUI renders AI-suggested *next-prompt ghost text* in the input box that is indistinguishable from typed input under `tmux capture-pane` — always clear the line before sending. Put this in a short `docs/automation-notes.md` or the UAT spec.

### S6 — Surface the post-merge admin-branch lifecycle in status
When `chore/sparkle-admin` has been merged + deleted, the next status/command already handles it (recreates fresh off `metadata_branch`). Consider a one-line note in `/sparkle` status ("admin branch merged — will recreate on next admin op") so the deleted-branch state never looks like an error to a returning user. (The command already explained this unprompted during the UAT; just make it a standard status line.)

---

## Suggested sequencing

**All items fold into 2.0.0** — it has not been released yet, so there is no version to increment and no backward-compatibility burden. The ordering below is about implementation effort/risk within the 2.0.0 work, not separate releases.

| Order | Items | Rationale |
|---|---|---|
| **First** | I1/S3 (labels), I2 (settings merge) | Correctness; small, isolated changes |
| **Then** | S1 (`sparkle` namespace), S4 (deterministic flags) | DX wins; S1 is a coordinated rename — cheapest to do **now**, before 2.0.0 ships and the long names get baked into anyone's muscle memory or scripts |
| **Opportunistic** | I3, S2, S5, S6 | Polish; fold into the above where they touch the same files |

Note: S1 (rename) is the one item that gets materially harder after release. Doing it pre-2.0.0 means **no aliases and no migration note are needed** — there's no installed base of the old command names to preserve. After 2.0.0 ships it would require deprecation shims. Land it before the release.