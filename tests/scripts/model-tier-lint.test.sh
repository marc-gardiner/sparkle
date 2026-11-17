#!/usr/bin/env bash
# Tests for scripts/model-tier-lint.sh (ROADMAP.md Phase 34) -- an agent's tier is typed in
# several places, and this is what notices when they disagree.
#
# Fixtures are throwaway trees. The last case runs against the real repo, because "the plugin
# as shipped agrees with itself" is the property the lint exists to hold.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LINT="$REPO_ROOT/scripts/model-tier-lint.sh"
run_lint() { run_cmd bash "$LINT" "$@"; }

# mk_tree -- a consistent fixture: the map-reading TDD agent, table agents, one dispatch.
mk_tree() {
  local d
  d=$(mktemp -d "$TEST_TMP/tree.XXXXXX")
  mkdir -p "$d/agents" "$d/commands" "$d/context/steps"
  add_agent "$d" build-tdd-agent sonnet medium
  add_agent "$d" c4-code-agent haiku
  add_agent "$d" e2e-runner-agent sonnet
  printf '| Subagent | Model | Rationale |\n|---|---|---|\n| **c4-code** | **Haiku** | why |\n| **E2E Runner** | **Sonnet** | why |\n' \
    > "$d/context/model-selection-strategy.md"
  printf '| Scout says | `model` | `effort` |\n|---|---|---|\n| No signal fires | `sonnet` | `medium` |\n' \
    > "$d/context/model-map.md"
  printf -- '- subagent_type: "sparkle:c4-code-agent"\n- model: "haiku"\n' > "$d/commands/dispatch.md"
  printf '%s' "$d"
}

add_agent() {
  { printf -- '---\nname: %s\ndescription: x\nmodel: %s\n' "$2" "$3"
    printf 'effort: %s\n' "${4:-medium}"
    printf 'tools: Read\n---\n\n# A\n'; } > "$1/agents/$2.md"
}

t "a consistent tree passes and counts what it checked"
  T=$(mk_tree)
  run_lint "$T"
  expect_exit 0
  expect_out "PASS (2 table rows, 1 dispatch sites, 1 agent against the map)"

