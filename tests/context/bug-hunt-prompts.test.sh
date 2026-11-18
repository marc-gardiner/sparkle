#!/usr/bin/env bash
# Tests for the bug hunt's prompts: commands/bug-hunt.md, context/bug-hunt/ and
# agents/bug-hunt-agent.md.
#
# The wiring is prose, so these cases read it. What the lints already hold is not repeated:
# scripts/agent-registry-guard.sh (the `dispatch-letters` check) fails a dispatch whose description
# letters disagree with the agent's model and effort, scripts/reference-guard.sh fails a path or a
# section citation that does not resolve, and scripts/prompt-emphasis-lint.sh and
# scripts/history-ref-guard.sh hold the plain-prompt rules. These cases pin what only a reader of
# the contract can check: the command's frame, the agent's grant and return, the six steps, the
# record format scripts/bug-hunt-guard.sh reads, and the decisions that change the skill this was
# ported from. Each case is paired with a row in tests/mutants/bug-hunt-prompts.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CMD="$REPO_ROOT/commands/bug-hunt.md"
AGENT="$REPO_ROOT/agents/bug-hunt-agent.md"
FLOW="$REPO_ROOT/context/bug-hunt/flow.md"
TEMPLATE="$REPO_ROOT/context/bug-hunt/remediation-template.md"
CLASSES="$REPO_ROOT/context/bug-hunt/bug-classes.md"
GATING="$REPO_ROOT/context/bug-hunt/repro-gating.md"
TOOLING="$REPO_ROOT/context/bug-hunt/tooling.md"

# flat <file> -- the file with carriage returns off and line breaks turned into spaces, so a sentence
# wrapped across lines reads as one.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' '; }

# frontmatter <file> -- the lines between the first two --- lines.
frontmatter() { tr -d '\r' < "$1" | awk 'NR == 1 { next } /^---$/ { exit } { print }'; }

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up to,
# not including, the next line matching stop.
section() { tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'; }

# fsec <file> <start> <stop> -- a section, flattened like flat.
fsec() { section "$@" | tr '
' ' ' | tr -s ' '; }

FIX_REQUEST='/sparkle:build "Fix the bugs in <document path>: put its decision items in one design task first, name each bug'"'"'s test in repro:, and follow its fix order"'

# --- the command's frame ------------------------------------------------------------------------

t "the command's frontmatter is the contract's: description, argument-hint, person-only, no model or effort"
  OUTPUT=$(frontmatter "$CMD")
  expect_out 'description: Hunt the whole repo for bugs and prove each with a failing test. Writes the fix plan, never the fix'
  expect_out 'argument-hint: [ceiling] [scope] [--plan]'
  expect_out 'disable-model-invocation: true'
  expect_no_out 'model:'
  expect_no_out 'effort:'

t "the frontmatter keeps the contract's order: description, argument-hint, disable-model-invocation"
  OUTPUT=$(frontmatter "$CMD" | cut -d: -f1 | tr '\n' ' ')
  expect_out 'description argument-hint disable-model-invocation '

t "the description has no backtick and no pipe: the command tables are Markdown"
  OUTPUT=$(frontmatter "$CMD" | grep '^description:')
  expect_no_out '`'
  expect_no_out '|'

t "the body starts with the preflight line, and says which steps do not apply"
  OUTPUT=$(tr -d '\r' < "$CMD" | grep -a 'Run the preflight per')
  # shellcheck disable=SC2016  # the literal backticks the prose carries
  expect_out '**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.**'
  OUTPUT=$(fsec "$CMD" '^## Entry' '^## Usage' | tr '\n' ' ')
  expect_out 'reads the repo and not Sparkle'"'"'s state'
  expect_out 'the version check'
  expect_out 'the phase gate'

t "the command has exactly one Flags line, --plan and --no-mutation"
  n=$(tr -d '\r' < "$CMD" | grep -ac '^Flags: ')
  if [ "$n" = 1 ]; then _ok; else _no "commands/bug-hunt.md has $n Flags lines"; fi
  OUTPUT=$(tr -d '\r' < "$CMD" | grep -a '^Flags: ')
  expect_out 'Flags: --plan, --no-mutation'
  expect_no_out '--bogus'

t "every flag the hint shows is on the Flags line"
  line=$(tr -d '\r' < "$CMD" | grep -a '^Flags: ')
  for flag in $(frontmatter "$CMD" | grep '^argument-hint:' | grep -o -- '--[a-z][a-z-]*'); do
    case "$line" in *"$flag"*) _ok ;; *) _no "$flag is in the hint but not on the Flags line" ;; esac
  done

