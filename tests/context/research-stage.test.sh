#!/usr/bin/env bash
# Tests for the research stage's agent roster (ROADMAP.md batch 4, T2a): three registered agents
# (lane, synthesis, challenge) plus the built-in Explore for the codebase lane, with the framing
# done by the /sparkle:spec session.
#
# The wiring is prose, so these cases read it. What the lints already hold is not repeated:
# scripts/agent-registry-guard.sh (A4) fails a dispatch whose description letters disagree with its
# model and effort lines, A5 fails one with no run_in_background pin, and scripts/model-tier-lint.sh
# (L5) fails an Explore dispatch with no model or effort. These cases pin the shape of this stage.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
STAGE="$REPO_ROOT/context/spec/research.md"
LANE="$REPO_ROOT/agents/research-lane-agent.md"
CHALLENGE="$REPO_ROOT/agents/research-challenge-agent.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up to,
# not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# frontmatter <file> -- the lines between the first two --- lines.
frontmatter() {
  tr -d '\r' < "$1" | awk 'NR == 1 { next } /^---$/ { exit } { print }'
}

t "the research agents are exactly the lane, the synthesis and the challenge agent"
  OUTPUT=$(cd "$REPO_ROOT/agents" && ls research-*.md | tr '\n' ' ')
  expect_out "research-challenge-agent.md research-lane-agent.md research-synthesis-agent.md "

t "no run-time file names an agent this stage folded away"
  OUTPUT=$(cd "$REPO_ROOT" && grep -rn -E 'research-(academic-research|adversarial-agent|codebase|deep-research-agent|docs|first-principles-review|framing-agent|oss-production|practitioner-discourse)' \
    commands context agents templates scripts hooks README.md CLAUDE.md || true)
  expect_no_out "research-"

t "framing is done by the session: no framing agent is dispatched"
  OUTPUT=$(section "$STAGE" '^## Step 2: Phase 0' '^## Step 3')
  expect_out "You frame the research yourself; no agent is dispatched."
  expect_no_out 'subagent_type'

t "the four web lanes are one agent, the lane named in the prompt"
  OUTPUT=$(section "$STAGE" '^\*\*The four web lanes\*\*' '^\*\*The codebase lane\*\*')
  expect_out 'subagent_type: "sparkle:research-lane-agent"'
  expect_out 'lane: <academic | oss-production | practitioner-discourse | docs>'
  expect_out 'run_in_background: false'

t "the lane agent has a section for each lane and for the deep probe, and no Bash"
  OUTPUT=$(grep -E '^## (Lane|Mode):' "$LANE" | tr '\n' ' ')
  expect_out "## Lane: academic ## Lane: oss-production ## Lane: practitioner-discourse ## Lane: docs ## Mode: deep-probe"
  OUTPUT=$(frontmatter "$LANE" | grep '^tools:')
  expect_no_out "Bash"

t "the deep probe raises effort to high in its dispatch; the agent's own effort stays medium"
  OUTPUT=$(section "$STAGE" '^5\. \*\*Dispatch\*\* one lane agent' '^6\. \*\*Degrade')
  expect_out 'subagent_type: "sparkle:research-lane-agent"'
  expect_out '- effort: high'
  expect_out 'lane: deep-probe'
  OUTPUT=$(frontmatter "$LANE")
  expect_out 'effort: medium'

t "the codebase lane runs on Explore at sonnet / medium, and the session writes its card"
  OUTPUT=$(section "$STAGE" '^\*\*The codebase lane\*\*' '^- \*\*Evidence grading')
  expect_out 'subagent_type: "Explore"'
  expect_out '- model: "sonnet"'
  expect_out '- effort: "medium"'
  expect_out 'run_in_background: false'
  expect_out 'Write what Explore returns, unchanged, to `.sparkle/research/<work_slug>-codebase-card.md`'

t "both challenge passes use the one challenge agent"
  OUTPUT=$(section "$STAGE" '^## Step 6: Phase 3' '^### Step 6.5')
  expect_out 'with `pass: adversarial` and its entry index'
  expect_out 'with `pass: first-principles` over the recommendation'
  OUTPUT=$(grep -c 'subagent_type: "sparkle:research-challenge-agent"' "$STAGE")
  expect_out "2"

t "the challenge agent carries both passes and stays on Opus at high effort"
  OUTPUT=$(grep -E '^## Pass:' "$CHALLENGE" | tr '\n' ' ')
  expect_out "## Pass: adversarial ## Pass: first-principles"
  OUTPUT=$(frontmatter "$CHALLENGE")
  expect_out 'model: opus'
  expect_out 'effort: high'
