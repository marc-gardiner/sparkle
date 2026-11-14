#!/usr/bin/env bash
# Tests for scripts/docs-style-check.sh: the advisory docs check against docs/writing-guide.md,
# with a baseline so today's docs do not fail. Advisory still has to report what it should, so
# each check is proven to find its case and to leave the clean one alone.
#
# Fixtures are throwaway git repos holding a README, docs, and a command file or two.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$REPO_ROOT/scripts/docs-style-check.sh"
run_check() { run_cmd bash "$CHECK" "$@"; }

# 26 words in one sentence, and the same sentence at 25.
S26="one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive twentysix."
S25="one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive."

# mk_docs -- a repo whose docs break no rule: a README, a user guide that shows /sparkle:go in a
# code block, and one command file with a ## Usage block. Committed.
mk_docs() {
  local d
  d=$(mk_repo style)
  mkdir -p "$d/docs" "$d/commands"
  printf '# App\n\nYou run the tool. It checks your files.\n\n## Install it\n\nRun the installer.\n' > "$d/README.md"
  printf '# Guide\n\nTry it:\n\n```\n/sparkle:go\n```\n' > "$d/docs/user-guide.md"
  printf -- '---\ndescription: Start here.\n---\n\n## Usage\n\n```\n/sparkle:go\n```\n' > "$d/commands/go.md"
  printf 'scout\nslug\n' > "$d/docs/style-jargon.txt"
  git -C "$d" add -A && git -C "$d" commit -qm "docs"
  printf '%s' "$d"
}

# put_doc <repo> <path> <text> -- writes a doc into the repo (not committed; new files are read).
put_doc() { mkdir -p "$(dirname "$1/$2")"; printf '%b' "$3" > "$1/$2"; }

# --- clean ----------------------------------------------------------------------------------

t "clean: docs that break no rule report nothing, and exit 0"
  T=$(mk_docs)
  run_check --repo "$T"
  expect_exit 0
  expect_out "docs-style-check: 0 findings in 2 docs, 0 over baseline"

# --- long-sentence --------------------------------------------------------------------------

t "long-sentence: 26 words is found, with the file and line"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$S26\n"
  run_check --repo "$T"
  expect_exit 0
  expect_out "advise  long-sentence  docs/a.md  1 findings (baseline 0)"
  expect_out "docs/a.md:3: [long-sentence] 26 words: one two three four five ..."

t "long-sentence: 25 words is allowed"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$S25\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

t "long-sentence: two short sentences in one paragraph are two sentences, not one"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$S25 $S25\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

