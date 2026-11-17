#!/usr/bin/env bash
# Tests for ignite's file writes and small notes in the build prompts:
#   - ignite keeps `.sparkle/.test-logs/` out of git beside `.sparkle/.local/`, and doctor's gitignore-entries check
#     checks both (a fix-loop log un-ignored is swept into the task PR by `git add -A`);
#   - ignite stops creating `sparkle/admin` (the first admin write does);
#   - `spec-gate.sh --presence` is told the project root;
#   - the CLAUDE.md block step keeps the file's own line endings (it runs here for real);
#   - a re-run shows the saved answers and asks once;
#   - the force-with-lease note, the defect-class note, the rule on commands the session composes, and the one `Lens results:` line.
# The flow is prose, so most cases read it for the lines each behaviour rests on.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file with carriage returns taken off and line breaks turned into spaces.
flat() { tr -d '\r' < "$REPO_ROOT/$1" | tr '\n' ' ' | tr -s ' '; }

# ---------------------------------------------------------------------------
# .gitignore lines
# ---------------------------------------------------------------------------

t "ignite adds both .sparkle/.local/ and .sparkle/.test-logs/ to .gitignore"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out '**Add `.sparkle/.local/`, `.sparkle/.test-logs/` and `.claude-logs/` to `.gitignore`:**'
  expect_out 'For each of the three paths, if `.gitignore` exists and does not already contain that line, append it.'
  expect_out '`.sparkle/.local/`, `.sparkle/.test-logs/` and `.claude-logs/` stay uncommitted'
  expect_out '- .gitignore - .sparkle/.local/, .sparkle/.test-logs/, .claude-logs/, .untracked/ entries added'

t "doctor gitignore-entries checks .sparkle/.test-logs/ as well as .sparkle/.local/"
  OUTPUT=$(flat commands/doctor.md)
  expect_out '### gitignore-entries: .gitignore covers .sparkle/.local/, .sparkle/.test-logs/ and .claude-logs/'
  expect_out "grep -E '(^|/)\\.sparkle/\\.test-logs' .gitignore"
  expect_out "fix: \`Add '.sparkle/.local/' to .gitignore\` (or \`'.sparkle/.test-logs/'\`, \`'.claude-logs/'\`)"

# ---------------------------------------------------------------------------
# The admin branch, the spec-gate root
# ---------------------------------------------------------------------------

t "ignite does not create the sparkle/admin branch; the first admin write does"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_no_out 'git branch --no-track sparkle/admin'
  expect_no_out 'Initialize the rolling'
  expect_no_out 'Rolling admin branch'
  OUTPUT=$(flat context/branch-routing.md)
  expect_out '`/sparkle:roadmap *` (all admin operations) | **`sparkle/admin`**'

t "the spec-gate presence check names the project root"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out 'spec-gate.sh --presence .` (the script needs the project root as its last argument)'

# ---------------------------------------------------------------------------
# The CLAUDE.md block keeps the file's line endings: the flow's own snippet, run for real
# ---------------------------------------------------------------------------

# block_script -- the bash snippet under "Apply the Sparkle block" in the flow, as a file.
BLOCK="$TEST_TMP/apply-block.sh"
tr -d '\r' < "$REPO_ROOT/context/ignite/ignite-flow.md" |
  awk '/^#### Apply the Sparkle block/ { on = 1 } on && /^```bash$/ { inb = 1; next } inb && /^```$/ { exit } inb' > "$BLOCK"

# run_block <dir> -- run the snippet in <dir> against the real template.
run_block() { (cd "$1" && CLAUDE_PLUGIN_ROOT="$REPO_ROOT" bash "$BLOCK" 2>&1); }
# Count carriage returns with tr: Git Bash's grep strips a CR before it matches.
cr_lines() { tr -cd '\r' < "$1" | wc -c | tr -d ' '; }

t "the CLAUDE.md snippet was found in the flow"
  [ -s "$BLOCK" ] && _ok || _no "no bash snippet under '#### Apply the Sparkle block'"

