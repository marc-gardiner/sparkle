# Docs Review Flow

Loaded by `/sparkle:docs-review` once the preflight is done. The command says what it is; this file says how it runs, in the order a run goes. Two more files are read when the run reaches them: `${CLAUDE_PLUGIN_ROOT}/context/docs-review/classes-and-homes.md` (Classify) and `${CLAUDE_PLUGIN_ROOT}/context/docs-review/decision-loop.md` (the decisions, the apply, the PR). Read `${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md` now: what a finding is, proven or read, the not-looked-at list and the honest count are written there once, and this file does not repeat them.

```
Set up ──► Measure ──► Carry in ──► Check ──► Classify ──► The report ──► (decision loop)
 branch     the scan    doc-drift    agents,    one class     a short       one decision
 worktree               entries      per group  per finding   table         per turn
```

## Ground rules

1. **Measure before opinion.** Every finding names a doc, a line or section, and a size in bytes. "Feels long" is not a finding.
2. **Retrieval over recall.** Read a file before judging it. Before claiming a file, section or archive does not exist, search the whole tree. Before claiming something is recorded elsewhere, open the place.
3. **Say what you did not read.** The Not checked list is worked out by the scan, not typed (`## What was not looked at` in the sweep rules). A clean result means "found none", never "there are none".
4. **Follow the project's own doc rules; do not impose yours.** Read the project's `CLAUDE.md`, any local or personal `CLAUDE*.md`, its contributing doc, and the top of each large doc for declared roles (a forward-only roadmap, a history changelog, a router index, a rulings register). Findings are measured against those rules.
5. **Route, never just delete.** Every removed fact moves to the one place that owns it (`classes-and-homes.md`). With no such place, ask before creating a new document; prefer a new section or row.
6. **One decision per turn.** Never batch questions (`decision-loop.md`).
7. **Deliberate twins are not defects.** Two copies written for different audiences may stay if each names the other and says which wins.

## Set up

Run `git fetch origin --prune`. With `--scan-only`, skip the rest of this section: the scan reads the checkout you are in, and nothing is cut, written or dispatched.

The review reads a clean copy of the base, not your checkout, so edits you have not committed are not seen. When `git status --porcelain` is not empty, say so in one line.

1. **The branch and its base** are the `sparkle/docs-review-<date>` row of `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Base Ref by Bucket: `<date>` is `date -u +%Y-%m-%d`, and a second run on the same day takes `<date>-2`, `-3`. The base is `origin/<pr_target>`, or with no `.sparkle/sparkle-config.md` the branch `origin/HEAD` points at (`git symbolic-ref --short refs/remotes/origin/HEAD`). With neither, stop: `origin/HEAD is not set. [NO DEFAULT BRANCH]` and `Fix: run git remote set-head origin --auto`.
2. **The worktree** is `<worktree_root>/sparkle-docs-review-<date>`, with `<worktree_root>` from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "$(pwd)" [<metadata_branch>]` (it works with no `.sparkle/`). `scripts/worktree-setup.sh` refuses a branch that is not a task branch, so cut it directly:
   ```
   git worktree add --no-track -b sparkle/docs-review-<date> <worktree path> <base>
   ```
   Every later command runs against that path.
3. **The doc-drift copy.** When `.sparkle/roadmap/doc-drift.md` exists on `origin/<metadata_branch>`, copy it with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" origin/<metadata_branch> .sparkle/roadmap/doc-drift.md` to `<git common dir>/sparkle-sweeps/doc-drift-<date>.md`. `show-at.sh` prints nothing and exits non-zero on a miss: with no `.sparkle/`, or no such file, there is no copy and the carry-in is empty.
4. **The report file** is `<git common dir>/sparkle-sweeps/docs-review-<date>.md`, with `<git common dir>` from `git rev-parse --path-format=absolute --git-common-dir`. Create the `sparkle-sweeps` folder if it is missing. It is a working file: never committed, never inside a worktree, and it is where it is whether or not the project has `.sparkle/`.

## Measure

Run the scan on the worktree. It is both the measurement and the proof: every line it prints is a measured finding, and its count is run again after the fixes.

