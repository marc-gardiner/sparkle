#!/usr/bin/env bash
# Tests for /sparkle:docs-review: its command file (frontmatter, preflight line, Flags line, Usage
# example), the flow, the classes and homes, the decision loop, and the read-only agent. The files
# are prose, so each case reads the file that carries the fact. Strings the other builders and the
# scripts read (the report headings, the agent's return lines, the branch, the doc-drift mark, the
# dispatch description) are checked here word for word. Each case is paired with a row in
# tests/mutants/docs-review.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CMD="$REPO_ROOT/commands/docs-review.md"
AGENT="$REPO_ROOT/agents/docs-review-agent.md"
FLOW="$REPO_ROOT/context/docs-review/flow.md"
CLASSES="$REPO_ROOT/context/docs-review/classes-and-homes.md"
LOOP="$REPO_ROOT/context/docs-review/decision-loop.md"

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space, so a
# sentence wrapped across lines reads as one.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }
# frontmatter <file> -- the frontmatter block, carriage returns off.
frontmatter() { tr -d '\r' < "$1" | awk 'NR==1 && $0=="---"{f=1; next} f && $0=="---"{exit} f'; }
# first_body_line <file> -- the first non-blank line after the frontmatter.
first_body_line() { tr -d '\r' < "$1" | awk 'NR==1 && $0=="---"{f=1; next} f && $0=="---"{f=0; b=1; next} b && $0!=""{print; exit}'; }

# --- the command file ---------------------------------------------------------------------------

t "the command's description is the contract's line, and it names a person-only command"
  OUTPUT=$(frontmatter "$CMD")
  expect_out 'description: Check the docs against the code and each other, then fix them one decision at a time'
  expect_out 'disable-model-invocation: true'

t "the command's argument-hint shows the scope and --scan-only"
  OUTPUT=$(frontmatter "$CMD")
  expect_out 'argument-hint: [folder or glob] [--scan-only]'

t "the frontmatter has no model: and no effort: (a command's model holds for one turn only)"
  OUTPUT=$(frontmatter "$CMD")
  expect_no_out 'model:'
  expect_no_out 'effort:'

t "the frontmatter keys come in the contract's order: description, argument-hint, disable-model-invocation"
  OUTPUT=$(frontmatter "$CMD" | grep -o '^[a-z-]*:' | tr '\n' ' ')
  expect_out 'description: argument-hint: disable-model-invocation:'

t "the body starts with the preflight line"
  OUTPUT=$(first_body_line "$CMD")
  # shellcheck disable=SC2016  # the literal backticks and ${...} the prose carries
  expect_out '**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.**'

t "the preflight line says the repo is read, so the preflight steps that name a work item do not apply, and no .sparkle/ is needed"
  OUTPUT=$(first_body_line "$CMD")
  expect_out 'most of the preflight does not apply: the version check, discovery, slug resolution, the branch sync and the phase gate'
  # shellcheck disable=SC2016
  expect_out 'It runs with no `.sparkle/`.'

t "the command takes exactly one Flags line, --scan-only"
  OUTPUT=$(tr -d '\r' < "$CMD" | grep -a '^Flags: ')
  expect_out 'Flags: --scan-only'
  n=$(printf '%s\n' "$OUTPUT" | grep -c '^Flags: ')
  if [ "$n" = 1 ]; then _ok; else _no "commands/docs-review.md has $n Flags lines"; fi

t "every flag the hint shows is on the Flags line"
  line=$(tr -d '\r' < "$CMD" | grep -a '^Flags: ')
  for flag in $(frontmatter "$CMD" | grep -a '^argument-hint:' | grep -o -- '--[a-z][a-z-]*'); do
    case "$line" in *"$flag"*) _ok ;; *) _no "$flag is in the hint but not on the Flags line" ;; esac
  done

t "--scan-only prints the scan and runs no agent, no branch and no report file"
  OUTPUT=$(flat "$CMD")
  # shellcheck disable=SC2016
  expect_out '`--scan-only` runs `scripts/docs-review-scan.sh` and prints what it measured: no agent, no branch, no report file.'