t "long-sentence: a code block, a table row and inline code are not read"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n\`\`\`\n$S26\n\`\`\`\n\n| $S26 | x |\n\nUse \`$S26\` here.\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

t "long-sentence: <!-- style-ok --> skips the paragraph"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$S26 <!-- style-ok -->\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

# --- filler ---------------------------------------------------------------------------------

t "filler: utilize, leverage, in order to, simply and just are found"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n\nWe leverage it.\n\nDo it in order to win.\n\nSimply run it.\n\nIt is just fine.\n"
  run_check --repo "$T"
  expect_out "BLOCK  filler  docs/a.md  5 findings (baseline 0)"
  expect_out '[filler] "utilize"'
  expect_out '[filler] "in order to"'
  expect_out '[filler] "just"'

t "filler: a word that only contains one (justice, simplify) is not found"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nJustice and simplify are fine words.\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

# --- jargon ---------------------------------------------------------------------------------

t "jargon: a listed term used with no explanation is found"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nRun scout before you build.\n"
  run_check --repo "$T"
  expect_out 'docs/a.md:3: [jargon] "scout" is used without an explanation'

t "jargon: the first use with an explanation is fine, and later uses are not flagged"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nScout (the helper that splits your request) runs first.\n\nThen scout runs again.\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

t "jargon: a term first met in a table row counts as explained"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n| Term | Meaning |\n|---|---|\n| Slug | A short name |\n\nPick a slug for the task.\n"
  run_check --repo "$T"
  expect_out "0 findings in 3 docs"

# --- title-case -----------------------------------------------------------------------------

t "title-case: Title Case headings are found, sentence case is not"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n## The Ideas Behind It\n\nText here.\n\n## The ideas behind it\n\nText here.\n"
  run_check --repo "$T"
  expect_out "advise  title-case  docs/a.md  1 findings (baseline 0)"
  expect_out "docs/a.md:3: [title-case] heading in Title Case: The Ideas Behind It"

# --- wall -----------------------------------------------------------------------------------

t "wall: a paragraph over 100 words in a plain section is found"
  T=$(mk_docs)
  W=""
  for _ in 1 2 3 4 5 6 7 8 9 10 11; do W="$W one two three four five six seven eight nine ten."; done
  put_doc "$T" docs/a.md "# A\n\n$W\n"
  run_check --repo "$T"
  expect_out "advise  wall  docs/a.md  1 findings (baseline 0)"
  expect_out "[wall] paragraph of 110 words with no code block, table or list"

t "wall: the same paragraph is fine when its section has a code block"
  T=$(mk_docs)
  W=""
  for _ in 1 2 3 4 5 6 7 8 9 10 11; do W="$W one two three four five six seven eight nine ten."; done
  put_doc "$T" docs/a.md "# A\n\n$W\n\n\`\`\`\nx\n\`\`\`\n"
  run_check --repo "$T"
  expect_no_out "[wall]"

# --- command-example ------------------------------------------------------------------------

t "command-example: a command with no ## Usage section is found"
  T=$(mk_docs)
  put_doc "$T" commands/build.md "---\ndescription: Build.\n---\n\nText.\n"
  run_check --repo "$T"
  expect_out "[command-example] no ## Usage section"

t "command-example: a ## Usage section with no example block is found"
  T=$(mk_docs)
  put_doc "$T" commands/build.md "---\ndescription: Build.\n---\n\n## Usage\n\nJust run it.\n"
  run_check --repo "$T"
  expect_out "[command-example] ## Usage has no example block"

t "command-example: a command the user guide shows in no code block is found"
  T=$(mk_docs)
  put_doc "$T" commands/build.md "---\ndescription: Build.\n---\n\n## Usage\n\n\`\`\`\n/sparkle:build x\n\`\`\`\n"
  run_check --repo "$T"
  expect_out "docs/user-guide.md shows no example of /sparkle:build"
  expect_no_out "no example of /sparkle:go"

t "command-example: a mention in prose is not an example"
  T=$(mk_docs)
  put_doc "$T" commands/build.md "---\ndescription: Build.\n---\n\n## Usage\n\n\`\`\`\n/sparkle:build x\n\`\`\`\n"
  put_doc "$T" docs/user-guide.md "# Guide\n\nRun /sparkle:build to build.\n\n\`\`\`\n/sparkle:go\n\`\`\`\n"
  run_check --repo "$T"
  expect_out "docs/user-guide.md shows no example of /sparkle:build"

# --- scope ----------------------------------------------------------------------------------

t "scope: a design record is not read"
  T=$(mk_docs)
  put_doc "$T" docs/quality-programme-design.md "# A\n\n$S26\n"
  run_check --repo "$T"
  expect_out "0 findings in 2 docs"

# --- baseline -------------------------------------------------------------------------------

t "baseline: --write-baseline records today's counts, and a check against it is clean"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$S26\n\nWe utilize it.\n"
  run_check --repo "$T" --write-baseline
  expect_exit 0
  expect_out "wrote docs/style-baseline.tsv (2 rows)"
  [ -f "$T/docs/style-baseline.tsv" ] && _ok || _no "no baseline file written" ""
  run_check --repo "$T"
  expect_exit 0
  expect_out "2 findings in 3 docs, 0 over baseline"

# LONG -- one 26-word sentence: a long-sentence finding, a check that stays advisory.
LONG="One two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive twentysix."

t "baseline: a doc that gets worse on an advisory check is over baseline, and the report still exits 0"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$LONG\n"
  run_check --repo "$T" --write-baseline
  put_doc "$T" docs/a.md "# A\n\n$LONG\n\n$LONG\n"
  run_check --repo "$T"
  expect_exit 0
  expect_out "1 over baseline"
  expect_out "advise  long-sentence  docs/a.md  2 findings (baseline 1)"

t "baseline: a doc that gets better is not over baseline"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n\nWe leverage it.\n"
  run_check --repo "$T" --write-baseline
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n"
  run_check --repo "$T"
  expect_out "0 over baseline"

# --- blocking -------------------------------------------------------------------------------

t "blocking: a check named in --blocking exits 1 when it is over baseline"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n"
  run_check --repo "$T" --blocking "filler"
  expect_exit 1
  expect_out "BLOCK  filler  docs/a.md"
  expect_out "a blocking check is over baseline"

t "blocking: a check that is not over baseline exits 0 even when named"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n"
  run_check --repo "$T" --write-baseline
  run_check --repo "$T" --blocking "filler"
  expect_exit 0

t "blocking: another check being over baseline does not block"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n$LONG\n"
  run_check --repo "$T" --blocking "title-case"
  expect_exit 0
  expect_out "advise  long-sentence"

t "blocking by default: filler and command-example block with no flag"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nWe utilize it.\n"
  run_check --repo "$T"
  expect_exit 1
  expect_out "BLOCK  filler  docs/a.md"
  T=$(mk_docs)
  put_doc "$T" commands/build.md "---\ndescription: Build.\n---\n\nText.\n"
  run_check --repo "$T"
  expect_exit 1
  expect_out "BLOCK  command-example  commands/build.md"

t "real repo: no blocking check is over baseline"
  run_check --repo "$REPO_ROOT"
  expect_exit 0

# --- usage ----------------------------------------------------------------------------------

t "usage: an unknown flag or check id exits 2"
  T=$(mk_docs)
  run_check --repo "$T" --force
  expect_exit 2
  expect_out "no override flag"
  run_check --repo "$T" --blocking "nonsense"
  expect_exit 2
  expect_out "unknown check id 'nonsense'"

# --- fences ---------------------------------------------------------------------------------

t "fences: an example inside a longer fence is code, not prose (BUG-504)"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\nA command block looks like this.\n\n\`\`\`\`markdown\n\`\`\`\nsimply run make\n\`\`\`\n\`\`\`\`\n"
  run_check --repo "$T"
  expect_exit 0
  expect_no_out "[filler]"

t "fences: prose after a longer fence closes is still read (BUG-504)"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n\`\`\`\`markdown\n\`\`\`\ncode\n\`\`\`\n\`\`\`\`\n\nSimply run it.\n"
  run_check --repo "$T"
  expect_out '[filler] "simply"'

t "fences: a tilde line does not close a backtick fence, and a closer takes no text after it (BUG-504)"
  T=$(mk_docs)
  put_doc "$T" docs/a.md "# A\n\n\`\`\`\nsimply one\n~~~\nsimply two\n\`\`\` text\nsimply three\n\`\`\`\n\nDone.\n"
  run_check --repo "$T"
  expect_exit 0
  expect_no_out "[filler]"

t "fences: the user guide's example inside a longer fence counts as a code example (BUG-504)"
  T=$(mk_docs)
  put_doc "$T" docs/user-guide.md "# Guide\n\n\`\`\`\`md\n\`\`\`\n/sparkle:go\n\`\`\`\n\`\`\`\`\n"
  run_check --repo "$T"
  expect_no_out "shows no example of /sparkle:go"