t "the command has a Usage block with an example, and reads the flow"
  OUTPUT=$(section "$CMD" '^## Usage' '^## Flow')
  expect_out '/sparkle:bug-hunt'
  expect_out '```'
  OUTPUT=$(flat "$CMD")
  # shellcheck disable=SC2016
  expect_out 'Read `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/flow.md` and follow it from Charter to Hand off'

t "the command is recommended on Sonnet in one line, and does not pin a model"
  OUTPUT=$(flat "$CMD")
  expect_out 'Sparkle: /sparkle:bug-hunt is recommended on sonnet, and this session is on <family>.'

t "the command's arguments: a ceiling that is not a quota, a scope, --plan writes nothing, --no-mutation records why"
  OUTPUT=$(flat "$CMD")
  expect_out 'It is a ceiling on effort, not a quota'
  expect_out '`--plan`: stop after the charter and the area measure. It runs no mutation, dispatches nothing and writes nothing.'
  expect_out 'The record says `not run: --no-mutation`.'

# --- the agent ----------------------------------------------------------------------------------

t "the agent's frontmatter is the contract's: name, Opus at high effort, and the grant of a hunter"
  OUTPUT=$(frontmatter "$AGENT")
  expect_out 'name: bug-hunt-agent'
  expect_out 'model: opus'
  expect_out 'effort: high'
  expect_out 'tools: Read, Write, Edit, Glob, Grep, Bash'
  expect_out 'description: Hunts one area of a repository for bugs for /sparkle:bug-hunt — reads for the missing check and writes a gated failing test for each bug it can prove, in test files only. Dispatched by /sparkle:bug-hunt — not for general use.'

t "the agent is not told to read its own file, and runs only on the model it was defined for"
  OUTPUT=$(flat "$AGENT")
  expect_out 'This file IS your system prompt'
  expect_out 'Do not read this file from disk'
  expect_out 'If the dispatch says you run on a model other than Opus, stop and say so.'

t "the agent writes test files and nothing else, and never fixes"
  OUTPUT=$(flat "$AGENT")
  expect_out 'You never change production code'
  expect_out 'Test files under the project'"'"'s test folders, named with your area slug so two hunters never meet in one file, and nothing else.'
  expect_out '**Test files only.**'

t "the agent returns the area line, finding blocks with Status: candidate, and known-not-bug lines"
  OUTPUT=$(fsec "$AGENT" '^## Return Contract' '^## Hard Rules')
  expect_out 'AREA SWEPT: <area>'
  expect_out 'AREA NOT SWEPT: <area> — <why>'
  expect_out 'FINDING: BUG-<n>'
  expect_out 'Status: candidate'
  expect_out 'KNOWN NOT BUG: <what> — <why>'
  expect_out 'Severity: Blocker | Major | Minor'
  expect_out 'You write no `Gate on` or `Gate off` line.'
  expect_no_out 'INFO |'

t "the agent's repro line means it saw the test fail; a test it did not prove carries a suggested test"
  OUTPUT=$(flat "$AGENT")
  expect_out '(only when you saw it fail for the stated reason)'
  expect_out '(only when you wrote no test)'
  expect_out '**A repro line means you watched it fail for the stated reason.**'

t "kept from the skill: the missing check, the tells, one instance means a search for the rest"
  OUTPUT=$(flat "$AGENT")
  expect_out '**Read for the missing check, not the present bug.**'
  expect_out '**Follow the tells**'
  expect_out '**One instance is a prompt to sweep for the rest.**'
  expect_out 'search the whole repo for the same shape'

