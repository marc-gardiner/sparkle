#!/usr/bin/env bash
# Tests for where /sparkle:ignite commits the files it writes under .github/ (ROADMAP.md Phase 87,
# Wave 3b; the follow-up to 18.16.0's CI offer).
#
# Ignite writes one .github/ file: the CI workflow (quality-topology.md § 4). It is project
# code, and when pr_target is a different branch than metadata_branch, the init PR's merge would
# not put it where pull requests into pr_target see it.
#
# The rule is stated once, in context/ignite/ignite-flow.md § Commit Init Writes, and the two
# place that writes a .github/ file points at it. The flow is prose, so these cases read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
QT="$REPO_ROOT/context/ignite/quality-topology.md"
SBOM="$REPO_ROOT/context/ignite/sbom-init.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop. Carriage returns are taken off, so a CRLF
# checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# The rule's own paragraph.
rule() {
  section "$FLOW" '^### Commit Init Writes' '^### Final Summary' \
    | grep -F "**Ignite's \`.github/\` write is project code, not Sparkle metadata.**"
}

STATUS=0

# ---------------------------------------------------------------------------
# The rule: ignite-flow.md § Commit Init Writes
# ---------------------------------------------------------------------------

t "the rule names the .github/ file ignite writes"
  OUTPUT=$(rule)
  expect_out '`.github/workflows/sparkle-quality-per-pr.yml`'
  expect_no_out 'CODEOWNERS'

t "the rule says why it belongs on pr_target"
  OUTPUT=$(rule)
  expect_out 'It belongs on `pr_target`'
  expect_out 'the workflow runs on pull requests into it'

t "it joins the init commit only when pr_target is metadata_branch"
  OUTPUT=$(rule)
  expect_out 'it joins the init commit **only when `pr_target` is `metadata_branch`**'

t "when the two differ it stays uncommitted and the summary says to open a PR to pr_target"
  expect_out 'leave it out of the commit, uncommitted in the working tree'
  expect_out 'Commit <the .github/ file ignite wrote> in a pull request to <pr_target>;'

t "the protected path stages it only when pr_target is metadata_branch"
  OUTPUT=$(section "$FLOW" '^[*][*]Protected-branch path[*][*]' '^[*][*]If the PR CLI')
  expect_out "and ignite's \`.github/\` writes when \`pr_target\` is \`metadata_branch\` (above)"

t "the unprotected path's direct commit takes it"
  OUTPUT=$(section "$FLOW" '^### Commit Init Writes' '^### Final Summary')
  expect_out "Stage the init writes, ignite's \`.github/\` writes included,"

t "the rule is stated once: no other command, agent or context file restates it"
  OUTPUT=$(grep -rnF 'only when `pr_target` is `metadata_branch`' \
    "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" | sed "s|^$REPO_ROOT/||")
  if [ "$(printf '%s\n' "$OUTPUT" | grep -c .)" = 1 ]; then _ok
  else _no "expected the rule's condition in exactly one place" "$OUTPUT"; fi
  expect_out 'context/ignite/ignite-flow.md:'

# ---------------------------------------------------------------------------
# The writer points at it
# ---------------------------------------------------------------------------

t "the Learner Loop's no goes on to the commit step, not past it"
  OUTPUT=$(tr -d '\r' < "$SBOM")
  expect_out 'If **N**: continue to `context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`'

t "the CI offer points at the rule"
  OUTPUT=$(section "$QT" '^## 4[.]' '^## 5[.]')
  expect_out 'It is a `.github/` write:'
  expect_out '`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)` says where it is'
