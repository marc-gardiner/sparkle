# Tools around a bug hunt

Which tools serve a hunt, which belong to the project's build, and how a finding becomes a rule that
keeps its class out. The aim step and the ratchet field of a finding load this file.

## What a scanner can and cannot find

The defect classes in `bug-classes.md` split by who can find them:

| Class | A scanner, linter or type checker |
|---|---|
| Money conservation (a missing cap, an uncounted cumulative refund, a duplicated carry-forward) | No. These are domain invariants, and no tool knows what your money means. |
| Status-set drift, deletion cascade gaps, silently dropped input | No. They need to know intent. |
| Ambient clock, an unguarded time zone conversion | Only when the project bans the API or writes a custom rule. |
| A forwarded-token gap, a misused cancellation token | Partly: some analyzers have a rule for it. |
| Numeric overflow | Rarely by a linter. Reliably by a property test. |
| A dead or divergent helper | Yes. |
| Concurrency, check-then-act across a transaction | No, without cross-file dataflow. |
| A null dereference, a resource leak, an injection, a hardcoded secret | Yes: this is what static analysis is for. |

In one 30-finding hunt, an off-the-shelf scanner would have caught three or four, and no Blocker. Every
Blocker was a missing domain check. That is why a hunt reads for the missing check.

## What belongs to the build and what belongs to the hunt

The project's build answers "did we break a known rule?". A hunt asks "what rule should exist that
does not?". A tool whose output is a pass or fail verdict belongs in the build and runs on every
commit. A tool whose output is a map that needs interpreting belongs in the hunt.

| | The project's build | The hunt |
|---|---|---|
| Secret and dependency scanning, linters, analyzers, banned symbols | runs on every commit | not run: a one-shot pass buys almost nothing |
| Custom lint or static-analysis rules | runs them forever | authors them (the ratchet) |
| Mutation testing | too slow to gate a pull request | a targeting map, scoped to a few modules |
| Coverage | a number on a dashboard | uncovered branches set the reading order |
| Property tests | runs them forever | writes them |

The hunt authors rules and the build runs them. A hunt that only runs the scanners has done the
build's job once, badly. A hunt that leaves three new rules behind has made the class of bug it found
hard to bring back.

A project with no checks of this kind at all has an infrastructure gap. Name it in the document as a
finding of its own (a Minor or Major with no repro, `Status: code-read`) and move on. Do not hand-run
the missing checks as a substitute for a pipeline.

## The hunt's own two tools

They are the only tools run during a hunt, because their output is a reading order, not a verdict.

### Mutation testing: the best targeting tool

It inserts deliberate bugs and reports which ones no test noticed. A cluster of surviving mutants in a
money or lifecycle module marks where a missing check would go unremarked, which is where the severe
defects live. The hunt runs it through `scripts/mutation-sweep.sh --module <dir>`, the one mutation
mechanism Sparkle has, on at most three modules, and reads its `survivor:` lines. The script owns the
tool choice and its pins; the hunt names no tool. A missing tool or a module the script cannot cover
is recorded as `not run: <why>`, never skipped without a word. When a weekly reading exists on
`origin/sparkle-readings`, it names a module the sweep already scored.

### Coverage, read sideways

Ignore the headline percentage: it is a build metric. Sort the high-blast-radius files by uncovered
branch and read those first, using the project's own coverage command when it has one.

Neither tool produces findings. They produce a reading order. Everything they point at goes through
the same reading and proof as any other candidate.

## Property and fuzz tests: the amplifier

A repro proves one instance. A property test proves the class, and it finds instances you would not
have thought of. Use it when a finding is "this input breaks it" and the honest scope is "some unknown
set of inputs breaks it": generate every time zone against every date in a year, or fee times quantity
across the legitimate range, and assert the invariant. Use the property framework the project already
depends on. Once written, it is a test like any other and lives in the build after the fix.

## The ratchet: turning a finding into a permanent rule

For each verified bug ask whether a rule can make the class impossible to reintroduce. Where one can,
put it in the finding's `Ratchet:` line, beside the fix, with the BUG id in the rule's message so the
next person who trips it can read the whole story. Use whichever mechanism the project's build already
runs: a banned symbol, a lint rule or custom static-analysis pattern, an analyzer severity raised to
error, or an architecture test that asserts one definition of a shared set. A ratchet is a check in
the project's own build, so the fix task writes it, not the hunt.

Shapes a hunt has produced:

| Finding | Ratchet |
|---|---|
| Ambient clock read inside domain logic | Ban the call outside the clock abstraction |
| Raw time zone conversion, unguarded | Ban the raw call; point at the safe helper |
| Cleanup that uses an already-cancelled token | A pattern rule on the cleanup call shape |
| The same status list in four files | An architecture test: exactly one definition of the set |
| A money write with no cumulative check | A pattern rule requiring the guard call in the same function |