t "kept from the skill: assert the invariant and name one other correct fix"
  OUTPUT=$(flat "$AGENT")
  expect_out 'Assert the invariant, not one fix'"'"'s artefact.'
  expect_out 'Name one different, equally correct fix'

t "kept from the skill: a decision item carries its measured number, a ratchet rides beside the fix, known-not-bugs are returned"
  OUTPUT=$(flat "$AGENT")
  expect_out 'put the number after `| Measured:`'
  expect_out 'Ratchet: <the rule that would keep this class out> (optional)'
  expect_out '**Say what you rejected.**'

t "kept from the skill: the ceiling is not a quota, and a padded list is a failure"
  OUTPUT=$(flat "$AGENT")
  expect_out 'It is an effort ceiling, never a quota'
  expect_out 'A padded list is a failure of the hunt.'

t "the agent builds a credential-shaped input at run time, since the secrets hook blocks a literal"
  OUTPUT=$(flat "$AGENT")
  expect_out 'builds it at run time from parts. A literal one blocks the commit.'

# --- the flow: six steps, in order --------------------------------------------------------------

t "the flow has the six steps in order"
  OUTPUT=$(grep -E '^## (Charter|Aim|Hunt|Prove|Check|Hand off)$' "$FLOW" | tr '\n' ' ')
  expect_out '## Charter ## Aim ## Hunt ## Prove ## Check ## Hand off '

t "the flow names each branch, worktree and the gate variable as the contract does"
  OUTPUT=$(flat "$FLOW")
  expect_out '`sparkle/bug-hunt-<date>`, `<worktree_root>/sparkle-bug-hunt-<date>`'
  expect_out '`sparkle/bug-hunt-<date>-<area-slug>`, `<worktree_root>/sparkle-bug-hunt-<date>-<area-slug>`'
  expect_out '`^[A-Z][A-Z0-9_]*_BUGHUNT$`'
  expect_out '`.sparkle/bug-hunt/bug-hunt-<date>.md`'
  expect_out 'the first of `docs/plans/`, `docs/plan/`, `plans/`, `notes/` that exists, else `docs/plans/`'

t "changed from the skill: an area is measured and fits when it is at most half the Opus budget"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Measure[.][*][*]' '^[*][*]Rank by blast radius')
  expect_out 'An area fits when its tokens are at most half the Opus context budget'
  expect_out 'mb_budget "$ROOT" opus 400000'
  expect_out 'scripts/scout-measure.sh'
  expect_out 'An area that does not fit is split by subfolder and measured again.'

t "the aim step reads hot files through scout-structure.sh only when the project has .sparkle/"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Hot files and mutation' '^Coverage, read sideways')
  expect_out 'scripts/scout-structure.sh --ref <metadata_branch>'
  expect_out 'With no `.sparkle/`, skip the call: there is no ledger.'

t "the aim step runs mutation on at most three areas, in a worktree of its own, and a skip is recorded"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Hot files and mutation' '^Coverage, read sideways')
  expect_out '**Mutation, on at most three areas**'
  expect_out 'scripts/mutation-sweep.sh --module <area>'
  expect_out 'sweep: module <area> (named with --module)'
  expect_out '`not run: <why>`'
  expect_out '`not run: --no-mutation`'
  expect_out 'A skip is never silent.'
  expect_out 'git worktree add --detach'

t "--plan stops after the measure: nothing ran, nothing written"
  OUTPUT=$(flat "$FLOW")
  expect_out 'With `--plan`, print the ceiling, the scope, whether the proof can be recorded'
  expect_out 'Nothing ran, nothing was written.'

t "the charter settles the ceiling, the harness, the rules and the last hunt, and stops with no default branch"
  OUTPUT=$(fsec "$FLOW" '^## Charter' '^## Aim')
  expect_out 'It is a ceiling on effort,'
  expect_out '`CEILING: none`'
  expect_out 'Check, do not assume.'
  expect_out 'hooks/test-run-record.sh'
  expect_out 'A runner it does not record leaves every finding code-read'
  expect_out 'Its `NOT SWEPT:` lines say where to'
  expect_out 'Its `KNOWN NOT BUG:` lines are never filed again.'
  OUTPUT=$(flat "$FLOW")
  expect_out 'origin/HEAD is not set. [NO DEFAULT BRANCH] Fix: run git remote set-head origin --auto'

