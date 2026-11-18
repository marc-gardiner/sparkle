#!/usr/bin/env bash
# The shared text behind /sparkle:bug-hunt and /sparkle:docs-review: the preflight rows that let
# both run with no .sparkle/, the two sweep branches and the hunt document's place in branch
# routing, the manifest row, the severity line, the two agents' registry rows, the two labels, and
# context/sweep-findings.md, whose headings the two commands cite. The command and agent files
# themselves are asserted by their own tests. Each case is paired with a row in
# tests/mutants/sweep-plumbing.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# line <file> <fixed text> -- the first line of <file> (relative to the repo root) that holds the
# text, carriage returns off, or nothing.
line() { tr -d '\r' < "$REPO_ROOT/$1" | grep -F -- "$2" | head -1; }
# lastline <file> <fixed text> -- the last such line: the preflight names each step in two tables, and
# the second, When a step does not apply, is the one these commands extend.
lastline() { tr -d '\r' < "$REPO_ROOT/$1" | grep -F -- "$2" | tail -1; }
# has <file> <fixed text> -- OUTPUT is the first line holding the text; the case passes on any.
has() { OUTPUT=$(line "$1" "$2"); [ -n "$OUTPUT" ] && STATUS=0 || STATUS=1; OUTPUT="${OUTPUT:-no line in $1 holds: $2}"; }

# --- preflight: both commands are exempt like ignite and doctor ---------------------------------

for row in 'Discovery' 'The version check' 'Slug resolution' 'The branch sync' 'The phase gate'; do
  t "preflight, When a step does not apply: the $row row names bug-hunt and docs-review"
    OUTPUT=$(lastline context/preflight.md "| $row | ")
    expect_out '`bug-hunt`'
    expect_out '`docs-review`'
done

t "preflight: the version-check row says they run with no .sparkle/"
  OUTPUT=$(lastline context/preflight.md '| The version check |')
  expect_out 'they run with no `.sparkle/`'

# --- branch routing -------------------------------------------------------------------------------

t "branch routing: the taxonomy puts the hunt document in the Work-Specific bucket"
  OUTPUT=$(line context/branch-routing.md '| **Work-Specific**')
  expect_out 'bug-hunt/bug-hunt-<date>.md'

t "branch routing: both sweep branches are cut from the PR target, with the origin/HEAD fallback"
  OUTPUT=$(line context/branch-routing.md '| `sparkle/bug-hunt-<date>`, `sparkle/docs-review-<date>`')
  expect_out '`origin/<pr_target>`'
  expect_out 'refs/remotes/origin/HEAD'
  expect_out '[NO DEFAULT BRANCH]'

t "branch routing: sparkle is not a task type, so no task gate fires on the sweep branches"
  OUTPUT=$(line context/branch-routing.md '| `sparkle/bug-hunt-<date>`, `sparkle/docs-review-<date>`')
  expect_out '`sparkle` is not a task type'
  expect_out 'Never a protected branch'

t "branch routing: the routing table sends the hunt's tests and document to sparkle/bug-hunt-<date>, the PR to pr_target"
  OUTPUT=$(line context/branch-routing.md '| `/sparkle:bug-hunt`: the gated repro tests')
  expect_out '`.sparkle/bug-hunt/bug-hunt-<date>.md`'
  expect_out '**`sparkle/bug-hunt-<date>`**'
  expect_out '`pr_target` (the hunt PR)'

t "branch routing: the routing table sends docs-review's edits to sparkle/docs-review-<date>"
  OUTPUT=$(line context/branch-routing.md '| `/sparkle:docs-review`: the doc edits')
  expect_out '**`sparkle/docs-review-<date>`**'
  expect_out '`pr_target` (the docs-review PR)'

t "branch routing: doc-drift marks ride sparkle/admin when split and the docs-review branch when collapsed"
  OUTPUT=$(line context/branch-routing.md "| \`/sparkle:docs-review\`'s marks in")
  expect_out 'dismissed: fixed by /sparkle:docs-review <YYYY-MM-DD>'
  expect_out '**`sparkle/admin`** when split'
  expect_out 'rides `sparkle/docs-review-<date>` when collapsed'

t "branch routing: the sweep branches take a worktree made with git worktree add, not worktree-setup.sh"
  has context/branch-routing.md 'git worktree add -b <branch> <path> <base>'
  expect_exit 0

t "branch routing: the PR labels for the two sweep branches"
  has context/branch-routing.md 'a hunt branch → `sparkle:bug-hunt`; a docs-review branch → `sparkle:docs-review`'
  expect_exit 0

# --- the manifest, the taxonomy, the labels -------------------------------------------------------

