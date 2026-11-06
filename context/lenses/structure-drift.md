# Lens: structure-drift

> *Does the code still follow the project's intended architecture?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

Check against the **SYSTEM PATTERNS** block (the agent's Step 0: the Guiding Principles and
the documented architectural patterns from `standards.md`) and `architecture.md`.

## Architecture compliance

- **Does the code follow the Guiding Principles documented in standards.md?**
- Does it respect the established architectural patterns (data flow, integration, component
  boundaries)?
- Are new patterns consistent with the documented design patterns?
- If the code departs from standards.md, is there an explicit justification?

**Blocker:** a Guiding Principle violation with no documented justification, or a major
violation of an architectural pattern.

## File organization

- Are files in the right place per the project's conventions?
- **Do NEW files use the extension bound by the recorded convention?** Check each new file's
  extension against `standards.md` → **Code Organization Patterns** (directory→extension
  table) / `architecture.md` → **Source extensions**, falling back to the dominant extension
  of the target directory (`git ls-files <dir>`). A new file whose extension deviates from its
  categorical siblings (e.g. a `.js` hook in a directory of `.ts` hooks) is a **convention
  regression**: flag it, with the correct extension as the fix. Judge by the dominant
  extension of the *target directory/role*, never by an adjacent file of a different role.
- Is there proper separation of concerns?
- Are related items grouped logically?
- Are file sizes reasonable (under 300 lines is typical)?

These are **Major**.

## Result

The completion signal's `Lens results:` line gives `structure_drift: pass` or `blocking-<N>`
(its Blockers) under `enforce`, and `structure_drift: <N>`, the number of findings tagged
`structure-drift`, under `advise`; the build session copies it into the Trust Ledger as
`standards.structure_drift`.