# The remediation document

One file. It is the hunt's record and the fix session's only required input, so it stands alone: the
fixer has none of the hunt's conversation. `scripts/bug-hunt-guard.sh` reads its key lines, and
`/sparkle:build "<the document>"` reads the rest, so both audiences are served by one file and one
format.

Where it is saved, per `${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/flow.md` § Names: `.sparkle/bug-hunt/bug-hunt-<date>.md` in a project
with `.sparkle/`, otherwise `<plans folder>/bug-hunt-<date>.md`. It is committed on the hunt branch
after the proof commit. Do not hand-add it to an index that someone keeps by hand: only a generated
index.

## The format the guard reads

The guard reads lines that start with a key, anywhere in the file, and ignores everything else. A
value may continue on following lines that start with two spaces. A finding block ends at a blank
line. No free-text line starts with one of the keys below.

Header keys, once each, at the top:

```
HUNT: <date>
GATE: <PROJECT>_BUGHUNT
CEILING: <n> | none
SCOPE: <text>
PROOF COMMIT: <full 40-character sha>
AREAS CHARTERED: <area>; <area>; ...
AREAS SWEPT: <area>; <area>; ...
COUNTS: verified=<v> code-read=<r> blocker=<a> major=<b> minor=<c> decisions=<d>
```

Repeated keys, one line each, in their own sections:

```
NOT SWEPT: <area> — <why>
KNOWN NOT BUG: <what> — <why>
```

- An area is a repo-relative folder without a trailing slash (`.` is the files of the root). It
  contains no `;` and no ` — `.
- `AREAS CHARTERED` lists every area the scope was split into, the whole partition and not only the
  ones swept. `NOT SWEPT` is that list minus `AREAS SWEPT`, one line per area, each with a reason.
- `COUNTS`: `blocker`, `major` and `minor` count every finding, verified and code-read. `decisions`
  counts the findings with a `Decision:` line. There is no INFO anywhere: an INFO item is a
  `KNOWN NOT BUG:` line.
- `PROOF COMMIT` is the commit the gate-on and gate-off runs were made on: every gated test merged
  and nothing else. The document is committed after it.

One block per finding:

```
FINDING: BUG-<n>
Title: <one line stating the wrong behaviour>
Severity: Blocker | Major | Minor
Status: verified | code-read
Area: <area>
Where: <file> — <symbol>
Failure: <concrete inputs, then the wrong outcome>
Repro: <test file> — <test name>                          (verified only)
Gate on: fail (<the runner's own failure line>)           (verified only)
Gate off: pass                                            (verified only)
Suggested test: <what to write>                           (code-read only)
Fix: <specific enough to implement>
Ratchet: <the rule that would keep this class out>        (optional)
Decision: <the question> | Measured: <the number and what it counts>   (decision items only)
```

`n` is a whole number, unique in the record. Required on every block: `Severity`, `Status`, `Area`,
`Where`, `Failure` and `Fix`. A code-read block carries no `Repro`, `Gate on` or `Gate off` line. A
`Decision:` line carries a measured number: it has `| Measured:` followed by text with a digit.

## The skeleton

````markdown
# Bug hunt <date>

HUNT: <date>
GATE: <PROJECT>_BUGHUNT
CEILING: <n> | none
SCOPE: <text>
PROOF COMMIT: <sha>
AREAS CHARTERED: <area>; <area>
AREAS SWEPT: <area>
COUNTS: verified=<v> code-read=<r> blocker=<a> major=<b> minor=<c> decisions=<d>

**Purpose.** A single instruction file for a fix session. Each finding has a severity, exact code
anchors, the failure, and the fix. The verified ones have a failing repro test committed on branch
`<hunt branch>` at `<PROOF COMMIT>`. The code-read ones carry a suggested test.

**The count.** <The ask, then the result: "ceiling <n>, an effort ceiling and not a quota. The hunt
found <v+r> findings: <v> verified by a failing test (<a> Blocker, <b> Major, <c> Minor in all) and
<r> read from code only." Say why the number is where it is: a heavily reviewed area, no harness, a
narrow scope.>

## How the hunt was aimed

Mutation: <module> — <score>, <k> survivor(s) | not run: <why>
Hot files: <the files read first and why> | none

## How to run the repros

- Branch: `<hunt branch>` (cut from `<base>`, proof commit `<sha>`). Files:
  - `<gate file>` (the gate)
  - `<repro file>` (BUG-<n>, BUG-<n>)
- The repros assert the correct behaviour, so they fail while a bug stands. They are skipped unless
  `<GATE>=1`, so the normal suite stays green.

```bash
<GATE>=1 <the exact command for a gate-on run>
<the exact command for the normal run>
```

Per fix: run the bug's repro with the gate on and watch it fail, apply the fix, watch it pass, remove
the gate from that test only so it stays as a regression test, then run the neighbouring suites.

## Rulings needed first

- BUG-<n>: <the question> | Measured: <the number>

## Fix order

1. BUG-<n>, BUG-<n>: <why first: a shared fix, a prerequisite, the widest blast radius>
2. ...

Name where one fix makes another path start failing (a new cap breaks a caller that exceeded it):
those ship together.

## Verified findings

FINDING: BUG-<n>
...

## Code-read findings

FINDING: BUG-<n>
...

## Not swept

NOT SWEPT: <area> — <why>

## Known not bugs

KNOWN NOT BUG: <what> — <why>

## Left out of the partition

<Folders of vendored, generated or build-output code, and why. None, when none.>

## Held back by the ceiling

<One line per finding the ceiling cut: the BUG id and title. No FINDING block, so none is counted.
Leave this section out when the ceiling cut nothing.>

## For the fix session

- Fix with `/sparkle:build "Fix the bugs in <document path>: put its decision items in one design task first, name each bug's test in repro:, and follow its fix order"`.
- Each bug's test path is on its `Repro:` line, for the task's `repro:` field.
- Every fixed bug's repro loses its gate, so it stays as a regression test.
- Schema or contract changes: <which bugs, and the project traps to read first>.
````

## Quality bar for each field

- **Where**: a reader opens the file and lands on the code without searching. Path and symbol; the
  symbol carries it when line numbers will drift.
- **Failure**: concrete inputs and the observed result. "Balance can go negative" is weak. "Total
  15,000, fully paid, apply a 50% code, 200 OK, balance -7,500, no refund path" is a finding.
- **Repro**: the test name exactly as committed, so a filter or `-k` finds it.
- **Fix**: implementable without re-deriving the analysis. Name the function to add, the check to
  insert and where, the error code to map, the migration if any, and any interaction with another
  bug's fix. Where there is a real choice, give the options, say which the repro's assertion accepts,
  and make it a decision item with its number instead of choosing in silence.
- **Fix order**: ranked by dependency, then payoff.
