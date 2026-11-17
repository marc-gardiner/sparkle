#!/usr/bin/env bash
# Tests for the wiring that hands the TDD and standards agents their agent rules (ROADMAP.md
# Phase 56, item 56b; docs/quality-programme-design.md § Agent rules pasted into the dispatch).
#
# The wiring is prose, so most cases read it. Every dispatch of build-tdd-agent and
# build-standards-agent pastes scripts/agent-rules-select.sh --inject's output, the way the
# standards dispatch pastes scripts/quality-lenses.sh --inject's; the block sits in the
# prompt's variable part; a selector refusal rebuilds the index once and then stops the step,
# never skips the block; and neither agent tells itself to open .sparkle/agent-rules/.
#
# The last case runs the real selector, to prove the block markers the agents' text names are
# the ones the script prints.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
S3="$REPO_ROOT/context/build-steps/tdd.md"
S7="$REPO_ROOT/context/build-steps/integration-verification.md"
S8A="$REPO_ROOT/context/build-steps/standards-check.md"
S8B="$REPO_ROOT/context/build-steps/adversarial-verification.md"
TQS="$REPO_ROOT/context/build-steps/spec-dropped.md"
ARL="$REPO_ROOT/context/agent-rules-loading.md"
TDD="$REPO_ROOT/agents/build-tdd-agent.md"
STD="$REPO_ROOT/agents/build-standards-agent.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches). Carriage
# returns are taken off, so a CRLF checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# flat <file> -- the file with line breaks turned into spaces, so a sentence wrapped across
# lines still reads as one.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' '; }