t "manifest: .sparkle/bug-hunt/ is a canonical directory"
  OUTPUT=$(line context/sparkle-manifest.md '| `bug-hunt/` |')
  expect_out 'bug-hunt-<date>.md'
  expect_out 'Work-Specific'

t "taxonomy: for a sweep, Blocker means fix before the next release, and there is no INFO tier"
  has context/canonical-taxonomy.md '`Blocker` means "fix before the next release"'
  expect_exit 0
  has context/canonical-taxonomy.md 'A sweep has no INFO tier'
  expect_exit 0

t "pr-conventions: sparkle:bug-hunt is b60205 and sparkle:docs-review is fbca04"
  OUTPUT=$(line context/pr-conventions.md '| `sparkle:bug-hunt` |')
  expect_out '`b60205`'
  OUTPUT=$(line context/pr-conventions.md '| `sparkle:docs-review` |')
  expect_out '`fbca04`'
  OUTPUT=$(line context/pr-conventions.md 'ensure_label "sparkle:bug-hunt"')
  expect_out 'b60205 "Sparkle: whole-repo bug hunt"'
  OUTPUT=$(line context/pr-conventions.md 'ensure_label "sparkle:docs-review"')
  expect_out 'fbca04 "Sparkle: docs review"'

t "pr-conventions: the two sweep PR titles"
  has context/pr-conventions.md '`test: bug hunt <date> (<v> verified, <r> code-read)`'
  expect_exit 0
  has context/pr-conventions.md '`docs: docs review <date> (<n> decision(s) applied)`'
  expect_exit 0

# --- the agents' rows -----------------------------------------------------------------------------

t "capability shapes: bug-hunt-agent is mutate and docs-review-agent is verify"
  OUTPUT=$(line context/capability-shapes.md 'bug-hunt-agent                    mutate')
  expect_out 'mutate'
  OUTPUT=$(line context/capability-shapes.md 'docs-review-agent                 verify')
  expect_out 'verify'

t "capability shapes: the half-fit note says why bug-hunt-agent is mutate, half verify"
  has context/capability-shapes.md '- **`bug-hunt-agent` — filed `mutate`, half `verify`.**'
  expect_exit 0
  has context/capability-shapes.md 'Filing it `verify` would hide the grant.'
  expect_exit 0

t "model strategy: both sweep commands are recommended Sonnet"
  OUTPUT=$(line context/model-selection-strategy.md '| `/sparkle:bug-hunt` |')
  expect_out '**Sonnet**'
  OUTPUT=$(line context/model-selection-strategy.md '| `/sparkle:docs-review` |')
  expect_out '**Sonnet**'

t "model strategy: the Sweep Subagents table has Bug Hunt on Opus and Docs Review on Sonnet"
  has context/model-selection-strategy.md '### Sweep Subagents'
  expect_exit 0
  OUTPUT=$(line context/model-selection-strategy.md '| **Bug Hunt** |')
  expect_out '| **Opus** |'
  OUTPUT=$(line context/model-selection-strategy.md '| **Docs Review** |')
  expect_out '| **Sonnet** |'

# --- context/sweep-findings.md --------------------------------------------------------------------

for h in 'A finding names a file and a place' 'A finding carries its evidence' 'Proven or read' \
         'What was not looked at' 'The honest count' 'Severity and INFO'; do
  t "sweep-findings: the heading '## $h' is there, because both commands cite it"
    has context/sweep-findings.md "## $h"
    expect_exit 0
done

t "sweep-findings: the words for proven and read, in both commands"
  OUTPUT=$(line context/sweep-findings.md '| Ran or was counted |')
  expect_out '`verified`'
  expect_out '`measured`'
  OUTPUT=$(line context/sweep-findings.md '| Read |')
  expect_out '`code-read`'
  expect_out '`read`'

t "sweep-findings: only the session promotes a finding to verified"
  has context/sweep-findings.md 'Only the session can promote a finding to `verified`'
  expect_exit 0

t "sweep-findings: the not-looked-at list is worked out, by the guard's not-swept check and the scan's --coverage"
  has context/sweep-findings.md '`scripts/bug-hunt-guard.sh` checks the subtraction (`not-swept`)'
  expect_exit 0
  has context/sweep-findings.md '`scripts/docs-review-scan.sh --coverage`'
  expect_exit 0

t "sweep-findings: a ceiling is not a quota, and INFO is out of the count, the decisions and the fix order"
  has context/sweep-findings.md 'is the most a run reports, not a number to reach'
  expect_exit 0
  has context/sweep-findings.md 'it is not counted, it is not a decision for the human, and it is not in the fix order'
  expect_exit 0

t "sweep-findings: severity is taxonomy://FINDING_SEVERITY"
  has context/sweep-findings.md 'Severity is `taxonomy://FINDING_SEVERITY`'
  expect_exit 0