1. **The project's own doc rules.** Read the files named in ground rule 4. For each declared role (a forward-only doc, a history doc, a router or index), pass one `--role <forward|history|router>=<glob>`. When the project declares none, the scan infers a role from the file name and says so in its output; keep that line for the report.
2. **Run it.**
   ```
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-review-scan.sh" --root <worktree> [--scope <folder or glob>] [--drift <doc-drift copy>] [--role <role>=<glob>]...
   ```
   Keep the output. Its last `scan:` line is the before count the PR carries. `--scope` is the command's argument, and `--drift` is the doc-drift copy when there is one. With `--scan-only` there is no worktree: leave out `--root`, and pass the checkout's own `.sparkle/roadmap/doc-drift.md` as `--drift` when it exists.
3. **Read what it printed.** The output keys are in `${CLAUDE_PLUGIN_ROOT}/scripts/docs-review-scan.sh`'s own header; which class each one starts is in the last table of `classes-and-homes.md`. Two lines change what you promise:
   - `refs: not covered — <why>` means broken references were not counted. Say so in the report's Scope, and have the checkers read the pointers in the docs the script does not reach.
   - `refs-scope: <k> of <n> doc(s)` means the reference check read only README, CONTRIBUTING and `docs/`. The pointers in the other docs are the checkers' to read.
4. **The files loaded every session** are the scan's `loaded:` lines. They cost tokens on every task, so they are reported on their own and weighted highest.
5. Verbatim overlap finds only a copied run of 14 or more words. Paraphrased duplication is found by reading, and is marked `read`.

With `--scan-only`: print the scan's output as it is, then `Next likely: /sparkle:docs-review` and stop. No agent, no branch, no report file.

## Carry in

`/sparkle:close` keeps the doc mismatches a task found in `.sparkle/roadmap/doc-drift.md`. They are this review's first findings.

The scan counts them: `drift: <open> open, <fixed> fixed, <dismissed> dismissed`. With no doc-drift copy the carry-in is empty and the report says `none`.

An entry is one bullet under `## Why it matters`: the doc and section, what the doc says, and what the code shows. An open entry has no `dismissed:` line under it. Each open entry goes to the checker whose group holds its doc (`CARRIED IN` in the dispatch). When its doc is outside the scope, or is a history doc the checkers do not read, the session opens the deciding file itself.

## Check

Each group of docs goes to `sparkle:docs-review-agent`, which opens the file that decides each claim and compares. The session does not do the agent's reading while it runs.

**Which docs.** Every doc the scan listed, except a doc whose role is `history`: it records what was true when it was written, so its claims are not wrong later. A history doc is not sent. It goes under Not checked, with the note `history doc`. Any other doc left out, for any reason, goes under Not checked with its reason.

**How they are grouped.** A group fits when `bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-measure.sh" --root <worktree> <the group's docs>` prints a `total` line of at most half the Sonnet budget. Read the budget as Scout does:

```
bash -c '. "$1"; mb_budget "$2" sonnet 400000 && echo "$MB_BUDGET"' _ "${CLAUDE_PLUGIN_ROOT}/scripts/lib/metadata-branch.sh" <worktree>
```

It is 400000 unless the project's config sets `context_budget_sonnet`, so a group is at most 200000 tokens. When the command fails, use 400000 and say so in Scope: it only sizes groups. Group by folder, keep the group count low, and when one does not fit, split it by folder and measure again. A single doc over the limit is its own group. The scan's `doc:` lines give the paths; the measure tool refuses a directory, so pass files.

Print one line before dispatching: `Docs check: <g> group(s), about <t> tokens of docs`. When there are more than five groups, add that a folder argument narrows the review.

