# The bug hunt flow

What `/sparkle:bug-hunt` does after its entry: six steps, in order. Charter, Aim, Hunt, Prove, Check,
Hand off. The session does every step except the reading and test writing in Hunt, which the
`bug-hunt-agent` does, one per area.

```
Charter   the session: ceiling, scope, can tests run and be recorded, the project's rules,
   │      the last hunt's "not swept" and "known not bugs" lists
Aim       areas measured to fit a session and ranked by blast radius; hot files and mutation
   │      survivors set the reading order
Hunt      bug-hunt-agent, one per area, in its own worktree, three at a time: reads for the
   │      missing check, writes a gated failing test per bug it can prove
Prove     the session merges the tests onto sparkle/bug-hunt-<date> and runs them twice:
   │      gate on (they must fail), gate off (the suite must pass)
Check     scripts/bug-hunt-guard.sh reads the record: exit 0, or the hunt is not done
   │
Hand off  one PR of the gated tests and the remediation document, and the fix request
```

The hunt finds and proves. It never fixes: fixing is `/sparkle:build "<the remediation document>"`, which
Scout already sizes. A hunt that starts fixing loses the proof it just made, and half its findings end up
half-fixed.

The hunt is done when all of these exist: gated repro tests committed on the hunt branch and run both
ways, one remediation document, an honest split between verified and code-read findings, a worked-out
list of what was not swept, and the decision items batched into one list. Chat output alone is not done.

The rules every finding follows are in `${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md`: a finding names a file and a place and carries
its evidence (§ A finding names a file and a place, § A finding carries its evidence), proven or read
stay apart (§ Proven or read), what was not looked at is worked out (§ What was not looked at), the
count is honest (§ The honest count), and INFO is out (§ Severity and INFO).

## Names

| Thing | Name |
|---|---|
| `<date>` | `date -u +%Y-%m-%d`. A second run on the same day uses `<date>-2`, then `-3`: the first n for which neither the local nor the origin branch exists |
| Hunt branch, worktree | `sparkle/bug-hunt-<date>`, `<worktree_root>/sparkle-bug-hunt-<date>` |
| Hunter branch, worktree | `sparkle/bug-hunt-<date>-<area-slug>`, `<worktree_root>/sparkle-bug-hunt-<date>-<area-slug>` |
| `<area-slug>` | the area lower-cased, each run of characters outside `a-z0-9` turned into one `-`, trimmed of leading and trailing `-`, at most 40 characters; `.` is `root` |
| `<worktree_root>` | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh "$(pwd)" [<metadata_branch>]`. It works with no `.sparkle/`. Pass the metadata branch only when the project has one |
| Gate variable | `<PROJECT>_BUGHUNT`: the main checkout's folder name upper-cased, each run of other characters turned into `_`, with `P` in front when it starts with a digit. It matches `^[A-Z][A-Z0-9_]*_BUGHUNT$` |
| The document | with `.sparkle/`: `.sparkle/bug-hunt/bug-hunt-<date>.md`. Without: `<plans folder>/bug-hunt-<date>.md`, the first of `docs/plans/`, `docs/plan/`, `plans/`, `notes/` that exists, else `docs/plans/`, created. Committed on the hunt branch |
| Branch base | `origin/<pr_target>`, from `.sparkle/sparkle-config.md`; with no config, the branch `git symbolic-ref --short refs/remotes/origin/HEAD` names |

`git worktree add -b <branch> <path> <base>` makes each worktree: `scripts/worktree-setup.sh` refuses a
branch that is not a task branch, and `sparkle` is not a task type. The command never deletes a
worktree. It leaves them and names them in the hand-off.

With neither a config nor `origin/HEAD`, stop:

```
origin/HEAD is not set. [NO DEFAULT BRANCH]
Fix: run git remote set-head origin --auto
```

## Charter

Parse the arguments first and ask only for what they do not give.

1. **The ceiling** is a whole number, the most findings the hunt reports. It is a ceiling on effort,
   not a quota: say in one line that the hunt reports what it finds, and write it down at the start,
   because at the end it separates a trusted report from an inflated one. No number given means
   `CEILING: none`.
2. **The scope** is a folder, a glob, or a short list of areas. None given means the whole repo.
3. **Can tests run, and can a run be recorded?** Find the project's test command (`.sparkle/profile.md`
   § Commands § Test when it exists; else its own docs and build files) and check what it needs: a
   database, a container, a service. Check, do not assume. A harness the person can start (Docker, a
   local stack) is worth asking for, because it turns code-read findings into verified ones. Then check
   that the runner is one `hooks/test-run-record.sh` records (its header lists them: the common test
   runners, and the commands the profile names). The proof of a verified finding is that record. A
   runner it does not record leaves every finding code-read: say so now.
4. **The project's standing rules.** Read its `CLAUDE.md`, `AGENTS.md` and contributing docs for
   branch and commit rules, the test framework and assertion style, how to run the suite, known traps,
   and ratified decisions. A deliberate design choice filed as a bug is noise, and filing it twice
   costs trust in the whole list.
5. **The last hunt.** Run `git fetch origin --prune`, then read the newest `bug-hunt-*.md` under
   `.sparkle/bug-hunt/` (or the plans folder) on `origin/<pr_target>`: list the folder with
   `git ls-tree --name-only origin/<pr_target> <folder>/` and read it with
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh origin/<pr_target> <path>`. Its `NOT SWEPT:` lines say where to
   start. Its `KNOWN NOT BUG:` lines are never filed again.