t "the command has a ## Usage section with a fenced example of the command"
  OUTPUT=$(tr -d '\r' < "$CMD" | awk '/^## /{u = ($0 ~ /^## Usage/)} u && /^```/{f=1} u && f && /\/sparkle:docs-review/{print "found"; exit}')
  expect_out 'found'

t "the Usage block shows the scope argument and the --scan-only flag"
  OUTPUT=$(tr -d '\r' < "$CMD" | awk '/^## /{u = ($0 ~ /^## Usage/)} u')
  expect_out '/sparkle:docs-review docs/'
  expect_out '/sparkle:docs-review --scan-only'

t "the command loads the three docs-review context files and the shared sweep rules by path"
  OUTPUT=$(flat "$CMD")
  # shellcheck disable=SC2016
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/docs-review/flow.md`'
  # shellcheck disable=SC2016
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/docs-review/classes-and-homes.md`'
  # shellcheck disable=SC2016
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/docs-review/decision-loop.md`'
  # shellcheck disable=SC2016
  expect_out '`${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md`'

t "the command says the agent only reads, so a doc changes through an approved decision"
  OUTPUT=$(flat "$CMD")
  expect_out 'it has no tool that writes, so a doc changes only through a decision you approved'

t "the command does not change code, edit an unapproved doc, or run on its own"
  OUTPUT=$(flat "$CMD")
  expect_out 'Change code. A place where the code looks wrong is listed'
  expect_out 'Edit a doc you have not said yes to.'
  expect_out 'a person starts it, and `/sparkle:go` does not'

t "the command names what a run leaves behind: the branch, the report file and the doc-drift mark"
  OUTPUT=$(flat "$CMD")
  # shellcheck disable=SC2016
  expect_out '`sparkle/docs-review-<date>`'
  # shellcheck disable=SC2016
  expect_out '`<git common dir>/sparkle-sweeps/docs-review-<date>.md`'
  # shellcheck disable=SC2016
  expect_out '`dismissed: fixed by /sparkle:docs-review <date>`'

t "the command ends with one Next likely line, and a scan-only run points back at itself"
  OUTPUT=$(flat "$CMD")
  # shellcheck disable=SC2016
  expect_out '`Next likely: merge the docs-review PR`'
  # shellcheck disable=SC2016
  expect_out '`Next likely: /sparkle:docs-review`'

# --- the flow: ground rules ---------------------------------------------------------------------

for rule in 'Measure before opinion.' 'Retrieval over recall.' 'Say what you did not read.' \
            'Follow the project'"'"'s own doc rules; do not impose yours.' 'Route, never just delete.' \
            'One decision per turn.' 'Deliberate twins are not defects.'; do
  t "flow: the ground rule '$rule' is there"
    OUTPUT=$(flat "$FLOW")
    expect_out "**$rule**"
done

t "flow: the ground rules are seven, numbered one to seven"
  OUTPUT=$(tr -d '\r' < "$FLOW" | awk '/^## Ground rules/{g=1; next} /^## /{g=0} g && /^[0-9]\. \*\*/{n++} END{print n}')
  expect_out '7'

t "flow: the not-looked-at list is worked out by the scan, not typed"
  OUTPUT=$(flat "$FLOW")
  expect_out 'The Not checked list is worked out by the scan, not typed'

# --- the flow: set up ---------------------------------------------------------------------------

t "flow: it fetches origin first, and --scan-only skips the rest of set up and reads the checkout it is in"
  OUTPUT=$(flat "$FLOW")
  expect_out 'Run `git fetch origin --prune`. With `--scan-only`, skip the rest of this section'

t "flow: the branch is sparkle/docs-review-<date>, <date> is date -u +%Y-%m-%d, a second run takes -2"
  OUTPUT=$(flat "$FLOW")
  expect_out '`sparkle/docs-review-<date>` row of `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`'
  expect_out '`<date>` is `date -u +%Y-%m-%d`, and a second run on the same day takes `<date>-2`, `-3`'

t "flow: the base is origin/<pr_target>, else the branch origin/HEAD points at"
  OUTPUT=$(flat "$FLOW")
  expect_out 'The base is `origin/<pr_target>`, or with no `.sparkle/sparkle-config.md` the branch `origin/HEAD` points at (`git symbolic-ref --short refs/remotes/origin/HEAD`)'

t "flow: with no base it stops with the NO DEFAULT BRANCH text and its fix"
  OUTPUT=$(flat "$FLOW")
  expect_out '`origin/HEAD is not set. [NO DEFAULT BRANCH]`'
  expect_out '`Fix: run git remote set-head origin --auto`'

t "flow: the worktree is <worktree_root>/sparkle-docs-review-<date>, with worktree-root.sh finding the root"
  OUTPUT=$(flat "$FLOW")
  expect_out '`<worktree_root>/sparkle-docs-review-<date>`'
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "$(pwd)" [<metadata_branch>]'

t "flow: the worktree is cut with git worktree add --no-track -b, because worktree-setup.sh refuses a non-task branch"
  OUTPUT=$(flat "$FLOW")
  expect_out '`scripts/worktree-setup.sh` refuses a branch that is not a task branch'
  expect_out 'git worktree add --no-track -b sparkle/docs-review-<date> <worktree path> <base>'

t "flow: the report file is under the git common dir, a working file never committed"
  OUTPUT=$(flat "$FLOW")
  expect_out '`<git common dir>/sparkle-sweeps/docs-review-<date>.md`'
  expect_out 'git rev-parse --path-format=absolute --git-common-dir'
  expect_out 'never committed, never inside a worktree'

t "flow: the doc-drift copy comes from the metadata branch through show-at.sh"
  OUTPUT=$(flat "$FLOW")
  expect_out 'scripts/show-at.sh" origin/<metadata_branch> .sparkle/roadmap/doc-drift.md'
  expect_out '<git common dir>/sparkle-sweeps/doc-drift-<date>.md'

# --- the flow: measure, carry in ----------------------------------------------------------------

t "flow: the scan is run with --root, --scope, --drift and --role"
  OUTPUT=$(flat "$FLOW")
  expect_out 'docs-review-scan.sh" --root <worktree> [--scope <folder or glob>] [--drift <doc-drift copy>] [--role <role>=<glob>]...'

t "flow: a project's declared roles are passed as --role forward, history or router"
  OUTPUT=$(flat "$FLOW")
  expect_out 'pass one `--role <forward|history|router>=<glob>`'

t "flow: the last scan: line is the before count the PR carries"
  OUTPUT=$(flat "$FLOW")
  expect_out 'Its last `scan:` line is the before count the PR carries.'

t "flow: refs: not covered and refs-scope change what the review promises"
  OUTPUT=$(flat "$FLOW")
  expect_out '`refs: not covered — <why>` means broken references were not counted.'
  expect_out '`refs-scope: <k> of <n> doc(s)` means the reference check read only README, CONTRIBUTING and `docs/`.'

t "flow: the files loaded every session are the scan's loaded: lines, weighted highest"
  OUTPUT=$(flat "$FLOW")
  expect_out 'The files loaded every session** are the scan'"'"'s `loaded:` lines.'
  expect_out 'weighted highest'

t "flow: verbatim overlap finds only a run of 14 words or more, and paraphrase is found by reading"
  OUTPUT=$(flat "$FLOW")
  expect_out 'Verbatim overlap finds only a copied run of 14 or more words.'

t "flow: --scan-only prints the scan as it is and stops: no agent, no branch, no report file"
  OUTPUT=$(flat "$FLOW")
  expect_out 'With `--scan-only`: print the scan'"'"'s output as it is'
  expect_out 'No agent, no branch, no report file.'

t "flow: the doc-drift entries are the review's first findings, counted by the drift: line"
  OUTPUT=$(flat "$FLOW")
  expect_out 'They are this review'"'"'s first findings.'
  expect_out '`drift: <open> open, <fixed> fixed, <dismissed> dismissed`'

t "flow: an open entry has no dismissed: line under it, and goes to the checker that holds its doc"
  OUTPUT=$(flat "$FLOW")
  expect_out 'An open entry has no `dismissed:` line under it.'
  expect_out '(`CARRIED IN` in the dispatch)'

# --- the flow: check ----------------------------------------------------------------------------

t "flow: the dispatch is sparkle:docs-review-agent with the description SM · Docs check <group-slug>"
  OUTPUT=$(flat "$FLOW")
  expect_out '- subagent_type: "sparkle:docs-review-agent"'
  expect_out '- description: "SM · Docs check <group-slug>"'

t "flow: the dispatch letters are the agent's model and effort (sonnet = S, medium = M)"
  model=$(frontmatter "$AGENT" | sed -n 's/^model: *//p'); effort=$(frontmatter "$AGENT" | sed -n 's/^effort: *//p')
  case "$model" in sonnet) m=S ;; opus) m=O ;; haiku) m=H ;; *) m="?" ;; esac
  case "$effort" in low) e=L ;; medium) e=M ;; high) e=H ;; *) e="?" ;; esac
  OUTPUT=$(flat "$FLOW")
  expect_out "description: \"$m$e · Docs check <group-slug>\""

t "flow: the dispatch carries no model: literal (the agent's frontmatter decides)"
  OUTPUT=$(tr -d '\r' < "$FLOW" | grep -E '^[[:space:]]*-?[[:space:]]*model:' || true)
  expect_no_out 'model:'

t "flow: the dispatch prompt template carries ROOT, DOCS, PROJECT DOC RULES, CARRIED IN and SCAN LINES"
  OUTPUT=$(tr -d '\r' < "$FLOW" | awk '/^Check this group of docs/{p=1} p')
  expect_out 'ROOT (read from here, absolute path): <the worktree>'
  expect_out 'DOCS:'
  expect_out 'PROJECT DOC RULES:'
  expect_out 'CARRIED IN:'
  expect_out 'SCAN LINES:'

t "flow: every input the agent lists is a field of the dispatch prompt (the two files agree)"
  for field in 'ROOT' 'DOCS' 'PROJECT DOC RULES' 'CARRIED IN' 'SCAN LINES'; do
    OUTPUT=$(tr -d '\r' < "$AGENT" | grep -F -- "- **$field**")
    case "$OUTPUT" in *"$field"*) _ok ;; *) _no "the agent does not list the input $field" ;; esac
    OUTPUT=$(tr -d '\r' < "$FLOW" | grep -F -- "$field")
    case "$OUTPUT" in *"$field"*) _ok ;; *) _no "the dispatch prompt does not carry $field" ;; esac
  done

t "flow: a history doc is not sent to a checker, and goes under Not checked as a history doc"
  OUTPUT=$(flat "$FLOW")
  expect_out 'except a doc whose role is `history`'
  expect_out 'with the note `history doc`'

t "flow: a group fits when its total is at most half the Sonnet budget, measured by scout-measure.sh"
  OUTPUT=$(flat "$FLOW")
  expect_out 'scripts/scout-measure.sh" --root <worktree> <the group'"'"'s docs>'
  expect_out 'prints a `total` line of at most half the Sonnet budget'

t "flow: the budget is mb_budget sonnet with a 400000 default, so a group is at most 200000 tokens"
  OUTPUT=$(flat "$FLOW")
  expect_out 'mb_budget "$2" sonnet 400000'
  expect_out 'so a group is at most 200000 tokens'

t "flow: the measure tool refuses a directory, so the group is passed as files"
  OUTPUT=$(flat "$FLOW")
  expect_out 'the measure tool refuses a directory, so pass files'

t "flow: at most five agents run at once, and the session waits for every notification"
  OUTPUT=$(flat "$FLOW")
  expect_out 'At most five at once.'
  expect_out 'wait for every notification before Classify'

t "flow: a group that skips a CHECKED: line is dispatched again once, then the doc goes under Not checked"
  OUTPUT=$(flat "$FLOW")
  expect_out 'dispatch the group again once'
  expect_out '`checker did not report it`'

t "flow: a WRONG: line the session cannot confirm by opening the file it names is dropped"
  OUTPUT=$(flat "$FLOW")
  expect_out 'A `WRONG:` line the session cannot confirm by opening the file it names is dropped.'

t "flow: a carried-in entry with no matching WRONG: line is checked once by the session before it counts as fixed"
  OUTPUT=$(flat "$FLOW")
  expect_out 'probably no longer holds. Open the deciding file once before treating it as fixed.'

# --- the flow: classify and the report ----------------------------------------------------------

t "flow: a scan line is measured, a WRONG: line is read, and a read finding is never called confirmed"
  OUTPUT=$(flat "$FLOW")
  expect_out 'A scan line is a finding with basis `measured`. A `WRONG:` line and anything the session decides by reading is basis `read`.'
  expect_out 'Never write "confirmed" or "reproduced" on a `read` finding'

t "flow: CODE SUSPECT: and UNCHECKED: lines are listed under the table and are not findings"
  OUTPUT=$(flat "$FLOW")
  expect_out '`CODE SUSPECT:` lines are not doc findings.'
  expect_out '`UNCHECKED:` lines are claims nobody could settle.'

t "flow: an INFO-only observation is not a finding"
  OUTPUT=$(flat "$FLOW")
  expect_out 'An INFO-only observation is not a finding'

t "flow: the report has the eight headings, in the contract's order"
  OUTPUT=$(flat "$FLOW")
  expect_out '# Docs review <date> ## Scope ## Findings ## Loaded every session ## Carried in ## Checked ## Not checked ## Decisions ## Scan before and after'

t "flow: the findings table has the contract's seven columns"
  OUTPUT=$(flat "$FLOW")
  expect_out '`| # | class | doc | size | basis | severity | home |`'

t "flow: Scope carries the scan: line verbatim"
  OUTPUT=$(flat "$FLOW")
  expect_out 'and the scan'"'"'s `scan:` line verbatim'

t "flow: Checked and Not checked are one bullet per doc, so the coverage check can read them"
  OUTPUT=$(flat "$FLOW")
  expect_out '`- <path> — <n> claim(s) read, <m> wrong, <u> unchecked` bullet per doc'
  expect_out '`- <path> — <reason>` bullet per doc'

t "flow: Decisions is one ### D<n> per decision with its commit"
  OUTPUT=$(flat "$FLOW")
  expect_out 'one `### D<n>` per decision, with the commit it landed in'

t "flow: Not checked is worked out with --coverage, copying each missing line, until coverage: PASS"
  OUTPUT=$(flat "$FLOW")
  expect_out 'docs-review-scan.sh" --coverage <report file> --root <worktree> [--scope <folder or glob>]'
  expect_out 'Every `coverage: missing <path>` line is a doc the scan listed that is in neither list'
  expect_out 'Carry on only on `coverage: PASS`.'

t "flow: the opening report is short, and the evidence stays in the file"
  OUTPUT=$(flat "$FLOW")
  expect_out 'print the opening report, short'
  expect_out 'The evidence stays in the file.'

# --- the classes and homes ----------------------------------------------------------------------

for class in 'Wrong claim' 'Duplicate' 'Stale snapshot' 'History in a forward doc' 'Router carrying narrative' \
             'Summary of another doc' 'Lesson filed under its instance' 'Open item buried in history' \
             'Wrong pointer or contradiction' 'Auto-loaded bloat' 'Deliberate twin'; do
  t "classes: the class '$class' is a row of the classes table"
    OUTPUT=$(tr -d '\r' < "$CLASSES" | awk '/^## Classes/{c=1; next} /^## /{c=0} c')
    expect_out "| **$class** |"
done

t "classes: a count compared with the code is a Wrong claim, one compared with its own list is a Wrong pointer or contradiction"
  OUTPUT=$(flat "$CLASSES")
  expect_out 'A count compared with the code is a Wrong claim; a count compared with its own list is a Wrong pointer or contradiction.'

t "classes: severity is the existing scale, Blocker, Major and Minor, with a rule for each"
  OUTPUT=$(flat "$CLASSES")
  expect_out 'Severity is `taxonomy://FINDING_SEVERITY`'
  expect_out '| Blocker | A reader who follows the doc does the wrong thing'
  expect_out '| Major | Two docs disagree'
  expect_out '| Minor | A duplicate that still agrees'

t "classes: a deliberate twin is kept and each copy marked as the other's twin"
  OUTPUT=$(flat "$CLASSES")
  expect_out 'the decision "keep, and mark each as the other'"'"'s twin"'

t "homes: what happened goes to the changelog, with numbers"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| What happened, when, with numbers | The changelog (or the project'"'"'s history doc) |'

t "homes: a rule the event taught goes to the lessons file, filed under its mechanism"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| A rule the event taught | The lessons file, filed under its mechanism |'

t "homes: a live question or task goes to the roadmap or open-concerns doc"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| A live question, task or owed fix | The roadmap or open-concerns doc |'

t "homes: a ruling that must not be re-litigated goes to the rulings register"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| A ruling that must not be re-litigated | The rulings register |'

t "homes: what a thing is goes in one or two sentences where it is defined"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| What a thing is | One or two sentences where it is defined |'

t "homes: pure repetition is deleted, leaving a pointer"
  OUTPUT=$(flat "$CLASSES")
  expect_out '| Nothing (pure repetition) | Delete, leaving a pointer |'

t "homes: with no home, ask before creating a document, and prefer a section or row"
  OUTPUT=$(flat "$CLASSES")
  expect_out 'ask before creating a new document. Prefer a new section or a new row'

for key in 'overlap:' 'status:' 'count:' 'index:' 'snapshot:' 'unresolved:' 'loaded:'; do
  t "classes: the scan line '$key' maps to a class"
    OUTPUT=$(tr -d '\r' < "$CLASSES" | awk '/^## Which scan line/{c=1; next} /^## /{c=0} c')
    expect_out "| \`$key\` |"
done

# --- the decision loop --------------------------------------------------------------------------

t "loop: one decision per turn, never batched, with a size tag, an analogy and options with a recommendation first"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Present **one** decision per turn. Never batch questions.'
  expect_out 'a **size tag**: ⚡ 2 min · ☕ 10 min · 🔨 needs a session'
  expect_out 'a plain-language **analogy**, one line'
  expect_out 'the **options**, with a recommendation first'

t "loop: decisions are ordered by payoff, wrong claims of severity Blocker first"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Order them by payoff, highest first: wrong claims of severity Blocker first'

t "loop: one fact in three places is one decision"
  OUTPUT=$(flat "$LOOP")
  expect_out 'one fact in three places is one decision'

t "loop: a skipped decision is recorded and not raised again in the run"
  OUTPUT=$(flat "$LOOP")
  expect_out 'record the decision in the report as `skipped`'
  expect_out 'Do not raise it again in this run.'

t "loop: nothing is edited before a yes, and the work is on the docs-review branch, never a protected one"
  OUTPUT=$(flat "$LOOP")
  expect_out 'so nothing is edited before a yes'
  expect_out 'on `sparkle/docs-review-<date>`, never on a protected branch'

t "loop: a removed fact moves to its home first, leaving a pointer and at most one line"
  OUTPUT=$(flat "$LOOP")
  expect_out 'the fact moves to its home first'
  expect_out 'what stays behind is a pointer and at most one line'

t "loop: one commit per decision, from the Bash tool, never skipping hooks"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Commit with the Bash tool, one commit per decision, `docs: <what the decision did>`. Never skip commit hooks.'
  expect_out 'A commit a hook blocked was not made'

t "loop: the scan is run again after each decision, and a fix must not add an unresolved: line"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Run the scan again, with the same arguments as the first run.'
  expect_out 'a fix must not add an `unresolved:` line or raise a class count'

t "loop: each decision is written into the report with its commit"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Write the decision into the report'"'"'s `## Decisions` as `### D<n>`'

t "loop: a fixed doc-drift entry gets the dismissed: fixed by line and its text stays word for word"
  OUTPUT=$(flat "$LOOP")
  expect_out 'dismissed: fixed by /sparkle:docs-review <YYYY-MM-DD>'
  expect_out 'leave the bullet'"'"'s own text word for word'

t "loop: the mark reuses the existing dismissed: mark, so doc-drift-check.sh reads the entry as kept"
  OUTPUT=$(flat "$LOOP")
  expect_out 'It is the existing `dismissed:` mark, so `scripts/doc-drift-check.sh` still reads the entry as kept'

t "loop: collapsed, the mark rides the docs-review branch in the fix's commit; split, it goes on sparkle/admin in one commit"
  OUTPUT=$(flat "$LOOP")
  expect_out '**Collapsed** (`pr_target` is `metadata_branch`): the edit is on `sparkle/docs-review-<date>`, in the same commit as the fix.'
  expect_out '**Split**: the marks go on `sparkle/admin`'
  expect_out 'write them once, in one commit, after the last decision'

t "loop: the doc-drift mark string is the one context/branch-routing.md routes"
  OUTPUT=$(flat "$REPO_ROOT/context/branch-routing.md")
  expect_out 'dismissed: fixed by /sparkle:docs-review <YYYY-MM-DD>'

t "loop: a decision too big for a turn is printed as a /sparkle:build request and recorded as handed to build"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Print it as a request for `/sparkle:build`, and record it in the report as `handed to build`'
  expect_out '/sparkle:build "Docs: <what to change>, in <the docs>.'

t "loop: a code-suspect finding is not a doc edit"
  OUTPUT=$(flat "$LOOP")
  expect_out 'A `Code suspect:` finding is handled the same way: it is not a doc edit'

t "loop: make it stay fixed proposes three standing rules and imposes none"
  OUTPUT=$(flat "$LOOP")
  expect_out 'propose a standing rule, and print it. Do not impose it.'
  expect_out '**One home per fact.**'
  expect_out '**Entries graduate.**'
  expect_out '**A mechanical check**'

t "loop: the rule is added to the project's CLAUDE.md only on a yes"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Offer to add it to the project'"'"'s `CLAUDE.md`, and add it only on a yes'

t "loop: with no decision applied, no PR is opened"
  OUTPUT=$(flat "$LOOP")
  expect_out '`No decision was applied, so no PR was opened.`'

t "loop: it closes with what got smaller: bytes, docs and the per-session cost"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Close with what got smaller: bytes removed, docs removed, and the per-session cost saved'

t "loop: the coverage check must still pass before the PR"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Rerun the coverage check; it must still print `coverage: PASS`.'

t "loop: the PR title is the contract's, with the project's scope"
  OUTPUT=$(flat "$LOOP")
  expect_out '`docs: docs review <date> (<n> decision(s) applied)`'
  OUTPUT=$(flat "$REPO_ROOT/context/pr-conventions.md")
  expect_out '`docs: docs review <date> (<n> decision(s) applied)`'

t "loop: the label sparkle:docs-review is provisioned before the PR opens"
  OUTPUT=$(flat "$LOOP")
  expect_out 'provision `sparkle:docs-review` first'

t "loop: the body carries the before and after scan lines, and says the claim checks are read, not measured"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Verification carries the before and after `scan:` lines.'
  expect_out 'the claim checks are read, not measured'

t "loop: the body is checked with pr-body-guard.sh and published with --body-file"
  OUTPUT=$(flat "$LOOP")
  expect_out 'scripts/pr-body-guard.sh" <body file>'
  expect_out 'Publish with `--body-file`'
  expect_out 'exit 2 means the check could not run, so do not publish'

t "loop: the last line is Next likely: merge the docs-review PR"
  OUTPUT=$(flat "$LOOP")
  expect_out 'Next likely: merge the docs-review PR'

# --- the agent ----------------------------------------------------------------------------------

t "agent: the name matches the file and the dispatch type"
  OUTPUT=$(frontmatter "$AGENT")
  expect_out 'name: docs-review-agent'

t "agent: the description is the contract's"
  OUTPUT=$(frontmatter "$AGENT")
  expect_out 'description: Checks one group of docs for /sparkle:docs-review, claim by claim against the file that decides each claim — read-only; returns what is wrong, what it could not check, and where the code looks wrong. Dispatched by /sparkle:docs-review — not for general use.'

t "agent: it runs on sonnet at medium effort"
  OUTPUT=$(frontmatter "$AGENT")
  expect_out 'model: sonnet'
  expect_out 'effort: medium'

t "agent: the tools are Read, Glob, Grep and Bash, with no Write and no Edit"
  OUTPUT=$(frontmatter "$AGENT" | grep -a '^tools:')
  expect_out 'tools: Read, Glob, Grep, Bash'
  expect_no_out 'Write'
  expect_no_out 'Edit'

t "agent: it is read-only, and Bash is for reading"
  OUTPUT=$(flat "$AGENT")
  expect_out 'You are read-only.'
  expect_out '`Bash` is for reading'
  expect_out 'Do not redirect output into a file'

t "agent: it does not fix, classify or decide where a fact lives"
  OUTPUT=$(flat "$AGENT")
  expect_out 'You do not fix anything, classify anything, or decide where a fact should live'

t "agent: it reads the docs and the code from ROOT and nowhere else"
  OUTPUT=$(flat "$AGENT")
  expect_out 'Read the docs and the code from here and from nowhere else.'

for line in 'WRONG: <doc>:<line> | was: <the claim> | should be: <what the file shows> | decided by: <file> — <symbol or line>' \
            'UNCHECKED: <doc>:<line> | <the claim> | <why it could not be checked>' \
            'CODE SUSPECT: <doc>:<line> | <what the doc says> | <file> — <why the code looks wrong>' \
            'CHECKED: <doc> — <n> claim(s) read, <m> wrong, <u> unchecked'; do
  t "agent: the return line '${line%% *} ...' is the contract's, word for word"
    OUTPUT=$(tr -d '\r' < "$AGENT")
    expect_out "$line"
done

t "agent: it returns one CHECKED line per doc, so the session can build the checked list"
  OUTPUT=$(flat "$AGENT")
  expect_out 'One `CHECKED:` line for every doc you were given, exactly once'
  expect_out 'a doc with no `CHECKED:` line counts as not checked'

t "agent: a doc with nothing wrong gets only its CHECKED line"
  OUTPUT=$(flat "$AGENT")
  expect_out 'A doc with nothing wrong has only its `CHECKED:` line.'

t "agent: a WRONG line needs a deciding file opened in this run, and recall is not evidence"
  OUTPUT=$(flat "$AGENT")
  expect_out 'A claim whose deciding file you did not open this run is never a WRONG line.'
  expect_out 'Every `WRONG:` line carries a `decided by:` file you opened in this run.'

t "agent: before saying something does not exist, it searches the whole tree"
  OUTPUT=$(flat "$AGENT")
  expect_out 'Before you report a file, section, flag or archive as missing, search the whole tree'

t "agent: a doc too large to read whole is read in sections, and the sections not reached are unchecked"
  OUTPUT=$(flat "$AGENT")
  expect_out 'the sections you did not reach are reported as unchecked, never skipped silently'

t "agent: a history doc's dated record is not a claim"
  OUTPUT=$(flat "$AGENT")
  expect_out 'A history doc is not wrong because the code moved on.'

t "agent: it reads for pointers to retired files and for numbering"
  OUTPUT=$(flat "$AGENT")
  expect_out 'a pointer to a file that the changelog, or the doc itself, says was deleted, moved or renamed'
  expect_out 'a list whose items are cited by number elsewhere and are now out of order'

t "agent: a carried-in entry still wrong is a WRONG line, and one that no longer holds returns nothing"
  OUTPUT=$(flat "$AGENT")
  expect_out 'When it is still wrong, return it as a `WRONG:` line like any other.'
  expect_out 'When it no longer holds, return nothing for it'

t "agent: a code suspect is named with a reason, sparingly, with no fix suggested"
  OUTPUT=$(flat "$AGENT")
  expect_out 'Be sparing: name the reason or leave it out.'
  expect_out 'you do not suggest a fix to the code'

t "agent: it writes findings only about the docs of its group"
  OUTPUT=$(flat "$AGENT")
  expect_out 'write findings only about the docs of DOCS'

t "agent: it does not judge taste: length, tone and where a fact should live are the session's"
  OUTPUT=$(flat "$AGENT")
  expect_out 'Length, tone, structure and where a fact should live belong to the session'"'"'s classes.'

t "agent: no shouting and no phase history in any file of the skill"
  OUTPUT=$(cd "$REPO_ROOT" && bash scripts/prompt-emphasis-lint.sh --repo "$REPO_ROOT" commands/docs-review.md agents/docs-review-agent.md context/docs-review 2>&1; echo "exit=$?")
  expect_out 'prompt-emphasis-lint: 0 finding(s)'
  OUTPUT=$(cd "$REPO_ROOT" && bash scripts/history-ref-guard.sh --repo "$REPO_ROOT" commands/docs-review.md agents/docs-review-agent.md context/docs-review 2>&1; echo "exit=$?")
  expect_out 'history-ref-guard: 0 reference(s)'
