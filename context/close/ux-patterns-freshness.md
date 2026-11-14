# ux-patterns.md freshness check (soft warning)

Loaded by `/sparkle:close`'s close-out (`commands/close.md` § ux-patterns.md Freshness Check)
only when `.sparkle/ux-patterns.md` exists on the metadata branch. Advisory; it never blocks.

**Purpose**: Surface a recommendation to refresh `.sparkle/ux-patterns.md` when this task touched UI files. The patterns file drifts as the UI evolves; without a nudge, teams silently lose UX-conformance signal in `/sparkle:verify`.

**Soft check only — does NOT block the close.**

**Skip if**:
- `.sparkle/ux-patterns.md` does not exist on `metadata_branch` (project hasn't opted in to E2E yet)
- The task's changes do not appear to touch UI files (heuristic below)

**Detect UI-Touching Changes.** Run from the worktree root:

```bash
git diff --name-only origin/<pr_target>...HEAD 2>/dev/null
# the feature's base ref (branch-routing.md § Base Ref by Bucket); collapsed, == origin/<metadata_branch>
```

Treat the change set as **UI-touching** if any line matches:
- A directory prefix: `components/`, `pages/`, `app/`, `apps/*/components/`, `apps/*/pages/`, `apps/*/app/`
- A filename pattern: `*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.scss`, `*.sass`, `*.less`, `*.css`
- A config file: `tailwind.config.*`, `postcss.config.*`

If none match, stop here and return to the close-out.

**Read Patterns File Last-Updated Date.** Read the `**Last Updated**` field from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/ux-patterns.md`. If absent or unparseable, treat as `unknown`.

**Emit Soft Warning.** Display (do NOT block):

```
─────────────────────────────────────────────────────────────────────────
ℹ️  ux-patterns.md freshness check (advisory)

This task touched UI files. .sparkle/ux-patterns.md was last updated
on <date | unknown>.

If this task introduced or shifted any of the following:
  - new component patterns (e.g., a new dialog kind, a new inspector layout)
  - changed primary-action placement / form-validation timing / loading states
  - new mobile breakpoints or responsive behavior
  - new toast or banner styles

…consider refreshing ux-patterns.md so future /sparkle:verify runs catch
regressions accurately:

  hand-edit .sparkle/ux-patterns.md directly
  (or delete it: the next /sparkle:verify browser run drafts a new one from the live app)

This is advisory — the close proceeds either way.
─────────────────────────────────────────────────────────────────────────
```
