#!/usr/bin/env bash
# Tests that /sparkle:ignite puts no script, probe or placeholder file into a project.
#
# The first real ignite run (Story Complete, PR #193) committed three session-logging scripts
# (1,165 lines nothing in that project runs), its own one-time probe, and eight empty .gitkeep
# files. The plugin already ships the one SessionEnd hook (hooks/hooks.json), so ignite copies
# nothing and writes no second hook; the probe runs from the plugin; each .sparkle/ folder is
# made by whatever first writes into it. Ignite is prose, so these cases read the prose.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
LOGGING="$REPO_ROOT/context/ignite/session-logging.md"
MANIFEST="$REPO_ROOT/context/sparkle-manifest.md"
DOCTOR="$REPO_ROOT/commands/doctor.md"
HOOKS="$REPO_ROOT/hooks/hooks.json"

STATUS=0

t "ignite-flow.md no longer writes the probe into the project"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out '.agent-logs/sparkle-probe.sh'
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/templates/sparkle-probe.sh" <metadata_branch>'

t "ignite-flow.md stages no session-logging script"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out '.agent-logs/*.sh'
  expect_no_out '.agent-logs/*.py'

t "ignite-flow.md creates no .gitkeep"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out 'touch .sparkle/tasks/.gitkeep'
  expect_no_out '.sparkle/agent-rules/_learned/.gitkeep'

t "ignite-flow.md's folder step makes only .sparkle/.local"
  OUTPUT=$(tr -d '\r' < "$FLOW" | awk '/^\*\*Create only the folders/ { on = 1 } on && /^```bash/ { b = 1; next } on && b && /^```/ { exit } on && b')
  expect_out 'mkdir -p .sparkle/.local'
  expect_no_out '.sparkle/tasks'
  expect_no_out '.sparkle/agent-rules'

t "session-logging.md copies no script and writes no SessionEnd hook"
  OUTPUT=$(tr -d '\r' < "$LOGGING")
  expect_no_out 'bash .agent-logs/claude_hook_session_end.sh'
  expect_no_out '"SessionEnd": ['
  expect_no_out 'mkdir -p .agent-logs'
  expect_no_out 'SCHEMA_VERSION'
  expect_out 'SPARKLE_SESSION_LOGS=1'

t "session-logging.md records the SessionEnd budget with its source"
  OUTPUT=$(tr -d '\r' < "$LOGGING")
  expect_out '1.5 second'
  expect_out "Timeouts set on plugin-provided hooks don't raise the budget."
  expect_out 'https://code.claude.com/docs/en/hooks#sessionend'

t "the plugin has exactly one SessionEnd hook, run in place from the plugin"
  OUTPUT=$(tr -d '\r' < "$HOOKS")
  n=$(printf '%s\n' "$OUTPUT" | grep -c '"SessionEnd"')
  if [ "$n" = 1 ]; then _ok; else _no "expected one SessionEnd entry in hooks.json, found $n"; fi
  expect_out '"command": "bash ${CLAUDE_PLUGIN_ROOT}/templates/claude_hook_session_end.sh"'

t "the manifest names no .gitkeep and treats an absent canonical folder as not missing"
  OUTPUT=$(tr -d '\r' < "$MANIFEST" | awk '/^## Canonical Directories/ { on = 1 } on && /^\*\*`design\/` was/ { exit } on')
  expect_no_out '.gitkeep'
  OUTPUT=$(tr -d '\r' < "$MANIFEST")
  expect_out 'A canonical directory is never MISSING'

t "doctor C8 does not report an absent canonical folder as MISSING"
  OUTPUT=$(tr -d '\r' < "$DOCTOR")
  expect_out '**MISSING** required canonical file'
  expect_out 'A canonical folder that is absent (or empty) is **not** MISSING'

t "no shipped file tells an agent to create a .gitkeep"
  OUTPUT=$(grep -rn 'gitkeep' "$REPO_ROOT/commands" "$REPO_ROOT/context" "$REPO_ROOT/agents" "$REPO_ROOT/templates" "$REPO_ROOT/scripts" \
    | grep -v 'no `.gitkeep`\|creates no `.gitkeep`\|add no `.gitkeep`\|Sparkle creates no' | sed "s|^$REPO_ROOT/||")
  if [ -z "$OUTPUT" ]; then _ok; else _no "a .gitkeep is still asked for" "$OUTPUT"; fi

# --- ignite feedback batch 2: no deny-list step, no CODEOWNERS setup, spec first -------------

t "ignite writes no deny list and sets up no CODEOWNERS"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out 'Deny List'
  expect_no_out 'Deny list'
  expect_no_out 'CODEOWNERS'
  OUTPUT=$(tr -d '\r' < "$DOCTOR")
  expect_no_out 'CODEOWNERS'
  OUTPUT=$(tr -d '\r' < "$REPO_ROOT/templates/sparkle-probe.sh")
  expect_no_out 'codeowners_present'

t "ignite's summary does not hard-code the label count"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out 'Provisioned (6)'

t "ignite and go lead a new user to /sparkle:spec, with build as the second option"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out 'the final display always ends with `Next likely: /sparkle:spec "<your idea>"`'
  OUTPUT=$(printf '%s
' "$OUTPUT" | grep -x 'Next likely: .*')
  expect_out 'Next likely: /sparkle:spec "<your idea>"'
  expect_no_out '/sparkle:build'
  OUTPUT=$(tr -d '' < "$FLOW")
  OUTPUT=$(tr -d '\r' < "$REPO_ROOT/commands/go.md")
  expect_out 'with nothing ready either → `/sparkle:spec "<your idea>"`'
