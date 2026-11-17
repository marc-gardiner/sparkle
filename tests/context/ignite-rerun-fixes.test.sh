#!/usr/bin/env bash
# Tests for four fixes to /sparkle:ignite that came out of the second Story Complete rerun:
#   - CLAUDE.md's Sparkle block goes in before its blob id is recorded in the profile;
#   - a quality target a doc states gets a question for the piece its dimension needs, and
#     every answer's label says the mode it writes;
#   - the places where docs disagree with the code are kept in .sparkle/roadmap/doc-drift.md;
#   - the CI workflow is not offered when the project's own CI already runs every command.
#
# The flow is prose, so most cases read it for the lines each behaviour rests on. The last block
# runs the real scripts/ci-parity.sh, to prove the one fact the CI skip leans on: given a single
# command as the only one the verifier ran, its `ci:` line shows N less than M exactly when some
# workflow runs that command.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BROWN="$REPO_ROOT/context/ignite/brownfield-exploration.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
REFRESH="$REPO_ROOT/context/ignite/refresh.md"
QT="$REPO_ROOT/context/ignite/quality-topology.md"
PARITY="$REPO_ROOT/scripts/ci-parity.sh"

STATUS=0

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up to,
# not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# line_of <text> <fixed-text> -- the number of the first line of the text holding the fixed text.
line_of() { printf '%s\n' "$1" | grep -nF -- "$2" | head -1 | cut -d: -f1; }

# ---------------------------------------------------------------------------
# CLAUDE.md before blob ids
# ---------------------------------------------------------------------------

t "Write profile.md applies the Sparkle block before any Checked cell is written, when CLAUDE.md is a source"
  OUTPUT=$(section "$BROWN" '^#### Write' '^zzzz-never')
  expect_out '**`CLAUDE.md` first, when it is a source.**'
  expect_out 'apply the block now (`context/ignite/ignite-flow.md § Apply the Sparkle block`), before any Checked'
  expect_out '`git hash-object CLAUDE.md`'
  rule=$(line_of "$OUTPUT" '`CLAUDE.md` first, when it is a source')
  tbl=$(line_of "$OUTPUT" '| Question | Section text | State and Sources row |')
  [ -n "$rule" ] && [ -n "$tbl" ] && [ "$rule" -lt "$tbl" ] && _ok || _no "the CLAUDE.md rule must come before the table that records blob ids ($rule, $tbl)"

t "the probe's DOCS blob is not used for CLAUDE.md, which it read before the block"
  expect_out 'not from the probe'"'"'s `DOCS ===` line, which'
  expect_out '(`CLAUDE.md` excepted, above)'

t "the pre-commit STALE line for CLAUDE.md is named as expected, in the profile write and at the commit"
  expect_out '(the `CLAUDE.md` line above excepted)'
  OUTPUT=$(section "$FLOW" '^### Commit Init Writes' '^### Final Summary')
  expect_out 'The exception is `CLAUDE.md`'

t "the CLAUDE.md setup step says the brownfield step already ran it, and refresh follows the same order"
  OUTPUT=$(section "$FLOW" '^### CLAUDE.md Setup' '^#### Verify CLAUDE.md')
  expect_out 'the brownfield step has already run it, before it recorded that source'"'"'s blob'
  OUTPUT=$(section "$REFRESH" '^#### Apply the changes' '^#### Go on')
  expect_out 'the Sparkle block is applied first, then the blob is `git hash-object CLAUDE.md`'

# ---------------------------------------------------------------------------
# A stated target asks for what it needs; labels name the mode
# ---------------------------------------------------------------------------

t "a stated target whose dimension needs something first gets a question, before its entry is written"
  OUTPUT=$(section "$QT" '^## Build the proposal' '^## Ask, then write')
  expect_out '**First, ask for what each one needs.**'
  expect_out '`<id> — needs <X> first` lines'
  expect_out '- `Give it now`: the human types it'
  expect_out '- `Point me at it`: a path in the repository that holds it'
  expect_out '- `Skip`: the dimension stays off, and the tracked-gaps step tracks it'
  expect_out '`--have <id>`'
  ask=$(line_of "$OUTPUT" 'First, ask for what each one needs')
  mode=$(line_of "$OUTPUT" '- `mode`: the mode the human chose in `§ Ask, then write`')
  [ -n "$ask" ] && [ -n "$mode" ] && [ "$ask" -lt "$mode" ] && _ok || _no "the question must come before the entry's mode is set ($ask, $mode)"

t "with nobody to ask, every needs-first question is skipped, and a target needing nothing is not asked about"
  expect_out 'Nobody to ask (a non-interactive run): skip every one.'
  expect_out 'needs nothing and is asked about nowhere'

t "every answer's label says the mode it writes, and a file of off entries is never offered as advise"
  OUTPUT=$(section "$QT" '^## Ask, then write' '^## Offer the API design ruleset')
  expect_out "**Each answer's label says the mode it writes**"
  expect_out 'human never reads `advise` and gets `off`'
  expect_out 'do not offer `advise` or `enforce`'
  expect_out 'off — record the targets as notes, check nothing (recommended)'