## Aim

Do not read the repo front to back. Split it into areas, measure each, and spend the hunt top down.

**Partition.** Take the tracked files in scope (`git ls-files`), leaving out tests, docs, and
vendored, generated or build-output code. Group them into areas by folder. An area holds the files in
its folder and in each subfolder that is not an area of its own; `.` is the files of the root only.
`AREAS CHARTERED` is the whole partition. A folder left out as vendored or generated is named in the
document's "Left out of the partition" section with its reason.

**Measure.** An area fits when its tokens are at most half the Opus context budget (a hunter reads
more than the area: its tests, its callers, the repo-wide searches). Read the budget the way Scout's
gate does:

```bash
ROOT=$(git rev-parse --show-toplevel); . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/metadata-branch.sh"; mb_budget "$ROOT" opus 400000 && echo "$MB_BUDGET"
```

It prints the budget (400000 when nothing sets one, so 200000 is the half). On a non-zero exit print
`$MB_WHY` and stop. Measure an area with
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-measure.sh --root <repo> $(git ls-files -- <area>)`, less the files of any
child area, and never a bare directory (the script refuses one); the `total` line's first number is the area's tokens. For a long file list, run it
in batches and add the totals. An area that does not fit is split by subfolder and measured again.
A leaf folder that still does not fit is not swept: it is a `NOT SWEPT` line saying `too large for one
session (<n> tokens)`, and the summary tells the person to narrow the scope.

**Rank by blast radius.** List the areas by what a defect there costs:

1. Money and inventory: anything that creates, moves, refunds, discounts or reserves a scarce thing.
2. Deletion, anonymization and cascades: irreversible operations and the dependents they miss.
3. Isolation and authorization: tenancy scoping, ownership checks, row filters.
4. Concurrency, idempotency and retries: a claim, a lock, a replay, a retry count.
5. Time: time zones, day boundaries, expiry, deadlines, scheduled jobs.
6. State machines: status guards, lifecycle transitions, "is this still live" checks.
7. The wire contract: fields accepted and never enforced, response shapes, error codes.
8. Batch and background jobs: per-item isolation, partial failure, orphan rows.

Files that are large, recently changed, or hand-written among generated ones yield most. Dormant
reference code with heavy existing coverage yields least: say so and skip it. Then say in one line each
which areas the hunt will sweep and which it will not, and why. The reasons become the `NOT SWEPT:`
lines, written now while they are fresh. Sweep in rank order, up to the ceiling.

With `--plan`, print the ceiling, the scope, whether the proof can be recorded, the last hunt's lists,
and the ranked areas with their tokens and the sweep decision, then stop. Nothing ran, nothing was
written.

**Hot files and mutation** set the reading order inside an area. Neither produces a finding.

- **Hot files.** In a project with `.sparkle/`, run
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/scout-structure.sh --ref <metadata_branch>` (the metadata branch is in
  `.sparkle/sparkle-config.md`). Each `structure:` and `item:` line names a file that close-outs marked as
  strained: it is read first, and the line goes to the hunter of its area. The script prints nothing
  when there is no ledger. With no `.sparkle/`, skip the call: there is no ledger.
