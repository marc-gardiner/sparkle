# Whole-repo sweeps, and futures inside Scout — design record (2026-11-17)

Written against `main` at `7f2b8cc8` (Sparkle 24.6.0) and kept as a dated record. Step and check
names are the ones in use since 24.7.0 (the names-not-numbers batch): Scout's steps are called by their
headings in `context/scout.md` (Trace, Measure, Approval), and build's steps by their names.

This record took up Phase 78, which was parked, in a smaller shape. It answers three questions Marc
asked on 2026-11-17. Marc ruled on its four ⚑ questions the same day (§ Marc's rulings). The
decisions below are built; `ROADMAP.md` § Ideas not scheduled holds what waits.

1. Do `/sparkle:bug-hunt` and `/sparkle:docs-review` earn a place as commands of their own?
2. Where else in Sparkle does the spirit of each one belong?
3. Futures probably does not earn a command. What is its role inside Sparkle, Scout above all?

## The short answer

| Lens | Its own command? | Its own agent? | Where else it goes |
|---|---|---|---|
| **Bug hunt** | Yes | Yes, one: the hunter | Its report is already a request Scout can size. A script checks its record. |
| **Docs review** | Yes | Yes, one, read-only: the claim checker (⚑ 1) | It works down the doc mismatches close already saves. |
| **Futures** | No | No | Scout reads the structure readings close already keeps, before it splits. |

Compared with Phase 78 as written on 2026-09-21:

| | Phase 78 | This design |
|---|---|---|
| Commands | 3 | 2 |
| Agents | 3 | 2 |
| Scanner ported from `futures-scan.py` (542 lines, Python) | yes | no |
| Waste-detector adapters (Knip, Vulture, cognitive complexity) | yes | no |
| A per-phase futures step in build | yes | no, it exists already |
| New scripts | not counted | 3, plus one new flag on an existing script |

## The tests each piece has to pass

Three rules already in the repo decide this. Each verdict below names the one it rests on.

- **The bar** (`ROADMAP.md` § The bar for new work). A new thing describes a failure seen in a
  real session. If Sparkle's own commands, scripts and agents can already do it, it gets no new
  command or agent.
- **Isolate** (`docs/guiding-principles.md` Lens 1). An agent exists because it takes more work
  off the session than it adds, not because a step is long.
- **Quality is proven by scripts** (`CLAUDE.md` § Rules that hold everywhere). A step that claims
  it ran leaves a record a script checks.

A fourth rule pulls the other way, and this design does not hide it. The queue's first rule
(2026-11-10) says new commands and agents wait in § Parked until a user or a real run asks for
them. Two commands and two agents go against it. The case for doing it anyway is the evidence
below, and Marc is the user asking.

## Bug hunt

### Verdict: a command and one agent

**The failure, seen in real sessions.**

- `ROADMAP.md` § Ready when, item 3, is "A bug hunt finds no HIGH". Sparkle's own readiness rests
  on a tool that is not in Sparkle. A team that installs the plugin cannot run that check.
- At least five hunts ran on Sparkle itself (2026-11-06 a to d, 2026-11-13). The last one proved 12 bugs
  with failing tests in code that had passed every existing check. One of them (BUG-301) defeated
  the red-then-green proof itself.
- Build's adversarial check cannot find these. It changes lines that exist in one phase's diff and
  asks whether a test notices. A missing check has no line to change. A hunt reads the whole repo
  for the check nobody wrote.

**Why an agent.** The 2026-11-13 hunt ran three hunters in parallel worktrees, and its report
says that wave found more than expected. A whole repo does not fit in one session under the 400,000-token
cap. Each hunter takes one area that does. That is independent, wide reading: the case Isolate
allows.

**Why not the adversarial verifier.** Different scope (the repo, not a diff), different proof (a
test that fails on the real code, not on a broken copy), and it must never touch production code.

### Shape

```
/sparkle:bug-hunt [ceiling] [scope]
        │
  1. Charter     the session: ceiling (not a quota), scope, can tests run, standing rules,
        │        the last hunt's "not swept" and "known not bugs" lists
  2. Aim         scripts: areas ranked by blast radius; mutation survivors and uncovered
        │        branches set the reading order; each area measured so it fits one session
  3. Hunt        bug-hunt-agent, one per area, in its own worktree, a few at a time:
        │        reads for the missing check, writes a gated failing test per bug
  4. Prove       the session: merges the tests onto sparkle/bug-hunt-<date>, runs them
        │        gate on (must fail) and gate off (suite must pass)
  5. Check       scripts/bug-hunt-guard.sh reads the record: exit 0 or the hunt is not done
        │
  6. Hand off    one remediation document + a PR of the gated tests
        │
        └──►  /sparkle:build "<the document>"   Scout sizes the fixes (exists today)
```

The hunt never fixes. Fixing is `/sparkle:build`, which already takes the document: rulings go
in one design task ahead of the fixes, each bug's test goes in `repro:`, and the fix task's first
red run is the un-gated test (proved on the Chronium run, 2026-11-15).

### What the script proves

`scripts/bug-hunt-guard.sh <record>`, shaped like `scripts/adversarial-guard.sh`: no override
flag, and a missing file is an error, not a pass. The session runs it, never the hunter.

| It checks | Why |
|---|---|
| Every finding listed as verified has a test file in the hunt's commit, a recorded failing run with the gate on, and a recorded passing run with the gate off | "Verified" means it ran and failed. Nothing else counts. |
| Code-read findings sit in their own list | A reading is never shown as proof. |
| The "not swept" list equals the chartered areas minus the swept ones | What was not looked at is worked out, not typed. |
| The summary's counts equal the findings; no INFO finding is counted | Marc's ruling: INFO is out. |
| Every ⚑ item carries a measured number | A ruling with no measurement gets the cautious answer by default. |
| The hunt branch changes only test files and the document | "The hunt never edits production code" becomes a check. |

It cannot prove the right files were read or that a severity is right. The report says so.

### Its spirit elsewhere

| Where | Idea | Verdict |
|---|---|---|
| **Scout** | A remediation document is a request. Rulings first, `repro:` per fix. | Exists. The document's fields are named to match. Nothing to build. |
| **Scout's measuring** | Size each hunt area with `scripts/scout-measure.sh`, so a hunter fits its budget the way a task does. | Build it. One reuse, no new script. |
| **The weekly mutation sweep** | One mutation mechanism. The hunt aims `scripts/mutation-sweep.sh` at the modules it names, and reads the newest weekly report when there is one. | Build it: a `--module` flag. Answers Phase 78's open question 1. |
| **The futures ledger** | Files that keep turning up in close-outs are read first. | Build it. One line in the aim step. |
| **Ready when, item 3** | The hunt that item asks for becomes a Sparkle command. | Reword to "no Blocker" (see Decided). |
| **Build's adversarial check** | Give it the defect-class list as probes for its edge-case tests. | Wait. It adds cost to every phase of every build. Trigger below. |
| **The learning PR** | A ratchet (a rule that makes the class impossible) per proven bug. | No wiring. A ratchet is a check in the project's CI, so the fix task builds it. It rides in the document beside the fix. |
| **`/sparkle:go`** | Suggest a hunt when nothing is in flight. | No. A hunt is costly and a person starts it. |

## Docs review

### Verdict: a command and one read-only agent

**The failure, seen in real sessions.**

- After 20.0.0 (2026-11-10) the docs no longer matched the code. The fix was a hand-written brief
  (`.untracked/docs-review-brief.md`) and a set of reviewers, each given a few doc files to check
  claim by claim. It worked, and none of it is in Sparkle.
- Marc's standing rule is a full docs pass on every major bump. That is a recurring job with no
  command.
- `/sparkle:close` saves each doc mismatch a task finds in `.sparkle/roadmap/doc-drift.md`.
  Nothing works that list down. It waits for a person to schedule it.
- The `documentation-accuracy` dimension counts broken paths and links per phase, and only the
  ones the change broke. A reference that was already broken is "not counted". Whether the prose
  still describes the code is checked for API work only. No one owns the rest.

**Two jobs, one command.** The personal skill fights duplication and rot (the same fact in three
places, history in a forward doc, bloat in files loaded every session). The 2026-11-10 review
fought inaccuracy (a claim the code no longer backs). A reader hits both as "the docs are wrong",
and both end the same way: one decision at a time, each fact moved to its one home.

**Why an agent, and why this one is ⚑.** Checking a claim means opening the file that decides it.
Sparkle's own guides are 781,165 bytes, about 195,000 tokens before any code is opened. All its
tracked Markdown is 3.3 MB. That does not fit one session. The 2026-11-10 review already split it
by doc file. But the personal skill runs with no agent today, on smaller doc sets. The agent is
the piece to cut if the surface is too much: without it the command still does the duplication
and rot half, from scripts.

The agent is read-only. It returns claims that are wrong (was, should be, the file that decides
it), claims it could not check, and places where the doc looks right and the code wrong. The
session applies fixes, because each one is a decision put to the human.

### Shape

```
/sparkle:docs-review [folder or glob]
        │
  1. Measure     scripts/docs-review-scan.sh: every doc and its size, the files loaded
        │        every session, shared 14-word runs, status marks in forward docs, stated
        │        counts that do not match, over-long index entries, broken references
  2. Carry in    the mismatches close already saved in .sparkle/roadmap/doc-drift.md
        │
  3. Check       docs-review-agent, one per group of docs sized to fit a session:
        │        each claim against the file that decides it
  4. Classify    the session: one class per finding, one home per fact (the skill's tables)
        │
  5. Report      a short table, then ONE decision per turn, biggest payoff first
        │
  6. Apply       on a yes: one commit per decision on sparkle/docs-review-<date>,
        │        the scan run again, then one PR
        └──►  a decision too big for a turn is printed as a /sparkle:build request
```

### What the script proves

`scripts/docs-review-scan.sh` is both the measurement and the proof.

- Every mechanical finding is its output, not the model's opinion.
- It runs before and after. The PR body carries both counts. A fix that breaks a pointer shows up
  in the second run.
- With `--coverage <report>` it checks that every doc it listed is in the report exactly once, as
  checked or as not checked. The "not read" list is worked out, not typed.

It cannot prove a claim check was right. Those findings are marked as read, not measured.

### Its spirit elsewhere

| Where | Idea | Verdict |
|---|---|---|
| **Close** | The saved mismatches in `doc-drift.md` are the review's first findings. A fixed one is marked fixed in the file, with its text kept. | Build it. It closes a loop that is open today. |
| **`documentation-accuracy`** | Run `scripts/doc-accuracy.sh` over every doc, to count what the per-phase reading skips. | Build it, as the scan's broken-reference check. No second parser. |
| **Sparkle's own session files** | The files loaded every session include the project's `CLAUDE.md`, the rules index and `profile.md`. Report their size. | Build it. It is the scan's "loaded every session" list. |
| **This repo** | Phase 94 (Sparkle's own docs) and the major-bump docs pass get a command. This repo has no `.sparkle/`. | Needs ⚑ 2, which Marc ruled yes. |
| **Scout** | Add the docs that name a task's files to the task's trace, so the doc changes with the code. | Wait. Trigger below. |
| **The learning PR** | A review's standing rule ("one home per fact") becomes a proposed rule. | Wait. For now the review prints it and the human adds it. |

## Futures

### Verdict: no command, no agent, no scanner port

`/futures` has five outputs. Sparkle has grown four of them since Phase 78 was written.

| What `futures-scan.py` reports | In Sparkle today |
|---|---|
| Scope of the change | Scout measures every task (`scripts/scout-measure.sh`). |
| Test gaps: a changed file no test names | `scripts/testability-scan.sh`, a per-phase reading. |
| Structure: large files, import fan-out, TODOs | `scripts/structure-scan.sh`: per phase (`--per-file`), and repo-wide at every close. |
| A 0 to 100 health number | Ruled out. Phase 87 allows no composite score. |
| Guardrail: deleted tests, added skips, always-pass assertions | **Nothing.** See Waiting on evidence. |

The model half, the plain "why this is worth doing", exists too. `/sparkle:reflect` writes
structural observations as future costs, and close promotes them to the roadmap as proposed
items. Phase 78's per-phase futures step is the `readability-complexity` reading, built later.

So a futures command would re-print what close already records. The waste detectors go the way
`docs/not-doing.md` sent CRAP and duplication tools: they measure function-level shape, which
feeds no reading Sparkle acts on.

### Its role: Scout reads what close writes

There is an open loop today.

```
 close ──► futures-ledger.md        (one row per closed task: sizes, imports, hotspots)
       ──► roadmap/<item>.md        (status: proposed, when a trend crosses a threshold
                                     or a reflection names a future cost)
                    │
                    ▼
              a person, some day     ◄── the only reader

 Scout ──► splits the next request  ◄── never sees either file
```

Scout's agent is already told to cut a "make room" refactor task when a change would be bolted
onto a shape that resists it. It makes that call from the code alone. It does not know that a
file has been touched by three close-outs running, or that an item to split it has sat proposed
for a month. The moment a task is about to change that file is the cheapest time to fix it.
That is Kent Beck's "make the change easy, then make the easy change", and it is the futures idea.

**What to build.** One script and two small hooks into Scout, the same pattern as
`scripts/scout-misses.sh` (the scouting report).

| Where in Scout | What happens |
|---|---|
| Trace, before the agent | `scripts/scout-structure.sh --ref <metadata_branch>` prints a short structure report: files in a hotspot streak, open proposed items from crossings and observations, each with its reading. It prints nothing when there is no ledger. The instructions travel with the data, as in the scouting report. |
| The agent | For each strained file a task will change, it either cuts a make-room task ahead of it, or says in one line why not. |
| Measure, after measuring | `scripts/scout-structure.sh <file>...` prints a line for each of the task's files that is over a limit now or in a streak. Limits come from `structure-scan.sh` and `futures-ledger.sh`. No third copy. |
| Approval | A marked block under the graph, like the dropped quality steps block. |

```
STRUCTURE — files this plan changes that are already strained (a reading, not a gate)

| task        | file                     | reading                                    | Scout's call                         |
|-------------|--------------------------|--------------------------------------------|--------------------------------------|
| add-export  | src/reports/builder.ts   | 640 lines (limit 500); 3 close-outs running | make room first: split-report-builder |
| fix-totals  | src/reports/builder.ts   | same                                       | not split: adds one guard clause     |
```

With none, the block is not printed. It never fails the graph and never forces a question: a
one-task graph is still saved silently. That keeps the ledger's own rule, "gate the guardrails,
advise the plan". No graph field is added, so no `.sparkle/` file changes format.

**Honest limit.** No real run has yet shown a task bolted onto a strained file. The case rests on
the open loop above. The first project with three or more ledger rows is the test, and the
block's "Scout's call" column is what to read then.

### Its spirit elsewhere

| Where | Idea | Verdict |
|---|---|---|
| **Close, reflect** | The ledger, the thresholds, the promoted observations. | Exist. No change. |
| **Build** | The per-phase structure reading. | Exists (`readability-complexity`). |
| **Bug hunt** | Hotspot files are read first. | Build it (above). |
| **The commit gate** | The scanner's guardrail: a test deleted, skipped or made always-pass. | Wait. Trigger below. |
| **A plan on demand** | "What structure work is worth doing?" | The roadmap's proposed items already answer it. |

## Marc's rulings

Four calls were Marc's. Each had a recommendation and the number behind it. Marc ruled on all four on
2026-11-17: yes to each, as recommended. They are decisions now.

| # | Question | Recommendation | The measurement | Marc's ruling (2026-11-17) |
|---|---|---|---|---|
| ⚑ 1 | Does docs review get an agent? | Yes, read-only. Cut it first if two agents is one too many. | Sparkle's guides: 781,165 bytes, about 195,000 tokens, before any code. All tracked Markdown: 3.3 MB. The 2026-11-10 review split by doc file. | **Yes.** One read-only agent, `docs-review-agent`. |
| ⚑ 2 | Do the two commands run in a repo with no `.sparkle/`? | Yes. They read the repo, not Sparkle's state. Exempt them from the version check as `ignite` and `doctor` are. | Without it neither runs on this repo, so the personal skills cannot be retired and Phase 94 gets no command. It also lets a new team try a hunt before `/sparkle:ignite`. | **Yes.** Both are exempt from the version check, as `ignite` and `doctor` are. |
| ⚑ 3 | Is the hunt's remediation document tracked? | Yes, where the project has `.sparkle/`: committed on the hunt branch under `.sparkle/bug-hunt/`. This reverses "reports are untracked" (2026-09-21) for this one file. | A fix task runs in its own worktree, and `.untracked/` is not in a worktree. A fresh clone and the next hunt both need the "not swept" and "known not bugs" lists. With no `.sparkle/`, it goes where the project keeps plans, as the skill does today. | **Yes.** Where the project has `.sparkle/`, it is committed on the hunt branch under `.sparkle/bug-hunt/`. With no `.sparkle/`, it goes where the project keeps plans. This reverses "reports are untracked" for this one file. |
| ⚑ 4 | When do the personal skills retire? | `bug-hunt` and `/docs-review` after each Sparkle command has done one real run on a real repo. `/futures` stays: it has no Sparkle twin and still serves repos without Sparkle. | Two copies drift. One real run each is the proof the port lost nothing. | **After one real run each.** `bug-hunt` and `/docs-review` retire once each Sparkle command has done one real run on a real repo. `/futures` stays. Retiring them is Marc's to do, not this batch's. |

## Decided

Kept from 2026-09-21 unless marked.

- **Names.** `/sparkle:bug-hunt` and `/sparkle:docs-review`. No subcommands, no umbrella command.
- **Severity is the existing scale** (`taxonomy://FINDING_SEVERITY`). CRITICAL and HIGH are
  Blocker, MEDIUM is Major, LOW is Minor. For a sweep, Blocker means "fix before the next
  release". Ready when, item 3, becomes "A bug hunt finds no Blocker".
- **INFO is out** (Marc, 2026-11-13). Not counted, not ⚑, not in the fix order. *Changed from the
  old text.*
- **The hunt never fixes.** Now a check, not only a rule.
- **Port each skill as it stands on the day**, not as it stood on 2026-09-21.
- **A person starts both.** `disable-model-invocation: true`, like `ignite`, `c4` and `doctor`, so
  `/sparkle:go` does not run them and their descriptions stay out of the model's skill list.
- **Their own branches.** `sparkle/bug-hunt-<date>` and `sparkle/docs-review-<date>`. `sparkle`
  is not a task type, so the commit hook never mistakes one for a task. *Changed from
  `chore/bug-hunt-<date>`.*
- **Agents.** `bug-hunt-agent`, shape `mutate`, a half-fit like the adversarial verifier: it
  writes tests and nothing else. `docs-review-agent`, shape `verify`. Different tool grants are
  why they are two agents and not one.
- **No `/sparkle:futures`, no futures agent, no scanner port, no waste detectors.** *Changed.*
  Each gets a row in `docs/not-doing.md`.
- **One home for the shared rules.** A file, a place, evidence, proven or read, and a worked-out
  "not looked at" list: one short context file both commands load, not a folder.

## Waiting on evidence

Each is one line in `ROADMAP.md` § Ideas not scheduled, with the session that would open it.

| Idea | Opens when |
|---|---|
| The commit gate refuses a phase that deleted a test, added a skip or wrote an always-pass assertion. It is the one part of the futures scanner nothing in Sparkle does. | A real run reaches green by silencing a test. |
| Build's adversarial check uses the hunt's defect classes as probes. | A hunt proves a bug in a file a closed task built, in a class on the list. |
| A hunt names the closed task that built each bug's file, so escapes can be counted per quality step. | The idea above needs its first number. |
| Docs that name a task's files join Scout's trace. | `doc-drift.md` grows faster than reviews clear it. |
| A sweep proposes its standing rule on the learning PR. | A human accepts a review's rule by hand twice. |
| Scout's structure block gets a gate: every strained file has a call. | A real graph shows a strained file with no call. |

## What this design does not prove

- That a hunter finds more than a person with the personal skill does. The first real run is the
  comparison.
- That the structure block changes a split. See the honest limit above.
- That two more commands help adoption. They add to the slash menu a newcomer reads. The offset
  is that a hunt needs no setup (⚑ 2), which makes it a first thing to try.

## What was built, and where it differs from the sketch

The two commands, two agents and three scripts shipped as drawn, with these choices made while writing
the exact contracts:

- **Names.** `/sparkle:bug-hunt` and `/sparkle:docs-review`, one `description:` line each, both with
  `disable-model-invocation: true`. The agents are `bug-hunt-agent` (Opus, high, shape `mutate`, filed
  as a half-fit beside the adversarial verifier) and `docs-review-agent` (Sonnet, medium, shape
  `verify`, no `Write` or `Edit`). The scripts are `scripts/bug-hunt-guard.sh`,
  `scripts/docs-review-scan.sh` and `scripts/scout-structure.sh`. `scripts/mutation-sweep.sh` gained
  `--module <dir>`, and `scripts/doc-accuracy.sh` gained `--all`.
- **The proof is a recorded run.** `hooks/test-run-record.sh` now records a run on
  `sparkle/bug-hunt-<date>` under the slug `bug-hunt-<date>`, and keeps a leading `NAME=value` word, so
  the guard can tell the gate-on run from the gate-off one. A runner the hook does not recognise cannot
  prove anything, so every finding stays code-read.
- **The hunt document.** `.sparkle/bug-hunt/bug-hunt-<date>.md` is a new folder in the Work-Specific
  bucket. No existing `.sparkle/` file changed format. With no `.sparkle/`, the document goes in the
  first of `docs/plans/`, `docs/plan/`, `plans/`, `notes/` that exists, else `docs/plans/`.
- **The review report** is a working file at `<git common dir>/sparkle-sweeps/docs-review-<date>.md`,
  never committed, with or without `.sparkle/`.
- **`doc-drift.md`.** A fixed entry keeps its text and gains
  `dismissed: fixed by /sparkle:docs-review <date>`, which reuses the existing mark, so no format
  changed.
- **Shared rules** live in one file, `context/sweep-findings.md`, and both commands load it.
- **Hunt areas and doc groups are sized** with `scripts/scout-measure.sh`, at most half the model's
  context budget, as Scout sizes a task.