t "the aim step ranks by blast radius over the eight surfaces of the skill"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Rank by blast radius' '^With `--plan`')
  expect_out 'Money and inventory'
  expect_out 'Deletion, anonymization and cascades'
  expect_out 'Isolation and authorization'
  expect_out 'Concurrency, idempotency and retries'
  expect_out 'Time: time zones'
  expect_out 'State machines'
  expect_out 'The wire contract'
  expect_out 'Batch and background jobs'
  expect_out 'The reasons become the `NOT SWEPT:`'

t "every worktree is made without tracking, and a fresh one gets the project's dependencies installed"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Set up[.][*][*]' '^[*][*]Dispatch[.][*][*]')
  expect_out 'git worktree add --no-track -b'
  expect_out 'A fresh worktree has no installed dependencies.'
  OUTPUT=$(fsec "$FLOW" '^[*][*]Dispatch[.][*][*]' '^[*][*]Collect[.][*][*]')
  expect_out 'git worktree add --no-track -b sparkle/bug-hunt-<date>-<area-slug>'
  expect_out 'INSTALL: <the project'"'"'s install command>'
  OUTPUT=$(flat "$AGENT")
  expect_out '**INSTALL**: the command that installs the project'"'"'s dependencies. Run it in your worktree first'

t "the hunt dispatches one hunter per area, three at once, in one message, with no model literal"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Dispatch[.][*][*]' '^[*][*]Collect[.][*][*]')
  expect_out 'three at once, in ONE assistant message'
  expect_out 'subagent_type: "sparkle:bug-hunt-agent"'
  expect_out 'description: "OH · Bug hunt <area-slug>"'
  expect_out 'WORKTREE (write ALL files here, absolute paths only)'
  expect_out 'No `model:` goes in a dispatch'
  expect_no_out '- model:'

t "the session writes the gate file before the hunters start, so no two hunters write it"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Set up[.][*][*]' '^[*][*]Dispatch[.][*][*]')
  expect_out 'write the gate file'
  expect_out 'so the gate file is already in each and no two hunters write it'

t "the hunt commits only test files, judged by the guard's own rule"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Collect[.][*][*]' '^[*][*]Follow up on a shape')
  expect_out 'is_test <path>'
  expect_out 'A changed production or config file is not committed and is not part of any proof'

t "changed from the skill: a decision item is batched and measured by the hunt, never deferred as an audit"
  OUTPUT=$(fsec "$FLOW" '^[*][*]Triage[.][*][*]' '^## Prove')
  expect_out 'batch'
  expect_out 'If the number is not in the finding, measure it now'
  expect_out 'hands the most expensive'

# --- the flow: prove, check, hand off -----------------------------------------------------------

t "changed from the skill: the session proves, with a gate-on and a gate-off run the hook records"
  OUTPUT=$(fsec "$FLOW" '^## Prove' '^## Check')
  expect_out 'The session proves the tests, never a hunter.'
  expect_out 'cd <hunt worktree> && <GATE>=1 <runner and filter>'
  expect_out 'cd <hunt worktree> && <runner, full suite>'
  expect_out 'no `;`, no `|`, no `||`; `&&` is allowed'
  expect_out 'under 300'
  expect_out 'hooks/test-run-record.sh'
  expect_out '<git common dir>/sparkle-test-runs.log'
  expect_out 'bug-hunt-<date>'
  expect_out '`PROOF COMMIT` is `git rev-parse HEAD`'

t "a runner the hook does not record makes every finding code-read, and a verified finding is a failing-for-the-stated-reason run"
  OUTPUT=$(fsec "$FLOW" '^## Prove' '^## Check')
  expect_out 'Every candidate becomes'
  expect_out 'code-read'
  expect_out 'A candidate whose test failed for the stated reason is `verified`'
  expect_out 'Never move a'
  expect_out 'code-read finding into the verified list.'

t "a test that passed with the gate on is dropped as a known-not-bug, and a red suite stops the proof"
  OUTPUT=$(fsec "$FLOW" '^## Prove' '^## Check')
  expect_out 'A test that passed means the behaviour is correct'
  expect_out 'red before the hunt'

