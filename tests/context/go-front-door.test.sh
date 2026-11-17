#!/usr/bin/env bash
# Tests for /sparkle:go as a front door and for the merge order it and close print (output cleanup,
# items C2, C5a and D5).
#
# The wiring is prose, so these cases read it: go's `argument-hint` and its usage block agree; a
# request goes to /sparkle:build unread; a lone word that is not `status` stops; `go status` shows
# "Merge next" above "Pending review" from scout-ready.sh's `merge` lines; close's report leads with
# the same block and carries nothing the close-out file already holds.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GO="$REPO_ROOT/commands/go.md"
CLOSE="$REPO_ROOT/commands/close.md"
READY="$REPO_ROOT/scripts/scout-ready.sh"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up to,
# not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads as one.
flat() { tr '\n' ' ' | tr -s ' '; }

# usage_forms -- what follows `/sparkle:go` on each line of the first code block under `## Usage`
# (comments off); an empty line stands for no argument.
usage_forms() {
  tr -d '\r' < "$GO" |
    awk '/^## Usage/ { on = 1; next } on && /^```/ { n++; if (n == 2) exit; next } on && n == 1' |
    sed 's|^/sparkle:go||; s| *#.*$||; s|^ *||; s| *$||'
}

# hint_forms -- the argument-hint's alternatives, one per line, brackets off.
hint_forms() {
  tr -d '\r' < "$GO" | sed -n 's/^argument-hint: *\[\(.*\)\] *$/\1/p' | tr '|' '\n' | sed 's/^ *//; s/ *$//'
}

t "C2: go's argument-hint names status and a quoted request"
OUTPUT=$(hint_forms)
expect_out 'status'
expect_out '"<request>"'

t "C2: the usage block has a line for no argument, one for status and one for a request"
OUTPUT=$(usage_forms)
expect_out 'status'
expect_out '"<request>"'
if [ "$(printf '%s\n' "$OUTPUT" | wc -l | tr -d ' ')" = 3 ]; then _ok; else _no "expected three usage lines (bare, status, request)" "$OUTPUT"; fi

t "C2: every argument form in the argument-hint is in the usage block, and the reverse"
hint=$(hint_forms | sort)
use=$(usage_forms | grep . | sort)
if [ "$hint" = "$use" ]; then _ok; else _no "argument-hint and usage block disagree" "hint: $hint
usage: $use"; fi

t "C2: an argument that is not status is a request, run as /sparkle:build \"<request>\""
OUTPUT=$(section "$GO" '^## Inference' '^## `status`' | flat)
expect_out 'An argument that is not `status` is a request: run `/sparkle:build "<request>"`'
expect_out "Scout step sends the request to Scout"

t "C2: a single bare word that is not status stops with the usage line"
expect_out "A single bare word that is not \`status\` is not a request"
expect_out "stop with the usage line"

t "C2: the non-goal paragraph says the request is passed on, not read"
expect_out "A request given to \`go\` is passed on, not read"

t "C2: go no longer claims it only reports"
OUTPUT=$(section "$GO" '^## Entry' '^## Inference' | flat)
expect_no_out "it reports where work is, it does not move it. Deltas"
expect_out "Given a request it starts work"

# ---------------------------------------------------------------------------
# C5a: go status shows what to merge, in order
# ---------------------------------------------------------------------------

t "C5a: the status display shows Merge next above Pending review"
OUTPUT=$(section "$GO" '^## `status`' '^- \*\*In-flight features\*\*')
merge_line=$(printf '%s\n' "$OUTPUT" | grep -n '^Merge next:' | head -1 | cut -d: -f1)
pend_line=$(printf '%s\n' "$OUTPUT" | grep -n '^Pending review:' | head -1 | cut -d: -f1)
if [ -n "$merge_line" ] && [ -n "$pend_line" ] && [ "$merge_line" -lt "$pend_line" ]; then _ok; else _no "Merge next is not above Pending review" "merge=$merge_line pending=$pend_line"; fi

t "C5a: go builds Merge next from the script's merge lines, then the learning and admin PRs"
OUTPUT=$(section "$GO" '^- \*\*Merge next\*\*' '^- \*\*Pending review\*\*' | flat)
expect_out '`merge <slug> unblocks <slug,slug,...>` line `scripts/scout-ready.sh` printed'
expect_out 'The `sparkle/learning` PR, when open: `learned rules take effect`'
expect_out 'The `sparkle/admin` PR, when open: `graphs and bookkeeping land`'
expect_out "These stay separate PRs"

t "C5a: the merge line is documented in the script's header, beside together"
OUTPUT=$(sed -n '1,/^set -uo pipefail/p' "$READY")
expect_out '#   merge  <slug>  unblocks <slug,slug,...>'
expect_out "The closed task with the most dependents comes first"

# ---------------------------------------------------------------------------
# D5: close's report leads with what the person does next
# ---------------------------------------------------------------------------

t "D5: close's report runs the plan view for its merge lines"
OUTPUT=$(section "$CLOSE" '^### Report' '^## Usage' | flat)
expect_out "scripts/scout-ready.sh"
expect_out '`merge <slug> unblocks <slug,slug,...>` lines'

t "D5: in the push-and-pr report, Merge next comes before the findings and Next likely is last"
OUTPUT=$(section "$CLOSE" '^\*\*Mode B output \(push-and-pr\)' '^\*\*Mode B output \(local-merge\)')
m=$(printf '%s\n' "$OUTPUT" | grep -n '^Merge next:' | head -1 | cut -d: -f1)
o=$(printf '%s\n' "$OUTPUT" | grep -n 'Overrun check lines' | head -1 | cut -d: -f1)
th=$(printf '%s\n' "$OUTPUT" | grep -n '⚑ THRESHOLD' | head -1 | cut -d: -f1)
nl=$(printf '%s\n' "$OUTPUT" | grep -n '^Next likely:' | head -1 | cut -d: -f1)
if [ -n "$m" ] && [ -n "$o" ] && [ -n "$th" ] && [ -n "$nl" ] && [ "$m" -lt "$o" ] && [ "$o" -lt "$th" ] && [ "$th" -lt "$nl" ]; then _ok; else _no "report order is not Merge next, findings, Next likely" "merge=$m overrun=$o threshold=$th next=$nl"; fi

t "D5: the push-and-pr report no longer prints the close-out path, ledger counts, worktree or Waiting line"
expect_no_out "Close-out: .sparkle/completed"
expect_no_out "Futures ledger: [N]"
expect_no_out "Worktree: preserved"
expect_no_out "Waiting on this merge"

t "D5: the local-merge report gets the same trim, and keeps the learning PR under Merge next"
OUTPUT=$(section "$CLOSE" '^\*\*Mode B output \(local-merge\)' '^The close-out path')
expect_out "Merge next:"
expect_no_out "Close-out: .sparkle/completed"
expect_no_out "worktree cleaned up"

t "D5: the banner is one form, <slug> · close done"
OUTPUT=$(section "$CLOSE" '^### Report' '^## Usage')
expect_out "<slug> · close done"
expect_no_out "TASK CLOSED"

t "D5: the facts the report drops go in the close-out's Close section"
OUTPUT=$(section "$CLOSE" '^#### Create Task Close-Out' '^#### ux-patterns' | flat)
expect_out '`## Close` section'
expect_out 'Futures ledger: <N> reading(s), <K> threshold(s) crossed'
expect_out 'Worktree: kept for the open PR'

t "D5: the worktree notice is no longer printed"
OUTPUT=$(section "$CLOSE" '^### Cleanup' '^### Report' | flat)
expect_no_out "Print the notice that file shows"
