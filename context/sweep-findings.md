# Sweep Findings: the rules both sweeps share

`/sparkle:bug-hunt` and `/sparkle:docs-review` each read a whole repo and report what is wrong in it.
Both load this file, so a finding means the same thing in both. A hunt's findings are bugs; a docs
review's findings are claims or places where the docs are wrong. The flow of each command is in its own
files (`context/bug-hunt/`, `context/docs-review/`); this file holds only what they have in common.

## A finding names a file and a place

A finding that cannot be walked to is an opinion, so it is dropped. A hunt finding gives
`Where: <file> — <symbol>`. A docs finding gives `<doc>:<line>`, and for a wrong claim also the file
that decides it (`decided by: <file> — <symbol or line>`). The place is one a reader can open and see
the problem at, not a folder and not "somewhere in the build scripts".

## A finding carries its evidence

The evidence is quoted, not described. A hunt finding gives the concrete inputs, then the wrong
outcome; a verified one also gives the test file and test name, and the runner's own failure line. A
docs finding gives what the doc says (`was:`) and what the deciding file shows (`should be:`). A
finding from a scan line copies that line. A fix is specific enough that someone who did not read the
code could make it.

## Proven or read

Each finding is one of two kinds, and the two are never mixed in a count or a list.

| | Hunt | Docs review | What it means |
|---|---|---|---|
| Ran or was counted | `verified` | `measured` | A test failed on the real code, with its gate on, in a run the session made and a hook recorded; or a script printed the line. |
| Read | `code-read` | `read` | A person or an agent read the code or the doc and judged it. A reading can be right, and it is still a reading. |

Only the session can promote a finding to `verified`, by running the merged tests itself. The agent
that found a bug never sets that status, and a finding the session could not run stays `code-read`,
whatever the agent said about it. Wording never upgrades a reading: "confirmed", "reproduced" and
"clearly" belong to a `verified` or `measured` finding and to nothing else.

## What was not looked at

What a sweep did not cover is worked out, never typed. The hunt's list is the chartered areas minus the
swept ones, with a reason for each; `scripts/bug-hunt-guard.sh` checks the subtraction (`not-swept`).
The docs review's list is the docs the scan listed minus the docs the report marks checked;
`scripts/docs-review-scan.sh --coverage` prints each missing one, and the session copies those lines
under Not checked as they are. A sweep that reports "nothing found" without this list says nothing,
because the reader cannot tell a clean repo from a small search.

What a run found to be harmless is kept too: each item that looked wrong and is not, with the reason,
so the next run does not report it again.

## The honest count

The count is the number of findings, and a script or a re-count of the list must agree with it. A
ceiling a person gives is the most a run reports, not a number to reach: a run that finds two real
problems reports two. Padding a list to reach a ceiling, splitting one problem into three to make the
count look larger, or promoting a reading to fill a gap is a failure of the run. Report `verified` and
`code-read` (or `measured` and `read`) as separate numbers. A count in a PR title comes from the
record the run wrote, not from memory.

## Severity and INFO

Severity is `taxonomy://FINDING_SEVERITY`: `Blocker`, `Major`, `Minor`. For a sweep, `Blocker` means
fix before the next release. There is no INFO tier. An observation that is only information is not a
finding: it is not counted, it is not a decision for the human, and it is not in the fix order. If it
is worth keeping so the next run skips it, it goes in the harmless list above. The severity is the
finder's judgment, and no script proves it right.