t "the guard is run by the session, takes --root and --base, and has no override"
  OUTPUT=$(fsec "$FLOW" '^## Check' '^## Hand off')
  expect_out 'scripts/bug-hunt-guard.sh --root <hunt worktree> --base origin/<pr_target> <the document>'
  expect_out 'The session runs it, never a hunter.'
  expect_out 'override flag'
  expect_out 'A hunt whose guard'
  expect_out 'does not exit 0 is not done'

t "the guard's limits are stated in the hand-off, not hidden"
  OUTPUT=$(fsec "$FLOW" '^## Check' '^## Hand off')
  expect_out 'The guard cannot prove that the right files were read'

t "the hand-off opens one PR with the contract's title, label and body, and prints the fix request"
  OUTPUT=$(flat "$FLOW")
  expect_out 'title `test: bug hunt <date> (<v> verified, <r> code-read)`'
  expect_out 'gh label create "sparkle:bug-hunt" --color b60205 --description "Sparkle: whole-repo bug hunt"'
  expect_out '§ The PR body'
  expect_out 'scripts/pr-body-guard.sh <body file>'
  expect_out 'Merge the hunt PR first: the fix task is cut from the PR target, and the document is on the hunt branch until then.'
  expect_out "$FIX_REQUEST"

t "the fix request is the same line in the command's flow, and in the document's skeleton"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out "$FIX_REQUEST"

t "the command never deletes a worktree, and says where it left them"
  OUTPUT=$(flat "$FLOW")
  expect_out 'The command never deletes a worktree.'
  expect_out 'the worktrees left behind'

# --- the record format scripts/bug-hunt-guard.sh reads ------------------------------------------

t "the document's header keys are the contract's, in the contract's words"
  OUTPUT=$(fsec "$TEMPLATE" '^Header keys' '^Repeated keys')
  for k in 'HUNT: <date>' 'GATE: <PROJECT>_BUGHUNT' 'CEILING: <n> | none' 'SCOPE: <text>' \
           'PROOF COMMIT: <full 40-character sha>' 'AREAS CHARTERED: <area>; <area>; ...' \
           'AREAS SWEPT: <area>; <area>; ...' \
           'COUNTS: verified=<v> code-read=<r> blocker=<a> major=<b> minor=<c> decisions=<d>'; do
    expect_out "$k"
  done

t "the document's repeated keys and the finding block's keys are the contract's"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out 'NOT SWEPT: <area> — <why>'
  expect_out 'KNOWN NOT BUG: <what> — <why>'
  for k in 'FINDING: BUG-<n>' 'Title: <one line stating the wrong behaviour>' 'Severity: Blocker | Major | Minor' \
           'Status: verified | code-read' 'Area: <area>' 'Where: <file> — <symbol>' \
           'Failure: <concrete inputs, then the wrong outcome>' 'Repro: <test file> — <test name>' \
           'Gate on: fail (<the runner'"'"'s own failure line>)' 'Gate off: pass' 'Suggested test: <what to write>' \
           'Fix: <specific enough to implement>' 'Ratchet: <the rule that would keep this class out>' \
           'Decision: <the question> | Measured: <the number and what it counts>'; do
    expect_out "$k"
  done

t "changed from the skill: the document has no INFO severity, and an INFO item is a known-not-bug line"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out 'There is no INFO anywhere: an INFO item is a `KNOWN NOT BUG:` line.'
  expect_no_out 'Severity: CRITICAL'
  expect_no_out 'Severity: INFO'
  OUTPUT=$(fsec "$CLASSES" '^## Severity by impact' '^zzzz')
  expect_out 'There is no INFO'
  expect_no_out '**CRITICAL**'
  expect_no_out '**HIGH**'
  expect_no_out '**INFO**'

t "the document keeps a code-read finding apart: no repro and no gate lines, a decision carries a number"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out 'A code-read block carries no `Repro`, `Gate on` or `Gate off` line.'
  expect_out 'A `Decision:` line carries a measured number'
  expect_out 'No free-text line starts with one of the keys below.'

