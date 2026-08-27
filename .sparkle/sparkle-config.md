# Project Configuration

`.sparkle/sparkle-config.md` holds **machine-config only** — settings Sparkle reads for
routing and automation. No reference or narrative content (that lives in `product.md`,
`standards.md`, `architecture.md`, `technology.md`).

## Sparkle

This section is auto-managed by `/sparkle:init`. Do not edit manually.

- **Sparkle Version**: 6.0.1
- **Initialized**: 2026-08-27
- **Last Updated**: 2026-08-27

## Git & Branching (v2)

Read by every sparkle command for branch routing and protected-branch enforcement (see
`context/branch-routing.md`).

```yaml
metadata_branch: main            # canonical branch for project state
protected_branches: [main]       # sparkle never commits to these — all writes go via PR
pr_target: main                  # sparkle PRs target this
sync_automation: none            # status record for /sparkle:doctor: none | github-actions
archive_strategy: push-and-pr
worktree_root: ~/sparkle-wt/sparkle/
```

Classic single-branch (solo) mode: `metadata_branch` is protected and bookkeeping reaches it
via PR.

## Team

Maps each contributor's git identity (email) to a friendly first name.

```yaml
team:
  # <git-email>: <friendly first name> — crowd-sourced and self-populating; every mutating
  # command backfills the current author's entry before pushing if it is missing. Keyed by
  # email, so re-adds are idempotent. Safe to edit by hand.
```

## Notes

- **This repo dogfoods Sparkle as of 2026-08-27.** It also builds Sparkle itself — the
  `/sparkle:*` workflow runs on top of `CLAUDE.md` and `docs/guiding-principles.md`, which
  still govern.
- No UAT surface (Markdown/shell/Python plugin, no dev server) — `/sparkle:verify uat` is not
  configured.
