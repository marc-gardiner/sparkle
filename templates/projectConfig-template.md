# Project Configuration Template

`memory-bank/projectConfig.md` holds **machine-config only** — settings sparkle reads for routing and automation: version stamp, git/branching keys, the team roster, and UAT defaults. It carries **no** reference or narrative content.

> Component structure, development commands, and test execution strategy do **not** live here — their single home is `memory-bank/techContext.md` (see `context/memory-bank-manifest.md`). Project foundation and product context live in `memory-bank/productBrief.md`.

## Sparkle

This section is auto-managed by `/sparkle:init`. Do not edit manually.

- **Sparkle Version**: [SPARKLE_VERSION]
- **Initialized**: [DATE]
- **Last Updated**: [DATE]

## Git & Branching (v2)

Read by every sparkle command for branch routing and protected-branch enforcement (see `context/branch-routing.md`).

```yaml
metadata_branch: main            # where memory-bank truth lives
protected_branches: [main]       # sparkle never commits to these — all writes go via PR
pr_target: main                  # sparkle PRs target this (normally = metadata_branch)
sync_automation: none            # status record for /sparkle:doctor (NOT a mode switch):
                                 # none | github-actions | gitlab-ci | azure-pipelines
archive_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Defaults shown are for single-branch (solo) projects — **classic mode**, where
`metadata_branch` is a protected branch and bookkeeping reaches it via PR (unchanged from
v2.0). For teams, `/sparkle:init` proposes the **dedicated `sparkle-metadata` lane** (see
`context/metadata-branch-sync.md`): a fixed-name, **unprotected** memory-bank branch that
CI auto-syncs to a protected `pr_target`. Mode is **derived** from config —
`dedicated-lane ⇔ metadata_branch ∉ protected_branches` — never a flag. The dedicated-lane
shape is:

```yaml
metadata_branch: sparkle-metadata    # truth lives here; sparkle reads + writes bookkeeping here
protected_branches: [dev, main]  # sparkle-metadata is deliberately NOT protected
pr_target: dev                   # code archives target dev; bookkeeping pushed directly to sparkle-metadata
sync_automation: github-actions  # what was scaffolded; doctor verifies it
```

`sync_automation` only records what init/upgrade scaffolded so `/sparkle:doctor` can verify
automation health; it does not change routing. The dev → main promotion is your team's
release process; sparkle does not manage it.

## Team

Maps each contributor's git identity (email) to a friendly first name. Used for owner attribution and every human-facing display (`/sparkle:go` status, the context line, `@you`) so they read `Sarah is mid-build`, not a skewed git handle (see `context/discovery.md` § Owner Attribution).

```yaml
team:
  # <git-email>: <friendly first name>
  # Crowd-sourced and self-populating: every mutating command backfills the
  # current author's entry (from `git config user.email`) before pushing, if
  # it is missing — so the roster fills in as the team works, with no upfront
  # roster collection at init. Keyed by email, so re-adds are idempotent.
  # Safe to edit by hand (fix a name, add a teammate ahead of time).
  sarah@example.com: Sarah
```

If the map is absent or has no entry for an author, displays fall back to the raw git author name (`%an`).

## UAT

Project-wide defaults for `/sparkle:uat`. Edit freely — these are read at the start of every UAT run. All keys are optional; omitted keys fall back to plugin defaults.

- **default_sections**: happy,mobile         # Default for `/sparkle:uat` when --sections is not passed.
                                              # Vocabulary: happy | mobile | negatives | errors | all
                                              # Examples:
                                              #   happy,mobile         (fastest signal — recommended for most teams)
                                              #   happy,mobile,errors  (catch error-path regressions too)
                                              #   all                  (full coverage; ~12-16 min)
- **default_skip_ux_check**: false           # When true, treat --skip-ux-check as on by default
- **default_environment**: dev                # Which `environments[*].name` from uat-config.md to use
- **artifact_git_policy**: ignore             # ignore | commit — controls whether run-scoped artifacts
                                              # (screenshots, GIFs) are committed alongside the markdown report
- **uat_required_for_archive**: false         # When true, /sparkle:archive surfaces a warning unless a
                                              # PASS report exists for the task

## Notes

Add any additional context:
- Known issues or quirks
- Performance considerations
- CI/CD-specific configurations
- Local development tips