t "the document carries the rulings first, the fix order, and the counts that make a count honest"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out '## The format the guard reads'
  expect_out '## The skeleton'
  expect_out '## Quality bar for each field'
  expect_out '## Rulings needed first'
  expect_out '## Fix order'
  expect_out '## Held back by the ceiling'
  expect_out '**The count.**'

t "the document is committed after the proof commit, and names where it is saved"
  OUTPUT=$(flat "$TEMPLATE")
  expect_out 'It is committed on the hunt branch after the proof commit.'
  expect_out '`.sparkle/bug-hunt/bug-hunt-<date>.md`'

# --- the four references, ported -----------------------------------------------------------------

t "the four references are in place, and the flow and command load them"
  for f in bug-classes repro-gating tooling remediation-template; do
    if [ -f "$REPO_ROOT/context/bug-hunt/$f.md" ]; then _ok; else _no "context/bug-hunt/$f.md is missing"; fi
    OUTPUT=$(flat "$CMD" ; flat "$FLOW")
    expect_out "context/bug-hunt/$f.md"
  done

t "the defect classes keep the skill's twelve classes by name, with no number in front"
  OUTPUT=$(grep -E '^## ' "$CLASSES" | tr '\n' '|')
  for c in 'Money conservation' 'Clock, calendar, and time zone' 'Numeric limits and type width' \
           'Idempotency, retries, and replay' 'Status-set drift' 'Deletion, anonymization, and cascade gaps' \
           'Silently dropped input' 'Lookup and matching semantics' 'Contract fidelity' 'Concurrency' \
           'Arbitrary member of a set' 'Dead and divergent helpers' 'The tells, collected'; do
    expect_out "## $c|"
  done
  expect_no_out '## 1.'

t "repro-gating keeps the invariant rule, the alternative-fix check and the gate, with a link for each framework it names"
  OUTPUT=$(flat "$GATING")
  expect_out '**Assert the invariant, not an artefact of one implementation.**'
  expect_out '**The check, before you move on:**'
  expect_out 'https://xunit.net/docs/getting-started/v3/whats-new'
  expect_out 'https://docs.pytest.org/en/stable/how-to/skipping.html'
  expect_out 'https://jestjs.io/docs/api'
  expect_out 'https://vitest.dev/api/'
  expect_out 'Not tested by Sparkle.'
  expect_out 'A credential-shaped input is built at run time from parts'

t "tooling keeps the two tools of the hunt and the ratchet, and claims no licence it did not check"
  OUTPUT=$(flat "$TOOLING")
  expect_out 'scripts/mutation-sweep.sh --module <dir>'
  expect_out 'uncovered branch'
  expect_out '## The ratchet: turning a finding into a permanent rule'
  expect_out 'with the BUG id in the rule'"'"'s message'
  expect_no_out 'verified 2026-07-21'
  expect_no_out 'CodeQL'
  expect_no_out 'SonarAnalyzer'
  expect_no_out 'LGPL'

# --- plain prompts, and a port that stands alone -------------------------------------------------

t "the hunt's files name no path of the personal skill: everything they need is copied in"
  OUTPUT=$(cd "$REPO_ROOT" && grep -rn -E '\.claude/skills|~/\.claude|skills/bug-hunt|references/(bug-classes|repro-gating|tooling|remediation-template)' \
    commands/bug-hunt.md agents/bug-hunt-agent.md context/bug-hunt || true)
  expect_no_out ':'

t "the hunt's files carry no numbered phase, step or section, and no capitalised emphasis"
  OUTPUT=$(bash "$REPO_ROOT/scripts/history-ref-guard.sh" --repo "$REPO_ROOT" commands/bug-hunt.md agents/bug-hunt-agent.md context/bug-hunt)
  expect_out 'history-ref-guard: 0 reference(s)'
  OUTPUT=$(bash "$REPO_ROOT/scripts/prompt-emphasis-lint.sh" --repo "$REPO_ROOT" commands/bug-hunt.md agents/bug-hunt-agent.md context/bug-hunt)
  expect_out 'prompt-emphasis-lint: 0 finding(s)'
