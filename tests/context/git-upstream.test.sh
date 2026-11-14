#!/usr/bin/env bash
# Tests for the git prose that cuts a branch or reaches the network.
#
# A branch cut from `origin/<base>` tracks that ref by default (git's branch.autoSetupMerge), so a
# plain `git push` from it aims at the base branch (BUG-420, CR-420). Every place that cuts a task
# or Sparkle branch by hand names `--no-track`, and the first push names `-u`. Discovery says
# what to do when GitHub cannot be reached (CR-541, CR-542) and bounds how long a fetch waits
# (CR-543). The wiring is prose, so these cases read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file with carriage returns taken off and line breaks turned into spaces, so a
# sentence wrapped across lines reads as one.
flat() { tr -d '\r' < "$REPO_ROOT/$1" | tr '\n' ' ' | tr -s ' '; }

t "CR-420: the auto-branching sequence cuts with --no-track and pushes with -u"
  OUTPUT=$(flat context/branch-routing.md)
  expect_out 'git switch --no-track -c <branch> <base ref>'
  expect_out 'git push -u origin <branch>'

t "CR-420: ignite cuts sparkle/admin with --no-track"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out 'git branch --no-track sparkle/admin origin/<metadata_branch>'

t "CR-420: spec cuts the task branch with --no-track and pushes it with -u"
  OUTPUT=$(flat commands/spec.md)
  expect_out 'git switch --no-track -c <type>/<slug> origin/<pr_target>'
  expect_out 'git push -u origin <type>/<slug>'

t "CR-420: the learning step creates sparkle/learning with --no-track and pushes it with -u"
  OUTPUT=$(flat context/learning.md)
  expect_out 'git checkout --no-track -b sparkle/learning origin/<metadata_branch>'
  expect_out 'git push -u origin sparkle/learning'

t "BUG-420: close's first push sets the upstream"
  OUTPUT=$(flat context/close/merge-and-pr.md)
  expect_out 'git push -u origin "${BRANCH}"'

t "BUG-521: verify and the close gate hand step-dropped.sh a commit id, not a bare branch name"
  OUTPUT=$(flat commands/verify.md)
  expect_out 'step-dropped.sh . <slug> verify "$(git rev-parse <branch>)"'
  OUTPUT=$(flat context/phase-gates.md)
  expect_out 'step-dropped.sh . <slug> verify "$(git rev-parse <branch>)"'

t "CR-541: the pre-write check names the offline case: local tip, local writes go ahead, push waits"
  OUTPUT=$(flat context/discovery.md)
  expect_out 'when discovery printed `WARNING: cached refs only`'
  expect_out 'check the local tip with `git rev-parse` only'
  expect_out 'let the local writes (branch checkout, commit) go ahead'
  expect_out 'Push and PR need the network'
  expect_out 'GitHub cannot be reached; the work is committed locally, push when it is back'

t "CR-542: the offline rule covers git ls-remote as well as git fetch"
  OUTPUT=$(flat context/discovery.md)
  expect_out 'If `git fetch` or `git ls-remote` fails'

t "CR-543: discovery's fetch runs under git's low-speed limit"
  OUTPUT=$(flat context/discovery.md)
  expect_out 'GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20 git fetch origin --prune'
  expect_out 'An aborted call is a failed one'
  expect_out 'https://git-scm.com/docs/git-config'

t "BUG-420: roadmap's admin write path and spec's design stage push a new branch with -u"
  OUTPUT=$(flat commands/roadmap.md)
  expect_out 'git push -u origin sparkle/admin'
  OUTPUT=$(flat context/spec/design-options.md)
  expect_out 'git push -u origin <type>/<slug>'
  expect_no_out 'git push origin <type>/<slug>'
