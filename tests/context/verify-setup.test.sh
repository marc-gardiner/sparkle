#!/usr/bin/env bash
# Tests for /sparkle:verify setting itself up on a project's first browser run
# (ROADMAP.md Phase 108). Nothing is set up beforehand and there is no setup command:
#
#   - no .sparkle/e2e-config.md: the phase gate runs the interview in context/verify/e2e-init.md
#     itself; when nobody can be asked it writes nothing, names the answers that are missing, and
#     stops
#   - no .sparkle/ux-patterns.md: the run skips its UX-conformance pass and says so, and after the
#     run e2e-runner-agent, in draft mode, drafts the file
#   - the setup files go on the rolling sparkle/admin PR, not on the task's branch
#   - /sparkle:ignite no longer has an `e2e` or `ux` word anywhere in the plugin
#
# The flow is prose, so these cases read the files that carry each rule. Each is paired with a
# row in tests/mutants/verify-setup.tsv that takes the rule's line out.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GATE="$REPO_ROOT/context/phase-gates/e2e-gate.md"
RUN="$REPO_ROOT/context/verify/e2e.md"
INIT="$REPO_ROOT/context/verify/e2e-init.md"
UX="$REPO_ROOT/context/verify/ux-ingest.md"
VERIFY="$REPO_ROOT/commands/verify.md"
ROUTING="$REPO_ROOT/context/branch-routing.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
GATES="$REPO_ROOT/context/phase-gates.md"

# section <file> <start-regex> <stop-regex> -- lines from the first start match up to, not
# including, the next stop match. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads as one.
flat() { tr '\n' ' ' | tr -s ' '; }

# ---------------------------------------------------------------------------
# The two files moved under context/verify/
# ---------------------------------------------------------------------------

t "the setup interview and the ux draft flow live under context/verify/"
  if [ -f "$INIT" ] && [ -f "$UX" ] \
     && [ ! -e "$REPO_ROOT/context/ignite/e2e-init.md" ] && [ ! -e "$REPO_ROOT/context/ignite/ux-ingest.md" ]; then _ok
  else _no "e2e-init.md and ux-ingest.md must be in context/verify/ and gone from context/ignite/"; fi

# ---------------------------------------------------------------------------
# No e2e-config.md: the run asks
# ---------------------------------------------------------------------------

t "the gate's e2e-config check runs the interview from context/verify/e2e-init.md"
  OUTPUT=$(section "$GATE" '^2[.] [*][*]' '^3[.] [*][*]')
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/verify/e2e-init.md` now, in this session'

t "a missing e2e-config.md does not stop the gate when someone can be asked"
  OUTPUT=$(section "$GATE" '^2[.] [*][*]' '^3[.] [*][*]')
  expect_out 'Do not stop, and do not tell the user to run another command.'

t "the gate says what the interview wrote and where it went"
  OUTPUT=$(section "$GATE" '^2[.] [*][*]' '^3[.] [*][*]')
  expect_out 'file and the `## E2E` section onto the `sparkle/admin` PR'

t "verify.md says the gate runs the interview itself"
  OUTPUT=$(tr -d '\r' < "$VERIFY")
  expect_out 'setup interview itself (`context/verify/e2e-init.md`)'

# ---------------------------------------------------------------------------
# No e2e-config.md and nobody to ask: write nothing, name what is missing, stop
# ---------------------------------------------------------------------------

t "the gate, with nobody to ask, writes nothing and prints the missing answers"
  OUTPUT=$(section "$GATE" '^2[.] [*][*]' '^3[.] [*][*]')
  expect_out 'write nothing and print the block in `e2e-init.md`'

t "the gate stops on a headless run"
  OUTPUT=$(section "$GATE" '^2[.] [*][*]' '^3[.] [*][*]')
  expect_out 'names each answer still missing. **STOP**'

t "the interview file says a headless run writes nothing"
  OUTPUT=$(section "$INIT" '^### When nobody can be asked' '^## Sparkle Integration')
  expect_out 'Write nothing: no `e2e-config.md`, no `## E2E` section, no `.gitignore` edit.'

