# Project Configuration Template

`.sparkle/sparkle-config.md` holds **machine-config only** — settings sparkle reads for routing and automation: version stamp, git/branching keys, the team roster, E2E defaults, glossary policy, and the opt-in Story Complete universe path. It carries **no** reference or narrative content.

> Component structure, development commands, and test execution strategy do **not** live here — their single home is `.sparkle/standards.md` (see `context/sparkle-manifest.md`). Project foundation and product context live in `.sparkle/product.md`.

## Sparkle

This section is auto-managed by `/sparkle:ignite`. Do not edit manually.

- **Sparkle Version**: [SPARKLE_VERSION]
- **Initialized**: [DATE]
- **Last Updated**: [DATE]

## Git & Branching (v2)

Read by every sparkle command for branch routing and protected-branch enforcement (see `context/branch-routing.md`).

```yaml
metadata_branch: main            # canonical branch for project state
protected_branches: [main]       # sparkle never commits to these — all writes go via PR
pr_target: main                  # sparkle PRs target this (normally = metadata_branch)
sync_automation: none            # status record for /sparkle:doctor (NOT a mode switch):
                                 # none | github-actions
close_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Defaults shown are for single-branch (solo) projects — **classic mode**, where
`metadata_branch` is a protected branch and bookkeeping reaches it via PR (unchanged from
v2.0). For teams, `/sparkle:ignite` proposes the **dedicated `sparkle-metadata` branch** (see
`context/metadata-branch-sync.md`): a fixed-name, **unprotected** Sparkle branch that
CI auto-syncs to a protected `pr_target`. Mode is **derived** from config —
`dedicated-lane ⇔ metadata_branch ∉ protected_branches` — never a flag. The dedicated-lane
shape is:

```yaml
metadata_branch: sparkle-metadata    # truth lives here; sparkle reads + writes bookkeeping here
protected_branches: [dev, main]  # sparkle-metadata is deliberately NOT protected
pr_target: dev                   # code close-outs target dev; bookkeeping pushed directly to sparkle-metadata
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

## E2E

Project-wide defaults for `/sparkle:verify`. Edit freely — these are read at the start of every E2E run. All keys are optional; omitted keys fall back to plugin defaults.

- **default_sections**: happy,mobile         # Default for `/sparkle:verify` when --sections is not passed.
                                              # Vocabulary: happy | mobile | negatives | errors | all
                                              # Examples:
                                              #   happy,mobile         (fastest signal — recommended for most teams)
                                              #   happy,mobile,errors  (catch error-path regressions too)
                                              #   all                  (full coverage; ~12-16 min)
- **default_skip_ux_check**: false           # When true, treat --skip-ux-check as on by default
- **default_environment**: dev                # Which `environments[*].name` from e2e-config.md to use
- **artifact_git_policy**: ignore             # ignore | commit — controls whether run-scoped artifacts
                                              # (screenshots, GIFs) are committed alongside the markdown report

## Glossary

Naming-drift enforcement policy for the standards-check naming step
(`agents/build-standards-agent.md`, backed by `scripts/glossary-lint.sh`).
Read once `.sparkle/c4/c4-glossary.md` exists — absent glossary always skips
regardless of this key (nothing to check against yet).

- **glossary_enforcement**: warn    # off | warn | block
                                     #   off   - naming findings are never surfaced, even informationally
                                     #   warn  - default on adoption. RENAME findings surface as `naming`,
                                     #           severity info — never blocks
                                     #   block - RENAME findings are `naming`, severity Blocker.
                                     #           AMBIGUOUS findings (unratified clusters) are always info,
                                     #           in every mode — there is no canonical decision yet to enforce

## Story Complete

Opt-in spec gate (ROADMAP.md Phase 18a). Set this when the project keeps its
specification as a [Story Complete](https://github.com/marc-gardiner/story-complete)
universe. Empty or absent means off, and nothing below changes how Sparkle behaves.

- **universe_path**:                 # repo-relative path to the universe directory, e.g. universe/chronium
                                     # Set, it does two things (both via scripts/spec-gate.sh):
                                     #   - /sparkle:build refuses to start until the universe exists,
                                     #     holds at least one node, and nsm-validate is installed
                                     #   - every build phase (Step 7) and /sparkle:task's no-spec path
                                     #     run `nsm-validate --path <universe_path>`; a spec problem
                                     #     or a broken setup stops the work before it commits
                                     # Needs nsm-validate on PATH — Story Complete's Python package
                                     # `story-complete` (pipx install; see that repo's docs/SETUP.md)

## Scout

Context budgets for Scout's graph (ROADMAP.md Phase 89). `scripts/scout-graph-check.sh`
fails any task whose `est_context_tokens` is over its model's budget, and Scout splits it.
Absent means 400000: 40% of the 1M-token window every 5.5 model has
([models overview](https://platform.claude.com/docs/en/about-claude/models/overview)).
The budget is the session's whole context, start-up cost included. The gate checks Scout's
estimate, which leaves start-up cost out, so a task's real `Peak context` can pass the budget
while its estimate did not; `/sparkle:close` warns when it does.

- **context_budget_sonnet**: 400000
- **context_budget_opus**: 400000

## Notes

Add any additional context:
- Known issues or quirks
- Performance considerations
- CI/CD-specific configurations
- Local development tips