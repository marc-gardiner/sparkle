# Lens: readability-complexity

> *Does this change keep each file small enough to read in one go?*
> One of `build-standards-agent`'s lenses. It is loaded when `scripts/quality-lenses.sh` lists
> it. Its findings are Major, never Blocker, in either mode: this check never raised a Blocker, so
> the dimension defaults to `advise` (`docs/quality-programme-design.md § The standards agent's lenses`).

## What to check

The cost is context: an agent (or a person) who edits a file reads all of it first, so a file
that keeps growing makes every later change dearer, and two branches that both touch it collide.
For each source file the phase adds or changes:

- Did the change make a file that was already large larger, instead of putting the new code in
  a file of its own?
- Does the new code in a file bring in a second, unrelated job that a reader of that file would
  not expect to find there?

A finding gives the `file:line` range and where the code could move, for example
`src/services/auth.ts:45-89` — the token refresh is a separate job from login; move it to
`src/services/token.ts`.

Function length, nesting depth and cyclomatic complexity are not asked here: no reading or gate
uses them, and `test-effectiveness` already checks the real risk, a defect the tests miss.

## Result

The completion signal's `Lens results:` line gives `readability_complexity: <N>`, the number of
findings tagged `readability-complexity`, of any severity, in either mode (`0` when none).

Your count is not this dimension's reading. `scripts/quality-evidence.sh` runs
`scripts/structure-scan.sh --per-file` itself in the Sparkle-files update and records how many of the phase's
changed source files it took over the line or import limit, or grew while already over
(`docs/quality-programme-design.md § Structure readings per phase`). Your findings stay in your report for the human.