t "the headless block names the dev URL and the persona accounts as the missing answers"
  OUTPUT=$(section "$INIT" '^### When nobody can be asked' '^## Sparkle Integration')
  case "$OUTPUT" in
    *'The browser run needs .sparkle/e2e-config.md, it is missing, and nobody can be asked. [SETUP NEEDED]'*'Q1  the dev URL'*'Q6  a test account email'*'Fix: run /sparkle:verify'*) _ok ;;
    *) _no "the SETUP NEEDED block does not name Q1 and Q6" "$OUTPUT" ;;
  esac

t "the headless block stops the run"
  OUTPUT=$(section "$INIT" '^### When nobody can be asked' '^## Sparkle Integration')
  expect_out 'and **STOP** (the run does not run)'

t "the headless test is the one ignite's spec-gate offer uses"
  OUTPUT=$(section "$INIT" '^## Who Can Be Asked' '^### When nobody')
  expect_out "Story Complete Spec Gate Offer uses"

t "ignite's spec-gate offer still carries that test"
  OUTPUT=$(section "$FLOW" '^### Story Complete Spec Gate Offer' '^### Known Failures')
  expect_out 'When nobody can be asked (a non-interactive run)'

# ---------------------------------------------------------------------------
# The setup files go on the admin PR
# ---------------------------------------------------------------------------

t "the e2e config and the ## E2E section are committed on the rolling sparkle/admin PR"
  OUTPUT=$(section "$INIT" '^### Write the Setup Files' '^### Verify')
  expect_out 'land on the rolling `sparkle/admin` PR, not on the'

t "the setup follows the roadmap command's admin write path"
  OUTPUT=$(section "$INIT" '^### Write the Setup Files' '^### Verify')
  expect_out '§ Admin Write Path'

t "the ux-patterns draft is committed on the rolling sparkle/admin PR"
  OUTPUT=$(section "$UX" '^### Commit the draft' '^### Show')
  expect_out 'on the rolling `sparkle/admin` PR'

t "branch-routing routes verify's first-run setup to sparkle/admin"
  OUTPUT=$(tr -d '\r' < "$ROUTING" | grep 'first-run setup')
  expect_out '**`sparkle/admin`**, never the task'

t "the ux draft is written to the gitignored scratch folder, not into the task's tree"
  OUTPUT=$(tr -d '\r' < "$UX")
  expect_out 'Output path: `.sparkle/.local/ux-patterns-draft.md`'

# ---------------------------------------------------------------------------
# No ux-patterns.md: skip the UX pass, draft the file
# ---------------------------------------------------------------------------

t "a missing ux-patterns.md does not stop the gate"
  OUTPUT=$(section "$GATE" '^3[.] [*][*]' '^3[.]1[.]')
  expect_out 'this is the first run. Do not stop. Set `ux_first_run`'

t "the gate's ux check hands the draft to ux-ingest.md"
  OUTPUT=$(section "$GATE" '^3[.] [*][*]' '^3[.]1[.]')
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` drafts the file'

t "the gate's ux check no longer has a stop block"
  OUTPUT=$(section "$GATE" '^3[.] [*][*]' '^3[.]1[.]')
  expect_no_out 'PHASE GATE FAILED'

t "runners are not given ux-patterns.md on the first run"
  OUTPUT=$(section "$RUN" '^### Dispatch Runner Agents' '^### Core Web Vitals')
  expect_out 'when neither `--skip-ux-check` nor `ux_first_run` is set'

t "the synthesizer skips its conformance pass on the first run, and the report says so"
  OUTPUT=$(section "$RUN" '^### Spawn Synthesizer Agent' '^### Draft')
  expect_out 'with `ux_first_run` also tell it to write `Skipped: no ux-patterns.md yet.'

