#!/usr/bin/env bash
# Tests for the wiring that has /sparkle:ignite write the CI workflow (ROADMAP.md Phase 87,
# Wave 3b item 1c; docs/quality-programme-design.md § 8 and § 18).
#
# The flow is prose, so most cases read it: context/ignite/quality-topology.md § 4 runs
# scripts/quality-ci.sh into a temporary folder first, checks an existing workflow before
# asking, asks before writing, takes the commands from where build Step 7 takes them, and
# carries on with setup when there is nothing to run. context/ignite/ignite-flow.md points at
# it and lists it in the final summary. Where the workflow is committed is the rule for all of
# ignite's .github/ writes, pinned by tests/context/ignite-github-routing.test.sh.
#
# The last cases run the real script, to prove the two facts § 4 leans on: a preview in a
# temporary folder is byte for byte the file a yes writes, and a changed command shows up as a
# difference even though --check, which knows the topology but not the commands, passes.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QT="$REPO_ROOT/context/ignite/quality-topology.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
STEP7="$REPO_ROOT/context/build-steps/step7-integration-verification.md"
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"
WF="sparkle-quality-per-pr.yml"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches). Carriage
# returns are taken off, so a CRLF checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

STATUS=0

# ---------------------------------------------------------------------------
# The offer: context/ignite/quality-topology.md § 4
# ---------------------------------------------------------------------------

t "§ 4 previews into a temporary folder before anything is written"
  OUTPUT=$(section "$QT" '^## 4[.]' '^## 5[.]')
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --out "$P"'
  expect_out '**nothing is written until the human says yes.**'

t "§ 4 checks an existing workflow, and compares it with the preview, before asking"
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --check'
  expect_out 'diff --strip-trailing-cr ".github/workflows/${f##*/}" "$f"'
  expect_out 'it is current: no question'

t "§ 4 asks once, and a no writes nothing and says how to run it later"
  expect_out '? [y/N/edit]'
  expect_out '- **N** → write nothing.'
  expect_out '/sparkle:ignite again to be asked again.'

t "§ 4 shows the secret the verdict job needs before it asks (§ 34)"
  OUTPUT=$(section "$QT" '^## 4[.]' '^## 5[.]')
  expect_out 'gh secret set SPARKLE_TOKEN'
  expect_out 'read-only **Contents** access to `marc-gardiner/sparkle`'
  secret=$(printf '%s\n' "$OUTPUT" | grep -n 'gh secret set SPARKLE_TOKEN' | head -1 | cut -d: -f1)
  ask=$(printf '%s\n' "$OUTPUT" | grep -n '? \[y/N/edit\]' | head -1 | cut -d: -f1)
  [ -n "$secret" ] && [ -n "$ask" ] && [ "$secret" -lt "$ask" ] && _ok || _no "the secret must be shown before the question ($secret, $ask)"

t "§ 4 writes only on yes, then checks what it wrote"
  expect_out '1. Run the same command without `--out`, so it writes into `.github/workflows/`'

t "§ 4 takes each command from where Step 7 takes it"
  expect_out '`context/build-steps/step7-integration-verification.md`'
  expect_out '| `--test` | `.sparkle/standards.md` § Test Execution Strategy'
  expect_out '| `--build` | `.sparkle/technology.md` § Development Commands § Building'
  expect_out '| `--lint` | `.sparkle/technology.md` § Development Commands § Linting'

t "§ 4 records the install in standards.md's Install block, which both workflows read, not as a flag (§ 53)"
  OUTPUT=$(section "$QT" '^## 4[.]' '^## 5[.]')
  expect_out '**The install is not a flag**'
  expect_out '`#### Install` block of `.sparkle/standards.md` § Test Execution Strategy'
  expect_out 'write it into the block'
  expect_no_out '--setup'

t "Step 7 still takes its commands from those same sections"
  OUTPUT=$(tr -d '\r' < "$STEP7")
  expect_out 'Take the command from `.sparkle/standards.md` § Test Execution Strategy'
  expect_out 'Take the command from `.sparkle/technology.md` § Development Commands § Building'
  expect_out 'Take the command from `.sparkle/technology.md` § Development Commands § Linting'

t "§ 4 with no test, build or lint command says so and setup goes on"
  OUTPUT=$(section "$QT" '^[*][*]b[.] No test, build or lint command' '^[*][*]c[.]')
  expect_out 'Do not run the script: it refuses'
  expect_out 'go on with setup'
  expect_out 'so no CI workflow was written'

t "§ 4 runs whatever the topology step answered: nothing to propose, no, and yes"
  OUTPUT=$(tr -d '\r' < "$QT")
  expect_out '→ go straight to § 4,'
  expect_out '- **N** → write nothing, change nothing, and go on to § 3b.'
  expect_out '5. Go on to § 3b, then § 4: the topology just changed'
  # § 3b (the ruleset offer, Phase 91) always hands on to § 4, on yes, no or skip.
  expect_out 'Then go on to § 4.'

# ---------------------------------------------------------------------------
# The flow: context/ignite/ignite-flow.md
# ---------------------------------------------------------------------------

t "ignite's Quality Topology section loads the sub-flow and names the generator"
  OUTPUT=$(section "$FLOW" '^### Quality Topology' '^---')
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/ignite/quality-topology.md`'
  expect_out '`scripts/quality-ci.sh`'
  expect_out 'writes it only on yes'

t "the final summary has a line for the workflow"
  OUTPUT=$(section "$FLOW" '^### Final Summary and Next Steps' '^#### ')
  expect_out '.github/workflows/sparkle-quality-per-pr.yml - CI on every PR'

# ---------------------------------------------------------------------------
# What § 4 leans on, against the real script
# ---------------------------------------------------------------------------

proj=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
prev=$(mktemp -d "$TEST_TMP/preview.XXXXXX")
# The generator reads the metadata branch the verdict job runs on (§ 34).
mkdir -p "$proj/.sparkle"
printf 'metadata_branch: main\n' > "$proj/.sparkle/sparkle-config.md"
write_commands_profile "$proj" "npm test"

t "a preview in a temporary folder is the same file a yes writes"
  OUTPUT=$(cd "$proj" && bash "$CI_SH" --out "$prev" 2>&1 \
    && bash "$CI_SH" 2>&1); STATUS=$?
  expect_exit 0
  if diff "$prev/$WF" "$proj/.github/workflows/$WF" >/dev/null 2>&1; then _ok
  else _no "the preview and the written file differ" "$(diff "$prev/$WF" "$proj/.github/workflows/$WF" 2>&1)"; fi
  OUTPUT=$(cd "$proj" && bash "$CI_SH" --check 2>&1); STATUS=$?
  expect_exit 0

t "a changed command differs from the preview even though --check passes"
  prev2=$(mktemp -d "$TEST_TMP/preview.XXXXXX")
  write_commands_profile "$proj" "npm run test:all"
  OUTPUT=$(cd "$proj" && bash "$CI_SH" --out "$prev2" 2>&1); STATUS=$?
  expect_exit 0
  OUTPUT=$(cd "$proj" && bash "$CI_SH" --check 2>&1); STATUS=$?
  expect_exit 0
  if diff --strip-trailing-cr "$proj/.github/workflows/$WF" "$prev2/$WF" >/dev/null 2>&1; then
    _no "expected the preview with a new test command to differ from the file on disk"
  else _ok; fi
