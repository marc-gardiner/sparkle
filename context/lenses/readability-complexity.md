# Lens: readability-complexity

> *Is the code simple enough to read and change?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Its findings are Major, never Blocker, in either
> mode: this check never raised a Blocker, so the dimension defaults to `advise`
> (`docs/quality-programme-design.md` § 16).

## What to check

For each function or method the phase adds or changes:

- Is it too long (more than 50 lines, as a guideline)?
- Are conditionals nested more than 3 levels deep?
- Is its cyclomatic complexity reasonable?
- Could it be broken into smaller pieces?

A finding gives the `file:line` range and how it could be split, for example
`src/services/auth.ts:45-89` — 45 lines in one function; move the token check into its own
function.

## Result

The completion signal's `Lens results:` line gives `readability_complexity: <N>`, the number of
findings tagged `readability-complexity`, of any severity, in either mode (`0` when none); the
build session copies it into the Trust Ledger as `standards.readability_complexity`.