t "the run's ux-patterns draft loads ux-ingest.md and sends the runner in draft mode"
  OUTPUT=$(section "$RUN" '^### Draft' '^### Decision Gate')
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` and run it: `e2e-runner-agent` runs the app'

t "ux-ingest.md dispatches the e2e runner agent in draft mode"
  OUTPUT=$(tr -d '\r' < "$UX")
  expect_out 'subagent_type: "sparkle:e2e-runner-agent"'
  expect_out 'The first line `MODE: draft-ux-patterns`'

t "no draft when the user asked to skip the UX check"
  OUTPUT=$(section "$UX" '^## When it runs' '^## Sparkle Integration')
  expect_out '`--skip-ux-check` was not passed'

# ---------------------------------------------------------------------------
# The ux map points at the project's own files (ROADMAP.md Phase 69)
# ---------------------------------------------------------------------------

t "the runner's draft-mode cross-file table points design tokens at the project's own token file"
  OUTPUT=$(section "$REPO_ROOT/agents/e2e-runner-agent.md" '^[*][*]Cross-file rule' '^This file is the home' | flat)
  expect_out 'the project'"'"'s own token file: `tailwind.config.*`, `tokens.json`'
  expect_no_out 'technology.md'

t "the ux template's map points design tokens at the project's own token file"
  OUTPUT=$(tr -d '\r' < "$REPO_ROOT/templates/ux-patterns-template.md" | flat)
  expect_out 'the project'"'"'s own token file:'
  expect_no_out 'see technology.md'

t "the persona map question reads the profile's Personas section"
  OUTPUT=$(section "$INIT" '^### Discover Project Context' '^### Conduct the Interview')
  expect_out 'extract the role slugs from its `## Personas` section'
  expect_no_out 'product.md'

# ---------------------------------------------------------------------------
# ignite has no e2e or ux word left
# ---------------------------------------------------------------------------

t "phase-gates.md has no ignite sections"
  OUTPUT=$(tr -d '\r' < "$GATES" | grep -n 'Phase Gate: /sparkle:ignite')
  [ -z "$OUTPUT" ] && _ok || _no "a Phase Gate: /sparkle:ignite section is back: $OUTPUT"

# CLAUDE.md, README.md and docs/ are rewritten by the docs pass, so they stay excluded.
t "no file names /sparkle:ignite e2e or /sparkle:ignite ux"
  OUTPUT=$(cd "$REPO_ROOT" && grep -rn -E 'ignite (e2e|ux)' \
    --exclude-dir=.git --exclude-dir=docs --exclude-dir=tests --exclude-dir=.untracked \
    --exclude-dir=.claude --exclude=CHANGELOG.md --exclude=ROADMAP.md --exclude=CLAUDE.md --exclude=README.md \
    . | cut -c1-200)
  [ -z "$OUTPUT" ] && _ok || _no "the old subcommand names are still in the plugin" "$OUTPUT"

# ---------------------------------------------------------------------------
# The runner's screenshots are real files, and one runner drafts ux-patterns.md
# ---------------------------------------------------------------------------

RUNNER="$REPO_ROOT/agents/e2e-runner-agent.md"

t "the runner's tool grant names no screenshot tool the Chrome extension does not have"
  OUTPUT=$(tr -d '\r' < "$RUNNER" | grep -n 'take_screenshot')
  [ -z "$OUTPUT" ] && _ok || _no "a take_screenshot tool is named again: $OUTPUT"

t "the runner takes its screenshots with computer and keeps the path the tool returns"
  OUTPUT=$(section "$RUNNER" '^#### Screenshots' '^#### Selector Capture' | flat)
  expect_out '`computer`, `action: "screenshot"`, `save_to_disk: true`'
  expect_out 'Copy the returned path exactly as given'

t "the runner has a draft mode for ux-patterns.md, so no second runner agent exists"
  OUTPUT=$(tr -d '\r' < "$RUNNER" | flat)
  expect_out '## Draft mode (`MODE: draft-ux-patterns`)'
  [ ! -e "$REPO_ROOT/agents/ux-walker-agent.md" ] && _ok || _no "agents/ux-walker-agent.md is back"