t "CRLF files read the same as LF ones"
  T=$(mk_tree)
  for f in "$T"/agents/*.md "$T"/context/*.md "$T"/commands/*.md; do
    sed -i 's/$/\r/' "$f"
  done
  run_lint "$T"
  expect_exit 0

t "usage: a flag exits 2 (no override)"
  T=$(mk_tree)
  run_lint --force "$T"
  expect_exit 2
  expect_out "no flags"

t "usage: two roots exit 2"
  T=$(mk_tree)
  run_lint "$T" "$T"
  expect_exit 2

t "usage: a tree with no strategy file exits 2"
  T=$(mk_tree)
  rm "$T/context/model-selection-strategy.md"
  run_lint "$T"
  expect_exit 2

t "a strategy table with no tier rows exits 2: an empty check must not pass"
  T=$(mk_tree)
  printf '# nothing here\n' > "$T/context/model-selection-strategy.md"
  run_lint "$T"
  expect_exit 2
  expect_out "no tier rows"

t "a map with no starting row exits 2"
  T=$(mk_tree)
  printf '# nothing here\n' > "$T/context/model-map.md"
  run_lint "$T"
  expect_exit 2
  expect_out "No signal fires"

t "table-row: a table row that disagrees with frontmatter fails and names both"
  T=$(mk_tree)
  add_agent "$T" c4-code-agent sonnet
  printf -- '- subagent_type: "sparkle:c4-code-agent"\n- model: "sonnet"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - table-row "
  expect_out "row 'c4-code' says haiku"

t "table-row: a row that names no agent fails, so a rename cannot drop out of the check"
  T=$(mk_tree)
  printf '| **Main Verification** | **Haiku** | why |\n' >> "$T/context/model-selection-strategy.md"
  run_lint "$T"
  expect_exit 1
  expect_out "names no agent"

t "dispatch-model: a dispatch literal that disagrees with frontmatter fails and names the file and line"
  T=$(mk_tree)
  printf -- 'text\n- subagent_type: "sparkle:c4-code-agent"\n- model: "opus"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "dispatch-model context/steps/s.md:3: dispatches c4-code-agent at opus"

t "dispatch-model: the literal is found on the same line as the agent"
  T=$(mk_tree)
  printf 'Use `subagent_type: "sparkle:c4-code-agent"`, `model: "sonnet"` here.\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - dispatch-model "

t "dispatch-model: a literal two lines below the agent is found"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:c4-code-agent"\n- run_in_background: false\n- model: "sonnet"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - dispatch-model "

t "dispatch-model: a literal further down belongs to no dispatch"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:c4-code-agent"\na\nb\nc\n- model: "sonnet"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 0

t "dispatch-model: a dispatch that types no model is fine"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:c4-code-agent"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 0

t "dispatch-model: the next dispatch's literal is not read as this one's"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:c4-code-agent"\n- subagent_type: "sparkle:e2e-runner-agent"\n- model: "sonnet"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 0

t "dispatch-model: an agent with no file is left to agent-registry-guard.sh dispatch-resolves"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:ghost-agent"\n- model: "opus"\n' > "$T/commands/dispatch.md"
  run_lint "$T"
  expect_exit 0

t "tdd-typed-model: a model literal at a TDD dispatch fails, even one that matches frontmatter"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:build-tdd-agent"\n- model: "sonnet"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - tdd-typed-model "

# The TDD agent's two checks once covered the Batch Test agent too, before it was folded into the TDD agent. An agent
# by that name now is an ordinary one: a literal at its dispatch is dispatch-model's to judge, not tdd-typed-model's.
t "tdd-typed-model: a literal at a non-TDD dispatch that matches frontmatter passes (those two checks are for the TDD agent only)"
  T=$(mk_tree)
  add_agent "$T" build-batch-test-agent sonnet medium
  printf -- '- subagent_type: "sparkle:build-batch-test-agent"\n- model: "sonnet"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 0
  expect_no_out "  - tdd-typed-model "

t "tdd-typed-model: a dispatch that reads the task's model passes"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:build-tdd-agent"\n- model: <the task'"'"'s model>\n- effort: <the task'"'"'s effort>\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 0

t "tdd-start-row: TDD frontmatter off the map's model fails"
  T=$(mk_tree)
  add_agent "$T" build-tdd-agent opus medium
  run_lint "$T"
  expect_exit 1
  expect_out "tdd-start-row build-tdd-agent"

t "tdd-start-row: TDD frontmatter off the map's effort fails"
  T=$(mk_tree)
  add_agent "$T" build-tdd-agent sonnet high
  run_lint "$T"
  expect_exit 1
  expect_out "tdd-start-row build-tdd-agent"

t "tdd-start-row: a non-TDD agent off the map passes (those two checks are for the TDD agent only)"
  T=$(mk_tree)
  add_agent "$T" build-batch-test-agent sonnet high
  run_lint "$T"
  expect_exit 0
  expect_no_out "  - tdd-start-row "

t "agent-effort: an agent with no effort fails and names the file"
  T=$(mk_tree)
  printf -- '---\nname: e2e-runner-agent\ndescription: x\nmodel: sonnet\ntools: Read\n---\n\n# A\n' > "$T/agents/e2e-runner-agent.md"
  run_lint "$T"
  expect_exit 1
  expect_out "agent-effort agents/e2e-runner-agent.md: no 'effort:'"

t "agent-effort: an effort outside low, medium and high fails"
  T=$(mk_tree)
  add_agent "$T" e2e-runner-agent sonnet xhigh
  run_lint "$T"
  expect_exit 1
  expect_out "agent-effort agents/e2e-runner-agent.md: effort 'xhigh'"

t "built-in-dispatch: a built-in type dispatched with no model or effort fails"
  T=$(mk_tree)
  printf -- 'Use `subagent_type: "Explore"` for each.\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "built-in-dispatch context/steps/s.md:1: dispatches built-in type Explore"

t "built-in-dispatch: a built-in type with a model but no effort fails"
  T=$(mk_tree)
  printf -- '- subagent_type: "Explore"\n- model: "sonnet"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - built-in-dispatch "

t "built-in-dispatch: a built-in type that names both, on the lines below it, passes"
  T=$(mk_tree)
  printf -- '- subagent_type: "Explore"\n- model: "sonnet"\n- effort: "medium"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 0

t "built-in-dispatch: the next dispatch's lines are not read as this one's"
  T=$(mk_tree)
  printf -- '- subagent_type: "Explore"\n- subagent_type: "sparkle:c4-code-agent"\n- model: "haiku"\n- effort: "medium"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - built-in-dispatch "

t "built-in-dispatch: a placeholder sparkle:<agent> type is not a built-in dispatch"
  T=$(mk_tree)
  printf -- '- subagent_type: "sparkle:<agent-name>"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 0

# add_cmd <tree> <name> [frontmatter lines] -- a command file; the table row is the caller's.
add_cmd() { printf -- '---\ndescription: x\n%s\n---\n\n# C\n' "${3:-}" > "$1/commands/$2.md"; }

t "command-model: ignite and c4 with effort and no model in frontmatter pass"
  T=$(mk_tree)
  add_cmd "$T" ignite 'effort: medium'
  add_cmd "$T" c4 'effort: medium'
  run_lint "$T"
  expect_exit 0

t "command-model: ignite with a model in frontmatter fails: a pin holds one turn"
  T=$(mk_tree)
  printf '| `/sparkle:ignite` | **Sonnet** | why |
' >> "$T/context/model-selection-strategy.md"
  add_cmd "$T" ignite 'model: sonnet
effort: medium'
  run_lint "$T"
  expect_exit 1
  expect_out "command-model commands/ignite.md: model 'sonnet' in frontmatter"

t "command-model: any other command with a model in frontmatter fails too"
  T=$(mk_tree)
  add_cmd "$T" spec 'model: opus'
  run_lint "$T"
  expect_exit 1
  expect_out "command-model commands/spec.md: model 'opus' in frontmatter"

t "command-model: c4 with no effort in frontmatter fails"
  T=$(mk_tree)
  add_cmd "$T" c4 'description: y'
  run_lint "$T"
  expect_exit 1
  expect_out "command-model commands/c4.md: no 'effort:'"

t "every disagreement is reported in one run"
  T=$(mk_tree)
  add_agent "$T" build-tdd-agent opus medium
  printf '| **Ghost** | **Haiku** | why |\n' >> "$T/context/model-selection-strategy.md"
  printf -- '- subagent_type: "sparkle:e2e-runner-agent"\n- model: "haiku"\n' > "$T/context/steps/s.md"
  run_lint "$T"
  expect_exit 1
  expect_out "  - table-row "
  expect_out "  - dispatch-model "
  expect_out "  - tdd-start-row "

t "the plugin as shipped agrees with itself"
  run_lint
  expect_exit 0