- **Mutation, on at most three areas**, the highest-ranked swept ones. Run it in a detached worktree
  of its own, cut from the branch base, so a mutation tool's leftovers can never reach the proof
  commit: `git worktree add --detach <worktree_root>/sparkle-bug-hunt-<date>-mutation <base>`. Then run
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/mutation-sweep.sh --module <area> <that worktree>`. Its first line is
  `sweep: module <area> (named with --module)`; its `survivor:` lines go to the hunter of that area. A line
  `sweep: not covered — <why>` is recorded as `not run: <why>`, and so is a missing tool or
  `--no-mutation` (`not run: --no-mutation`). A skip is never silent. Do not install a tool for it.
  When a weekly reading exists, `bash ${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh origin/sparkle-readings readings/test-effectiveness.tsv`
  prints it: the module sits in the parentheses of the last line's score field. Use it as a pointer to a
  module the sweep already scored.

Coverage, read sideways, also sets the order: sort the high-blast-radius files by uncovered branch
with the project's own coverage command, if it has one. Ignore the headline percentage.
`${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/tooling.md` says what these tools can and cannot do.

## Hunt

**Set up.** Make the hunt branch and its worktree from the base with `git worktree add --no-track -b`. In that worktree write the gate file
for the project's test framework (`${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/repro-gating.md` has the forms), under the
test folder, and commit it alone: `test: bug hunt gate`. Every hunter's worktree is cut from this
branch, so the gate file is already in each and no two hunters write it. A framework whose gate is
inline in each test has no gate file: say `GATE FILE: none` in the dispatch.

A fresh worktree has no installed dependencies. Run the project's install command in the hunt worktree
before the first test run (`.sparkle/profile.md` § Commands when it exists; else the project's own docs).
Each hunter's worktree and the mutation worktree are cut fresh too: the hunter is told in the dispatch to
install first, and a failed install makes that area `NOT SWEPT` with the reason and the mutation run
`not run: <why>`. When the install fails in the hunt worktree, no run can be recorded and every finding
stays code-read.

**Dispatch.** One hunter per swept area, three at once, in ONE assistant message, then wait until all
three have finished before the next three (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md` § Parallelism).
Stop starting new hunters when the candidates already returned reach the ceiling. Make each hunter's
worktree first:
`git worktree add --no-track -b sparkle/bug-hunt-<date>-<area-slug> <worktree_root>/sparkle-bug-hunt-<date>-<area-slug> sparkle/bug-hunt-<date>`.

```
- subagent_type: "sparkle:bug-hunt-agent"
- description: "OH · Bug hunt <area-slug>"
- prompt: the variable context only, as the template below
```

```
You are hunting ONE area of this repository for bugs.

AREA: <area>   (slug: <area-slug>)
WORKTREE (write ALL files here, absolute paths only): <the hunter's worktree>
GATE: <PROJECT>_BUGHUNT
GATE FILE: <path in the worktree> | none
INSTALL: <the project's install command>, run it in your worktree first
TEST COMMAND: <the project's test command>; one test by name: <how>
BUG IDS: BUG-<a> to BUG-<b>        (50 per area, in order: area 1 gets 1 to 50, area 2 gets 51 to 100)
CEILING: <n> | none
HOT FILES: <the structure: and item: files in this area> | none
MUTATION: <the survivor: lines for this area> | none
STANDING RULES: <what the project's rules say about tests, traps and decided design>
KNOWN NOT BUGS: <the last hunt's lines> | none
```

No `model:` goes in a dispatch: the agent's own file sets it. Each hunter returns, per area, `AREA SWEPT`
or `AREA NOT SWEPT`, one `FINDING` block per candidate with `Status: candidate`, and `KNOWN NOT BUG:`
lines.

**Collect.** For each returned area, list what its worktree changed (`git status --porcelain`). Commit
only test files, judged by the guard's own rule (`. "${CLAUDE_PLUGIN_ROOT}/scripts/lib/source-files.sh"; is_test <path>`).
A changed production or config file is not committed and is not part of any proof: say so in the
hand-off. Commit through the Bash tool, then merge the area branch into the hunt branch in the hunt
worktree. Test files are named per area, so merges do not collide.

**Follow up on a shape.** When a returned finding names a shape (a fix on one branch and not its
sibling, a list copied into several files) and the hunter's report does not say it searched the repo for
it, search once yourself. Record each hit as a code-read candidate with a suggested test. One instance
is a prompt to search for the rest.

**Triage.** Check each candidate against the rules in `context/sweep-findings.md`. Severity follows
`${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/bug-classes.md` § Severity by impact; a severity the evidence does not
support is lowered. Drop a candidate whose `Failure` is not concrete inputs and a wrong outcome. A
decision item (a fix that changes contract or product behaviour) is a ruling, not yours to take: batch
all of them, each with the number that decides it. If the number is not in the finding, measure it now:
you have the repo open and the context loaded, and "needs an audit first" hands the most expensive
person in the loop a job you are better placed to do. If more candidates remain than the ceiling,
keep the highest severity, then the highest blast-radius rank, and name the rest under "Held back by
the ceiling" in the document, with no `FINDING` block.

## Prove

The session proves the tests, never a hunter. Two runs, each one Bash command so
`hooks/test-run-record.sh` records it: no `;`, no `|`, no `||`; `&&` is allowed. Keep the whole command under 300
characters, and put the gate assignment first after `&&`:

```
cd <hunt worktree> && <GATE>=1 <runner and filter>      # gate on: expected exit non-zero
cd <hunt worktree> && <runner, full suite>               # gate off: expected exit 0
```

Both runs are on one commit: the hunt branch with every test merged, nothing else, tree clean.

1. **Gate on.** Read the runner's own output, not only the exit code. Each candidate's test must be among
   the failures, failing for the stated reason. Copy that failure line into its `Gate on: fail (...)`
   line. A test that passed means the behaviour is correct: drop the candidate as a `KNOWN NOT BUG:`
   with the reason. A test that failed for another reason (a bad fixture, a missing dependency, a
   compile error) is fixed and the run repeated, or the candidate becomes code-read.
2. **Check the record.** After the first gate-on run, read the last line of
   `<git common dir>/sparkle-test-runs.log`. It must carry the slug `bug-hunt-<date>`. If nothing was
   recorded, the runner is one the hook does not know: no finding can be verified. Every candidate becomes
   code-read, keeps its draft test named in its `Suggested test:` line ("draft at <file>, not proven by a
   recorded run"), and the summary says why.
3. **Gate off.** The normal suite runs and passes, the repros skipped. A suite that already fails
   with the gate off on the unchanged base is red before the hunt: stop and say so, because nothing can
   be proven on a red suite. A failure caused by a test that is not gated is fixed in that test.
4. **Statuses.** A candidate whose test failed for the stated reason is `verified`: its block gets
   `Repro: <test file> — <test name>`, `Gate on: fail (<the failure line>)` and `Gate off: pass`. Every
   other candidate is `code-read`, with a `Suggested test:` line and none of those three. Never move a
   code-read finding into the verified list.

Editing a test after a run changes the code, so the runs after the last edit are the ones that count.
`PROOF COMMIT` is `git rev-parse HEAD` of the hunt worktree after the last run, with the tree clean.

Then write the document (`${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/remediation-template.md`) and commit it alone, after the proof
commit. The `COUNTS` line is the tally of the blocks. `AREAS SWEPT` holds an area only when its hunter
returned `AREA SWEPT`.

## Check

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/bug-hunt-guard.sh --root <hunt worktree> --base origin/<pr_target> <the document>
```

It prints one line per check and a verdict, and exits 0 (PASS), 1 (FAIL) or 2 (usage). It has no
override flag. The session runs it, never a hunter. On exit 1, read each `FAIL` line: it names the
finding or the check. Fix the record (edit the document and commit it) or the proof (a new proof
commit, then both runs again) and run it again. On exit 2 correct the invocation. A hunt whose guard
does not exit 0 is not done: say which check fails and stop with the branch kept.

The guard cannot prove that the right files were read, that a severity is right, or that a repro asserts
the invariant and not one fix. The hand-off says so.

## Hand off

1. **Push** the hunt branch with the Bash tool.
2. **Open one PR** to `pr_target`: title `test: bug hunt <date> (<v> verified, <r> code-read)` (the
   project's scope rules in `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § Titles apply), label
   `sparkle:bug-hunt` provisioned first (`gh label create "sparkle:bug-hunt" --color b60205 --description "Sparkle: whole-repo bug hunt"`,
   safe to repeat), body per `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § The PR body: Intent in plain words
   (the PR adds tests that prove <v> bugs and a fix plan, changes no production code, and the tests are
   skipped by default), the Story as beats, and under Verification the counts, the guard's verdict, both
   runs, what was not swept, and what the guard cannot prove. Write the body to
   `<git common dir>/sparkle-sweeps/bug-hunt-<date>-pr.md`, check it with
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/pr-body-guard.sh <body file>`, then `gh pr create`. With no remote or no
   `gh`, print the branch and the body file and say the PR was not opened.
3. **Print the summary:** the counts by severity, the top three by blast radius in one line each, the
   decision items as one list, the exact command that runs the repros with the gate on, and the
   worktrees left behind.
4. **Print the fix request** last, as the display's footer. Before it say that a fix task un-gates each
   repro as it goes, so today's proof becomes tomorrow's regression test, and print "Merge the hunt PR
   first: the fix task is cut from the PR target, and the document is on the hunt branch until then."

```
Next likely: /sparkle:build "Fix the bugs in <document path>: put its decision items in one design task first, name each bug's test in repro:, and follow its fix order"
```

## Rules that keep the report trustworthy

- **Verified means a recorded run failed for the stated reason, then the normal run passed.** Nothing
  else counts.
- **Concrete inputs or it is not a finding.** "Might overflow" is a hunch.
- **The hunt branch changes test files and the document, nothing else.** The guard checks it.
- **Ratified decisions are not bugs.** They are `KNOWN NOT BUG:` lines, so the next hunt does not file
  them.
- **Say what was not looked at.** An honest gap list is worth more than five padded Minors.
- **No override.** A guard that does not pass means the hunt is not done.
