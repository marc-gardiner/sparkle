# Lens: process-integrity — change scope

> *Did every required step actually run, in order, and leave its record?* This lens checks
> the part a script cannot: that the change stays inside its phase.
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6). It is loaded
> when `scripts/quality-lenses.sh` lists it. Its findings are Major, never Blocker, in either
> mode. The rest of this dimension is checked by scripts and hooks
> (`context/quality-registry.yaml`).

## What to check: the diff stays surgical

Every changed line should trace to the phase requirements or to making the phase's tests pass.

- Are there changes to code, comments, or formatting **unrelated** to this phase (drive-by
  reformatting, renames, "improvements" to adjacent code)?
- Does the diff refactor things that weren't broken or in scope?
- Does it reformat whole files or restyle code that the change didn't require?
- Were imports/variables/functions left orphaned by the change (these SHOULD be cleaned up),
  or conversely was **pre-existing** dead code deleted without being asked (flag this — it
  belongs in a separate, intentional change, not folded silently into a feature diff)?

Out-of-scope changes are **Major** severity (not Blocker): note them as scope creep with a
suggestion to revert or split into a separate task, so the diff under review maps cleanly to
the phase. Genuine orphan cleanup the change itself created is expected and not a finding.

## Result

The completion signal's `Lens results:` line gives `process_integrity: <N>`, the number of
findings tagged `process-integrity`, in either mode (`0` when none). It is not copied into the
Trust Ledger: the dimension's evidence line comes from `scripts/commit-guard.sh`.