# ---------------------------------------------------------------------------
# Doc drift is kept
# ---------------------------------------------------------------------------

t "Doc mismatches write one proposed item, doc-drift.md, only when there is a mismatch, in the gaps item's shape"
  OUTPUT=$(section "$BROWN" '^#### Doc mismatches become' '^#### Write')
  expect_out '`.sparkle/roadmap/doc-drift.md`'
  expect_out 'It is written only when there is at least one mismatch'
  expect_out 'status: proposed'
  expect_out 'no `tasks:` graph'
  expect_out '- `<doc path>` § <section> — says <what the doc says>; the code shows <what the code shows>'
  expect_out '`dismissed: <reason>` under it'
  expect_out 'the file goes'

t "the init report and the explorers step say the mismatches are kept, not only listed in the PR"
  OUTPUT=$(tr -d '\r' < "$BROWN")
  expect_out 'and keeps them in `.sparkle/roadmap/doc-drift.md` (`§ Doc mismatches become one tracked item`), so they outlive the PR'
  expect_out 'they go in the PR as Found beats, and into .sparkle/roadmap/doc-drift.md'

t "Write profile.md writes the doc-drift file with the gaps file and commits it with the profile"
  OUTPUT=$(section "$BROWN" '^#### Write' '^zzzz-never')
  expect_out 'and the doc-drift file with it'
  expect_out 'The profile, the gaps file and the doc-drift file join the init commit'

t "the init PR body points at doc-drift.md, and the flow lists it in both summaries"
  OUTPUT=$(section "$FLOW" '^### Commit Init Writes' '^### Final Summary')
  expect_out 'add a `📌 **Deferred**` beat naming `.sparkle/roadmap/doc-drift.md`'
  expect_out 'the `🔍 **Found**` beats above stay'
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out '- .sparkle/roadmap/doc-drift.md  (only when a doc disagrees with the code)'
  expect_out '    - roadmap/doc-drift.md   - Docs that disagree with the code, one bullet each [only when there are any]'

t "refresh keeps doc-drift.md in step with what an explorer that ran reported"
  OUTPUT=$(section "$REFRESH" '^#### Apply the changes' '^#### Go on')
  expect_out 'update `.sparkle/roadmap/doc-drift.md`'

# ---------------------------------------------------------------------------
# No CI offer that only duplicates
# ---------------------------------------------------------------------------

t "the CI offer is skipped when the project's CI already runs every command, with one line in the summary"
  OUTPUT=$(section "$QT" '^[*][*]d2[.]' '^[*][*]e[.] Ask')
  expect_out 'do not offer it'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/ci-parity.sh --ran "<one command>"'
  expect_out 'when `<N>` is less than `<M>`'
  expect_out '`CI workflow: not offered — your CI already runs <the commands>; it would add only the sparkle-verdict job.`'
  expect_out 'write nothing and ask nothing'
  expect_out 'keeps the offer'
  expect_out 'go on to e as usual'

t "the skip is decided before the question is asked, and the final summary has a line for it"
  OUTPUT=$(section "$QT" '^## Offer the CI workflow' '^## Show the first picture')
  skip=$(line_of "$OUTPUT" '**d2. When the project')
  ask=$(line_of "$OUTPUT" '**e. Ask.**')
  [ -n "$skip" ] && [ -n "$ask" ] && [ "$skip" -lt "$ask" ] && _ok || _no "d2 must come before e ($skip, $ask)"
  OUTPUT=$(section "$FLOW" '^### Final Summary and Next Steps' '^#### ')
  expect_out 'not offered — your CI already runs <commands>'

# What the skip leans on, against the real script: one command as the only `--ran` gives N < M
# when a workflow runs it, and N = M when none does; no workflow at all reads `ci: n/a`.
proj=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
mkdir -p "$proj/.github/workflows"
printf '%s\n' 'jobs:' '  t:' '    runs-on: ubuntu-latest' '    steps:' '      - run: pytest -q' '      - run: ruff check .' > "$proj/.github/workflows/ci.yml"

t "ci-parity with one command as the only one run: found in CI is N < M"
  OUTPUT=$(cd "$proj" && bash "$PARITY" --ran "pytest -q" 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'ci: 1 of 2 workflow command(s) not run by the verifier'

t "ci-parity with one command CI does not run is N = M"
  OUTPUT=$(cd "$proj" && bash "$PARITY" --ran "npm test" 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'ci: 2 of 2 workflow command(s) not run by the verifier'

t "ci-parity with no workflow directory reads n/a"
  empty=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  OUTPUT=$(cd "$empty" && bash "$PARITY" --ran "pytest -q" 2>&1); STATUS=$?
  expect_exit 0
  expect_out 'ci: n/a'
