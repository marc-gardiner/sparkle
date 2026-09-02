# Pull a work item's ledger out of a task file: the fenced block under the
# `## Workflow Provenance` heading, and nothing else.
#
# ONE COPY ON PURPOSE. workflow-position.sh and provenance-validator.sh both
# need this, and they are explicitly required not to disagree about what a
# task's ledger says — position reports from it, the gate judges it. Two
# byte-identical copies is how they came to disagree in the first place: the
# missing `seeking` reset below was fixed in neither, because a reader of one
# file has no reason to think there is a second.
#
# The bug that made this a file (BUG-12, ROADMAP.md Phase 54): `seeking` was
# set at the heading and never cleared, so a Workflow Provenance section
# carrying NO fenced block left the scanner armed and it captured the next
# fenced block anywhere later in the document. A task whose Notes section
# showed an example ledger was reported at `land.pr` — "run /sparkle:ship" —
# having never started, and the fail-closed gate judged node ids the task does
# not own. An empty section means an empty ledger; it never means "keep
# looking."
#
# `### ` sub-headings inside the section are not boundaries: `/^## /` requires
# a space in the third column, which `### Foo` does not have.

/^## Workflow Provenance/ { seeking = 1; next }
seeking && /^## /         { exit }          # section ended with no block
seeking && /^```/         { seeking = 0; inblock = 1; next }
inblock && /^```/         { inblock = 0; done = 1; next }
inblock                   { print }
/^## / && done            { exit }