STATUS=0
RUN='bash ${CLAUDE_PLUGIN_ROOT}/scripts/agent-rules-select.sh --inject --task .sparkle/tasks/<slug>.md'
PASTE='## Agent Rules
[the whole output of agent-rules-select.sh --inject, pasted unedited'

# ---------------------------------------------------------------------------
# Every dispatch site of the two agents
# ---------------------------------------------------------------------------

t "every file that dispatches the TDD or standards agent names agent-rules-select.sh --inject"
  sites=$(cd "$REPO_ROOT" && grep -l -E 'subagent_type: "sparkle:build-(tdd|standards)-agent"' commands/*.md context/*.md context/*/*.md 2>/dev/null)
  bad=""
  for f in $sites; do grep -qF 'agent-rules-select.sh --inject' "$REPO_ROOT/$f" || bad="$bad $f"; done
  if [ -n "$sites" ] && [ -z "$bad" ]; then _ok
  else _no "dispatch sites [${sites//$'\n'/ }] without agent-rules-select.sh --inject:${bad:- (no site found)}"; fi

# ---------------------------------------------------------------------------
# Build's tests-first step: the TDD agent, and the section every re-entry points to
# ---------------------------------------------------------------------------

t "tests-first: the prompt has an Agent Rules section holding the selector's whole output"
  OUTPUT=$(tr -d '\r' < "$S3")
  expect_out "$PASTE"

t "tests-first: the Agent Rules section is in the variable suffix, after the variable marker"
  OUTPUT=$(section "$S3" '^# VARIABLE SUFFIX' '^```$')
  expect_out '## Agent Rules'

t "tests-first: the session runs the selector before every TDD dispatch, re-entries included"
  OUTPUT=$(section "$S3" '^[*][*]The Rules block' '^[*][*]The dispatch blocks')
  expect_out "$RUN"
  OUTPUT=$(printf '%s' "$OUTPUT" | tr '\n' ' ' | tr -s ' ')
  expect_out 'before every dispatch of the TDD agent: this step, and every fix-loop re-entry of the verifier, the standards check and the adversarial check'

t "tests-first: before code exists the files are Scout's, at a re-entry the phase's changed files"
  OUTPUT=$(section "$S3" '^[*][*]The Rules block' '^[*][*]The dispatch blocks' | tr '\n' ' ' | tr -s ' ')
  expect_out 'pass the `files` of the task'"'"'s entry in Scout'"'"'s graph'
  expect_out 'At a fix-loop re-entry, pass every file the phase has changed so far'

t "tests-first: the output is pasted whole, the empty block too"
  OUTPUT=$(section "$S3" '^[*][*]The Rules block' '^[*][*]The dispatch blocks' | tr '\n' ' ' | tr -s ' ')
  expect_out 'Paste its whole output into the prompt'"'"'s `## Agent Rules` section, unedited'
  expect_out '`=== RULES 0 ===` is pasted too'

t "tests-first: a refusal rebuilds the index once, then stops the step without dispatching"
  OUTPUT=$(section "$S3" '^[*][*]A refusal is not skipped' '^[*][*]The dispatch blocks' | tr '\n' ' ' | tr -s ' ')
  expect_out 'Exit 1: the index is missing or stale.'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle'
  expect_out 'then run the selector once more'
  expect_out 'Exit 1 again: **do not dispatch**; stop the step'
  expect_out 'Exit 2: the selection could not be made'
  expect_out 'Never send the dispatch without the block'

t "tests-first: the startup reads tell the agent not to open the rules itself"
  OUTPUT=$(section "$S3" '^## Startup reads' '^## Output contract' | tr '\n' ' ' | tr -s ' ')
  expect_out 'Your agent rules are in the Agent Rules block below; do NOT open `.sparkle/agent-rules/`'

# ---------------------------------------------------------------------------
# The fix-loop re-entries: the verifier, the standards check and the adversarial check
# ---------------------------------------------------------------------------

t "verifier: every TDD re-dispatch carries a fresh Rules block, refusal as in the tests-first step"
  OUTPUT=$(flat "$S7")
  expect_out 'Any fix-loop re-dispatch in this step (always the TDD Agent) passes the task'"'"'s `model` and `effort`, as the tests-first step does, carries a fresh Rules block (`scripts/agent-rules-select.sh --inject`'
  expect_out 'refusal handled as `tdd.md` § The Rules block says'

t "standards: the Blocker fix loop's TDD dispatch carries a fresh Rules block"
  OUTPUT=$(flat "$S8A")
  expect_out 'Spawn TDD Agent with fixes (at the task'"'"'s `model` and `effort`, and with a fresh Rules block, as the tests-first step)'

t "standards: the in-sprint upgrade's TDD dispatch carries a fresh Rules block"
  OUTPUT=$(flat "$S8A")
  expect_out 'spawn TDD Agent to apply them (at the task'"'"'s `model` and `effort`, and with a fresh Rules block, as the tests-first step)'

t "adversarial: the defect fix's TDD dispatch carries a fresh Rules block"
  OUTPUT=$(flat "$S8B")
  expect_out 'with a fresh Rules block (`scripts/agent-rules-select.sh --inject`, as the tests-first step)'

# ---------------------------------------------------------------------------
# Build's standards check: the standards agent
# ---------------------------------------------------------------------------

t "standards: the prompt has an Agent Rules section, after the Lenses section"
  OUTPUT=$(tr -d '\r' < "$S8A")
  # The session writes a fill line there, and hooks/dispatch-fill.sh puts the selector's whole
  # output in its place (docs/quality-programme-design.md § The lenses are pasted, "The hook fills the blocks").
  expect_out '## Agent Rules
[one `=== FILL RULES` line, which the hook replaces with agent-rules-select.sh --inject'"'"'s whole output'
  ln=$(printf '%s\n' "$OUTPUT" | grep -n '^## Lenses$' | head -1 | cut -d: -f1)
  rn=$(printf '%s\n' "$OUTPUT" | grep -n '^## Agent Rules$' | head -1 | cut -d: -f1)
  if [ -n "$ln" ] && [ -n "$rn" ] && [ "$rn" -gt "$ln" ]; then _ok
  else _no "expected ## Agent Rules after ## Lenses (lines: lenses=$ln, rules=$rn)"; fi

t "standards: the selector runs with the Lenses block's task file and files, from the fill line"
  OUTPUT=$(section "$S8A" '^[*][*]The Rules block' '^[*][*]The report check')
  expect_out "$RUN <changed-file-1>"
  expect_out '=== FILL RULES dir=[WORKTREE_PATH] task=.sparkle/tasks/<slug>.md <changed-file-1>'
  OUTPUT=$(printf '%s' "$OUTPUT" | tr '\n' ' ' | tr -s ' ')
  expect_out 'before every dispatch of this step, fix-loop re-runs included'
  expect_out 'with the same task file and files as the Lenses block'
  expect_out 'unedited, `=== RULES 0 ===` included'

t "standards: a refusal rebuilds the index once, then stops the step without dispatching"
  OUTPUT=$(section "$S8A" '^[*][*]The Rules block' '^[*][*]The report check' | tr '\n' ' ' | tr -s ' ')
  expect_out '**A refusal is not skipped.** Exit 1: the index is missing or stale'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle'
  expect_out 'Exit 1 again: **do not dispatch**; stop the step'
  expect_out 'Exit 2: the selection could not be made; stop'

t "standards: a report-check re-dispatch gets a fresh Rules block too"
  OUTPUT=$(flat "$S8A")
  expect_out '(the same prompt, a fresh Lenses block and Rules block)'

t "standards: the startup reads tell the agent not to open the rules itself"
  OUTPUT=$(section "$S8A" '^## Startup reads' '^.SYSTEM PATTERNS block here' | tr '\n' ' ' | tr -s ' ')
  expect_out 'Your agent rules are in the Agent Rules block below; do NOT open `.sparkle/agent-rules/`'

# ---------------------------------------------------------------------------
# A task that drops spec: context/build-steps/spec-dropped.md
# ---------------------------------------------------------------------------

t "spec-dropped page: every TDD and standards prompt carries the Rules block, refusal included"
  OUTPUT=$(section "$TQS" '^- [*][*]The Rules block' '^- [*][*]The standards report check' | tr '\n' ' ' | tr -s ' ')
  expect_out 'in every TDD and standards prompt: run `agent-rules-select.sh --inject` as `build-steps/tdd.md` § The Rules block says'
  # From the worktree, as the tests-first step and the standards check say and as commit-guard's rules-delivered check re-runs it: "the repo root"
  # could be the main checkout, whose rules can be older than the task branch's.
  expect_out 'says, from the task'"'"'s worktree (where commit-guard'"'"'s `rules-delivered` check runs it again'
  expect_no_out 'from the repo root'
  expect_out 'at the first TDD dispatch, the `files` of the task'"'"'s graph entry'
  expect_out 'a second refusal stops the step'
  expect_out 'the dispatch does not go out'

# ---------------------------------------------------------------------------
# The agents: they read the pasted block and open nothing
# ---------------------------------------------------------------------------

for a in "$TDD" "$STD"; do
  name="${a##*/}"
  t "$name: its rules come from the pasted block, and it does not open agent-rules/"
    OUTPUT=$(flat "$a")
    expect_out 'block is `scripts/agent-rules-select.sh --inject`'"'"'s output'
    expect_out '**Do not open `.sparkle/agent-rules/` or `.sparkle/agent-rules-index.md` yourself**'
    expect_out 'apply no rule the block does not carry'

  t "$name: no step of its own reads the index or loads rule files"
    OUTPUT=$(tr -d '\r' < "$a")
    expect_no_out 'Does .sparkle/agent-rules-index.md exist'
    expect_no_out 'Read the index file'
    expect_no_out 'Load matching rule files'
    expect_no_out '**Full loading instructions**'

  t "$name: a prompt with no Agent Rules block is reported, not worked around"
    OUTPUT=$(flat "$a")
    expect_out 'No `## Agent Rules` block at all: stop and report that'
done

t "build-standards-agent.md: what it does with a rule is unchanged"
  OUTPUT=$(tr -d '\r' < "$STD")
  expect_out '   - Flag violations of rule requirements as Blocker issues'
  expect_out '   - Higher priority rules override conflicting lower priority rules'

t "build-tdd-agent.md: what it does with a rule is unchanged"
  OUTPUT=$(tr -d '\r' < "$TDD")
  expect_out 'Apply rules while writing tests AND implementing:'
  expect_out '   - Rules are ADDITIVE except where they conflict; higher priority wins.'

# ---------------------------------------------------------------------------
# context/agent-rules-loading.md
# ---------------------------------------------------------------------------

t "agent-rules-loading.md: rules arrive pasted, and it names each dispatch that carries them"
  OUTPUT=$(flat "$ARL")
  expect_no_out 'Nothing calls it yet'
  expect_no_out 'REQUIRED FOR ALL SUBAGENTS'
  expect_out 'the agent opens no rule file itself'
  expect_out '| `build-tdd-agent`, the tests-first step | `build-steps/tdd.md § The Rules block` |'
  expect_out '| `build-tdd-agent`, every fix-loop re-entry (the verifier, the standards check, the adversarial check) |'
  expect_out '| `build-standards-agent`, the standards check and each re-run | `build-steps/standards-check.md § The Rules block` |'
  expect_out '| both, for a task that drops `spec` | `build-steps/spec-dropped.md` § Order and dispatch |'

t "agent-rules-loading.md: the heading the agents point to is still there"
  OUTPUT=$(tr -d '\r' < "$ARL")
  expect_out '### Apply Rules While Working'
  OUTPUT=$(tr -d '\r' < "$TDD"; tr -d '\r' < "$STD")
  expect_out 'agent-rules-loading.md` § Apply Rules While Working'

# ---------------------------------------------------------------------------
# The markers the agents read are the ones the selector prints
# ---------------------------------------------------------------------------

t "the real selector's --inject prints the markers the agents' text names"
  P=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  mkdir -p "$P/.sparkle/agent-rules" "$P/.sparkle/tasks"
  printf -- '---\nname: ts\npriority: medium\nglobs: ["*.ts"]\n---\n\n# ts\n\nUse four spaces.\n' > "$P/.sparkle/agent-rules/ts.md"
  printf -- '---\nslug: demo\n---\n\n# demo: greet\n\n## Task Description\n\nGreet.\n' > "$P/.sparkle/tasks/demo.md"
  bash "$REPO_ROOT/scripts/rules-index.sh" "$P/.sparkle" >/dev/null 2>&1
  OUTPUT=$(cd "$P" && bash "$REPO_ROOT/scripts/agent-rules-select.sh" --inject --task .sparkle/tasks/demo.md src/a.ts 2>&1 | tr -d '\r')
  expect_out '=== RULES 1 ==='
  expect_out '=== RULE ts.md sha256:'
  expect_out '=== END RULE ts.md ==='
  OUTPUT=$(flat "$STD")
  expect_out '`=== RULE <rule> sha256:<hash> ===` and `=== END RULE <rule> ===`'
  expect_out '`=== RULES <n> ===`'

t "CR-523: the tests-first step says a test file Scout did not list can make the rules-delivered check refuse, and the fix is a second TDD dispatch"
  OUTPUT=$(flat "$REPO_ROOT/context/build-steps/tdd.md")
  expect_out "test file that Scout's \`files\` did not list"
  expect_out "commit-guard's \`rules-delivered\` check may select a rule the tests-first dispatch did not carry"
  expect_out 'dispatch the TDD agent again with the selected rules'
  expect_out 'fails closed by design'