**The dispatch.** At most five at once. Start the next group when one reports, and wait for every notification before Classify (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`). The agents only read, so groups never collide.

**Task tool call:**
```
- subagent_type: "sparkle:docs-review-agent"
- description: "SM · Docs check <group-slug>"
- prompt: [the template below]
```

`<group-slug>` is the group's main folder, lower-cased, each run of characters outside `a-z` and `0-9` turned to `-`, at most 40 characters, with `-2`, `-3` when a folder is split (`.` is `root`).

```
Check this group of docs against the code and against each other.

ROOT (read from here, absolute path): <the worktree>

DOCS:
<one repo-relative path per line>

PROJECT DOC RULES:
<what the project's own instructions say about these docs, or: none declared>

CARRIED IN:
<the open doc-drift entries that name one of these docs, word for word, or: none>

SCAN LINES:
<the scan's overlap, status, count, snapshot and unresolved lines that name one of these docs, or: none>
```

**What comes back.** Per group, lines in the agent's return format: `WRONG:`, `UNCHECKED:`, `CODE SUSPECT:`, and one `CHECKED:` line per doc (the format is in `agents/docs-review-agent.md` § Return Contract). A group that comes back without a `CHECKED:` line for a doc it was given leaves that doc unchecked: dispatch the group again once, and when the doc is still missing, list it under Not checked with the reason `checker did not report it`. A `WRONG:` line the session cannot confirm by opening the file it names is dropped.

A carried-in entry with no matching `WRONG:` line from a group that read its doc probably no longer holds. Open the deciding file once before treating it as fixed.

## Classify

The session does this, not an agent. Give every finding exactly one class, a severity, and a home (`${CLAUDE_PLUGIN_ROOT}/context/docs-review/classes-and-homes.md`).

- A scan line is a finding with basis `measured`. A `WRONG:` line and anything the session decides by reading is basis `read`. Never write "confirmed" or "reproduced" on a `read` finding (`## Proven or read` in the sweep rules).
- One fact that appears in three places is one decision with three findings. A scan line and a `WRONG:` line about the same doc and line are one finding.
- `CODE SUSPECT:` lines are not doc findings. They go in the report under the table and are not counted in it. They are what a person may pass to `/sparkle:build` or a bug hunt.
- `UNCHECKED:` lines are claims nobody could settle. They are listed under the table as well, and are not findings.
- An INFO-only observation is not a finding (`## Severity and INFO` in the sweep rules).

## The report

Write the report file with these headings, in this order:

```
# Docs review <date>
## Scope
## Findings
## Loaded every session
## Carried in
## Checked
## Not checked
## Decisions
## Scan before and after
```

- **Scope.** The folder or glob, the doc count and bytes, and the scan's `scan:` line verbatim. Add one line for each of: roles inferred rather than declared, `refs: not covered`, a budget default used, and uncommitted edits not seen.
- **Findings.** One table, `| # | class | doc | size | basis | severity | home |`. `basis` is `measured` or `read`. `class` is one name from `classes-and-homes.md`. Under the table, the `Code suspect:` list and the `Could not check:` list, one bullet each, copied from the agents' lines.
- **Loaded every session.** The scan's `loaded:` lines, copied.
- **Carried in.** Each `doc-drift.md` entry, `open` or `fixed`.
- **Checked.** One `- <path> — <n> claim(s) read, <m> wrong, <u> unchecked` bullet per doc, from the `CHECKED:` lines.
- **Not checked.** One `- <path> — <reason>` bullet per doc.
- **Decisions.** Empty until the decision loop fills it: one `### D<n>` per decision, with the commit it landed in.
- **Scan before and after.** The two `scan:` lines. The after line is added when the loop ends.

**Work out Not checked, do not type it.** Run
`bash "${CLAUDE_PLUGIN_ROOT}/scripts/docs-review-scan.sh" --coverage <report file> --root <worktree> [--scope <folder or glob>]`.
Every `coverage: missing <path>` line is a doc the scan listed that is in neither list: copy each under Not checked as it is, with the reason you know, then run it again. A `coverage: twice` or `coverage: unknown` line is a mistake in the lists: fix it. Carry on only on `coverage: PASS`. Exit 2 (no report, or an empty one) is a setup error, not a pass.

Then print the opening report, short: a table of findings by class with the doc, its size and the bytes a fix would recover; the loaded set with its per-session cost; what was not checked. The evidence stays in the file. Then start the decision loop.
