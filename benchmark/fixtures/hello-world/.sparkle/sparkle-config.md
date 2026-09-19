# Project Configuration

## Sparkle

This section is auto-managed by `/sparkle:ignite`. Do not edit manually.

- **Sparkle Version**: 0.0.0-fixture
- **Initialized**: fixture-pinned
- **Last Updated**: fixture-pinned

## Git & Branching (v2)

Classic mode: single branch, protected, bookkeeping via PR. `worktree_root`
is a placeholder — `benchmark/harness.py`'s stage step rewrites it to an
absolute path under the run's scratch directory before the SUT's first
commit, so worktrees never leak outside the disposable run.

```yaml
metadata_branch: main
protected_branches: [main]
pr_target: main
sync_automation: none
archive_strategy: push-and-pr
worktree_root: {{WORKTREE_ROOT}}
```

## Team

```yaml
team:
  # Self-populating — left empty on purpose, backfilled by the first
  # mutating command the harness drives.
```

## E2E

Not configured — this fixture has no UI to walk.

## Notes

This is a pinned fixture, not a live project. Do not run `/sparkle:ignite`
against it — it is already initialized. Changes here should stay minimal;
see `benchmark/fixtures/hello-world/README.md`.
