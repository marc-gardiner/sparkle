#!/usr/bin/env bash
# Tests for where /sparkle:ignite commits the files it writes under .github/ (ROADMAP.md Phase 87,
# Wave 3b; the follow-up to 18.16.0's CI offer).
#
# Ignite writes four kinds of .github/ file: the CI workflow (quality-topology.md § 4), the
# sync workflow and a patched deploy workflow (the dedicated sparkle-metadata lane), and
# CODEOWNERS. Before this rule only the CI workflow had a home. CODEOWNERS went into the init
# commit, which in the dedicated lane is a pull request to sparkle-metadata, where the Guard job
# reverts anything outside .sparkle/ and where GitHub would not read it for pull requests into
# pr_target anyway. The sync workflow and the deploy patch were committed nowhere.
#
# The rule is stated once, in context/ignite/ignite-flow.md § Commit Init Writes, and the three
# places that write a .github/ file point at it. The flow is prose, so these cases read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
QT="$REPO_ROOT/context/ignite/quality-topology.md"
SBOM="$REPO_ROOT/context/ignite/sbom-init.md"
SYNC="$REPO_ROOT/context/metadata-branch-sync.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop. Carriage returns are taken off, so a CRLF
# checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# The rule's own paragraph.
rule() {
  section "$FLOW" '^### Commit Init Writes' '^### Final Summary' \
    | grep -F "**Ignite's \`.github/\` writes are project code, not Sparkle metadata.**"
}

STATUS=0

# ---------------------------------------------------------------------------
# The rule: ignite-flow.md § Commit Init Writes
# ---------------------------------------------------------------------------

t "the rule names every .github/ file ignite writes"
  OUTPUT=$(rule)
  expect_out '`.github/workflows/sparkle-quality-per-pr.yml`'
  expect_out '`.github/workflows/sparkle-metadata-sync.yml`'
  expect_out 'any deploy workflow the circuit breaker patched'
  expect_out '`.github/CODEOWNERS`'

t "the rule says why they belong on pr_target"
  expect_out 'They belong on `pr_target`'
  expect_out "GitHub asks code owners for review from a pull request's base branch"
  expect_out '#codeowners-file-location'
  expect_out '`sparkle-metadata` may differ from `pr_target` only under `.sparkle/`'

t "the invariant the rule leans on still says sparkle-metadata holds only .sparkle/"
  OUTPUT=$(tr -d '\r' < "$SYNC")
  expect_out '`sparkle-metadata` only ever differs from `pr_target` by files under `.sparkle/`.'
  OUTPUT=$(tr -d '\r' < "$SYNC" | grep -c '^## The Sparkle-only invariant$')
  if [ "$OUTPUT" = 1 ]; then _ok; else _no "expected the heading the rule names: ## The Sparkle-only invariant"; fi

t "they join the init commit only when pr_target is metadata_branch"
  OUTPUT=$(rule)
  expect_out 'they join the init commit **only when `pr_target` is `metadata_branch`**'

t "when the two differ they stay uncommitted and the summary says to open a PR to pr_target"
  expect_out 'leave them out of the commit, uncommitted in the working tree'
  expect_out 'Commit <each .github/ file ignite wrote> in a pull request to <pr_target>;'

t "the protected path stages them only when pr_target is metadata_branch"
  OUTPUT=$(section "$FLOW" '^[*][*]Protected-branch path[*][*]' '^[*][*]If the PR CLI')
  expect_out "and ignite's \`.github/\` writes when \`pr_target\` is \`metadata_branch\` (above)"

t "the unprotected path's direct commit takes them"
  OUTPUT=$(section "$FLOW" '^### Commit Init Writes' '^### Final Summary')
  expect_out "Stage the init writes, ignite's \`.github/\` writes included,"

t "the rule is stated once: no other command, agent or context file restates it"
  OUTPUT=$(grep -rnF 'only when `pr_target` is `metadata_branch`' \
    "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" | sed "s|^$REPO_ROOT/||")
  if [ "$(printf '%s\n' "$OUTPUT" | grep -c .)" = 1 ]; then _ok
  else _no "expected the rule's condition in exactly one place" "$OUTPUT"; fi
  expect_out 'context/ignite/ignite-flow.md:'

# ---------------------------------------------------------------------------
# The writers point at it
# ---------------------------------------------------------------------------

t "the sync-workflow scaffold points at the rule"
  OUTPUT=$(section "$FLOW" '^#### Scaffold the Dedicated' '^#### Write the Git')
  expect_out 'The sync workflow and a patched deploy file are `.github/` writes'
  expect_out '`§ Commit Init Writes (Branch Routing)` says where they are committed.'

t "the CODEOWNERS offer points at the rule and no longer commits on its own"
  OUTPUT=$(section "$FLOW" '^### CODEOWNERS Offer' '^---')
  expect_out 'It is a `.github/` write: `§ Commit Init Writes (Branch Routing)`, next, says where it is'
  expect_no_out 'Include the file in'

t "the CODEOWNERS offer runs before the commit, so the rule covers it"
  co=$(tr -d '\r' < "$FLOW" | grep -n '^### CODEOWNERS Offer (optional)$' | cut -d: -f1)
  ci=$(tr -d '\r' < "$FLOW" | grep -n '^### Commit Init Writes (Branch Routing)$' | cut -d: -f1)
  if [ -n "$co" ] && [ -n "$ci" ] && [ "$co" -lt "$ci" ]; then _ok
  else _no "expected § CODEOWNERS Offer (line ${co:-none}) before § Commit Init Writes (line ${ci:-none})"; fi

t "the Learner Loop's no goes on to the CODEOWNERS offer, not past it"
  OUTPUT=$(tr -d '\r' < "$SBOM")
  expect_out 'If **N**: continue to `context/ignite/ignite-flow.md § CODEOWNERS Offer (optional)`'

t "the CI offer points at the rule"
  OUTPUT=$(section "$QT" '^## 4[.]' '^## 5[.]')
  expect_out 'It is a `.github/` write:'
  expect_out '`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)` says where it is'
