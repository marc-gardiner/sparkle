#!/usr/bin/env bash
# Tests for Scout's structure report in the prompt files: context/scout.md asks
# scripts/scout-structure.sh for the report before the agent and for one task's lines after
# measuring, and shows the STRUCTURE block at approval; agents/scout-agent.md answers the report
# with a make-room task or a one-line reason. The rules are prose, so these cases read the files.
#
# The property under test beyond the wording: the block is a reading, never a gate. It adds no
# graph field and no gate rule, and a one-task graph the gate marks silent is still saved without
# a question. The script's own half of "no ledger, no change" is in
# tests/scripts/scout-structure.test.sh. Each case is paired with a row in
# tests/mutants/scout-structure.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "trace: Scout asks for the structure report from the metadata branch, after the scouting report"
  OUTPUT=$(flat "$REPO_ROOT/context/scout.md")
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-structure.sh --ref <metadata_branch> ```'
  expect_out 'On exit 2 carry on with no report, as above.'
  expect_out 'the discovery projection, the scouting report, then the structure report, last and unchanged, as the two scripts printed them.'

t "measure: Scout runs the script on each task's files and keeps its structure lines for the block"
  OUTPUT=$(flat "$REPO_ROOT/context/scout.md")
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-structure.sh --ref <metadata_branch> <file>...'
  expect_out 'Keep the `structure:` lines for the STRUCTURE block (`§ Approval`)'
  expect_out 'no graph field records it and the gate does not read it.'

t "approval: the STRUCTURE block is printed under the other marked blocks, copied, with no call when the agent made none"
  OUTPUT=$(flat "$REPO_ROOT/context/scout.md")
  expect_out 'STRUCTURE — files this plan changes that are already strained (a reading, not a gate)'
  expect_out '| task | file | reading | Scout'"'"'s call |'
  expect_out 'Copy the reading from the script'"'"'s `structure:` line; never type it.'
  expect_out 'reads `no call`.'
  expect_out 'With none, print nothing: ``` STRUCTURE'
  # The block sits after the VERIFY DROPPED block.
  v=$(grep -n '^VERIFY DROPPED' "$REPO_ROOT/context/scout.md" | head -1 | cut -d: -f1)
  s=$(grep -n '^STRUCTURE — ' "$REPO_ROOT/context/scout.md" | head -1 | cut -d: -f1)
  if [ -n "$v" ] && [ -n "$s" ] && [ "$s" -gt "$v" ]; then _ok; else _no "STRUCTURE block (line $s) is not after VERIFY DROPPED (line $v)"; fi

t "approval: the block never gates, and a silent graph is still saved without a question"
  OUTPUT=$(flat "$REPO_ROOT/context/scout.md")
  expect_out 'it never fails the graph, adds no graph field and asks no question of its own, so a graph the gate marks `approval silent` is still saved without one.'
  expect_out 'then `Quality steps dropped: none.`, the STRUCTURE block when there is one, and the line `Saved without a question: one task, every quality step kept.'

t "headless: the block goes after the marked blocks and before the unchanged DECISION_NEEDED line"
  OUTPUT=$(flat "$REPO_ROOT/context/scout.md")
  expect_out 'end the reply with the table, the marked blocks, then the STRUCTURE block when there is one, and a line that starts `DECISION_NEEDED: approve Scout graph`'

t "no graph field and no gate rule: the task fields and the graph gate know nothing of the structure report"
  OUTPUT=$(sed -n '/^## `taxonomy:\/\/SCOUT_TASK_FIELDS`/,/^## `taxonomy:\/\/[A-Z_]*`/p' "$REPO_ROOT/context/canonical-taxonomy.md" | grep -E '^  [a-z_]+ ' | awk '{ print $1 }')
  expect_no_out 'structure'
  OUTPUT=$(cat "$REPO_ROOT/scripts/scout-graph-check.sh")
  expect_no_out 'scout-structure'
  expect_no_out 'STRUCTURE'

t "agent: a strained file a task changes gets a make-room task in blocked_by, or one line why not"
  OUTPUT=$(flat "$REPO_ROOT/agents/scout-agent.md")
  expect_out '**When the prompt carries a STRUCTURE REPORT**'
  expect_out 'either cut a make-room `refactor` task ahead of it and list that task in the `blocked_by` of the task that changes the file, or decide in one line why not'
  expect_out 'your split still comes from tracing the request.'

t "agent: the call lines come after split and parallel, in the two shapes the approval copies"
  OUTPUT=$(flat "$REPO_ROOT/agents/scout-agent.md")
  expect_out 'after the `split:` and `parallel:` lines'
  expect_out 'structure: <file> | <task-slug> | make room first: <task-slug-of-the-make-room-task>'
  expect_out 'structure: <file> | <task-slug> | not split: <one-line reason>'
  expect_out 'Write these lines only for files the report names.'

t "the words the agent waits for are the words the script prints"
  if grep -q "^  printf 'STRUCTURE REPORT: files that close-outs" "$REPO_ROOT/scripts/scout-structure.sh"; then _ok
  else _no "scripts/scout-structure.sh no longer prints the STRUCTURE REPORT line the agent reads"; fi
  OUTPUT=$(flat "$REPO_ROOT/scripts/scout-structure.sh")
  expect_out 'cut a make-room task ahead of it, listed in blocked_by of the task that changes it, or say in one line why not.'