t "CLAUDE.md block: a CRLF file with the block stays CRLF, and the block is replaced, not added twice"
  D=$(mktemp -d "$TEST_TMP/crlf.XXXXXX")
  printf 'my notes\r\n<!-- sparkle:begin -->\r\nold text\r\n<!-- sparkle:end -->\r\nmore notes\r\n' > "$D/CLAUDE.md"
  run_block "$D" >/dev/null
  total=$(wc -l < "$D/CLAUDE.md" | tr -d ' ')
  [ "$(cr_lines "$D/CLAUDE.md")" = "$total" ] && _ok || _no "not every line is CRLF ($(cr_lines "$D/CLAUDE.md") of $total)"
  [ "$(grep -c 'sparkle:begin' "$D/CLAUDE.md")" = 1 ] && _ok || _no "the begin marker is not there exactly once"
  grep -q 'old text' "$D/CLAUDE.md" && _no "the old block text is still there" || _ok
  grep -q 'my notes' "$D/CLAUDE.md" && grep -q 'more notes' "$D/CLAUDE.md" && _ok || _no "the user's own text was lost"
  [ ! -e "$D/CLAUDE.md.sparkle-lf" ] && [ ! -e "$D/CLAUDE.md.sparkle-new" ] && _ok || _no "a work file was left behind"

t "CLAUDE.md block: a CRLF file with no block gets it appended, still all CRLF"
  D=$(mktemp -d "$TEST_TMP/crlf-append.XXXXXX")
  printf 'my notes\r\n' > "$D/CLAUDE.md"
  run_block "$D" >/dev/null
  total=$(wc -l < "$D/CLAUDE.md" | tr -d ' ')
  [ "$(cr_lines "$D/CLAUDE.md")" = "$total" ] && _ok || _no "not every line is CRLF ($(cr_lines "$D/CLAUDE.md") of $total)"
  [ "$(grep -c 'sparkle:begin' "$D/CLAUDE.md")" = 1 ] && _ok || _no "the block was not appended once"

t "CLAUDE.md block (twin): an LF file stays LF, with no carriage return added"
  D=$(mktemp -d "$TEST_TMP/lf.XXXXXX")
  printf 'my notes\n<!-- sparkle:begin -->\nold text\n<!-- sparkle:end -->\n' > "$D/CLAUDE.md"
  run_block "$D" >/dev/null
  [ "$(cr_lines "$D/CLAUDE.md")" = 0 ] && _ok || _no "a carriage return was added to an LF file"
  [ "$(grep -c 'sparkle:begin' "$D/CLAUDE.md")" = 1 ] && _ok || _no "the begin marker is not there exactly once"
  grep -q 'old text' "$D/CLAUDE.md" && _no "the old block text is still there" || _ok

t "CLAUDE.md block (twin): no file at all gets the template as it is"
  D=$(mktemp -d "$TEST_TMP/none.XXXXXX")
  run_block "$D" >/dev/null
  cmp -s "$D/CLAUDE.md" "$REPO_ROOT/templates/CLAUDE-template.md" && _ok || _no "the new file is not the template"

# ---------------------------------------------------------------------------
# A re-run asks once
# ---------------------------------------------------------------------------

t "a re-run shows the saved answers and asks once whether to keep them"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out '**On a re-run, show the saved answers first**'
  expect_out 'show them in one block and ask once: keep these answers (the default) or change them.'
  expect_out 'skip Determine Close Strategy, the Multi-Stage Promotion Question and the universe pick'
  expect_out 'With no saved answers (a first run), ask as written below.'

# ---------------------------------------------------------------------------
# The build-side prompt fixes
# ---------------------------------------------------------------------------

t "discovery names the force-with-lease push after a rebase of a pushed task branch"
  OUTPUT=$(flat context/discovery.md)
  expect_out 'git push --force-with-lease origin <type>/<slug>'
  expect_out 'after an admin PR merges'
  expect_out 'never on `sparkle/admin` or another rolling branch'

t "an adversarial-check defect names the defect class to the TDD agent"
  OUTPUT=$(flat context/build-steps/adversarial-verification.md)
  expect_out 'Name the defect class in the dispatch'
  expect_out 'ask for the fix to cover the class'
  OUTPUT=$(flat agents/build-tdd-agent.md)
  expect_out 'the dispatch names the defect class as well as the instance it found. Fix the class'

t "build's rules bind commands the session composes, and lets step snippets run as written"
  OUTPUT=$(flat commands/build.md)
  expect_out 'For commands you compose yourself, follow'
  expect_out 'A snippet in a step file runs as written, even when it chains commands or uses a heredoc'

t "the standards agent is told the Lens results line appears once"
  OUTPUT=$(flat agents/build-standards-agent.md)
  expect_out 'The line appears once in the whole report, in the Standards Summary of the completion signal'
  expect_out 'Only one of the two signals below is sent, so only one carries the line.'
