# Lens: functional-completeness — user journey compliance

> *Is every behaviour the spec asks for built, not only the ones that got a test?* This lens
> checks the part the standards agent always checked: that a user-facing feature with a
> journey design can be used from its entry point to its success state.
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## When it applies

Only when the task has a journey design, `.sparkle/design/<slug>-*-user-journey.md`. A script
decides that, not you: `scripts/quality-lenses.sh` looks for the file and lists this lens as
`skip` when there is none, so you are handed this lens only when the file exists. Its `Lenses:`
line names the file. Read its acceptance criteria section and check the implementation against
the journey design.

## User journey checklist

```
□ Entry Point Implementation
  □ Entry point exists at location specified in AC-ENTRY
  □ Entry point has correct label/icon
  □ Entry point is visible (not hidden behind feature flags/permissions)
  □ Entry point navigation works (clicking takes user to feature)

□ Journey Flow Implementation
  □ All steps from AC-HAPPY are implemented
  □ State transitions match the journey state diagram
  □ Data flows correctly between steps
  □ Success state displays correct message/screen

□ Error Handling per Journey
  □ Error messages match those specified in AC-ERROR
  □ Recovery paths work as specified
  □ Progress is preserved/reset as specified

□ Async Completion (if AC-ASYNC defined)
  □ Notification mechanism implemented and working
  □ Results accessible at specified location
  □ Next actions available after completion

□ Navigation & State (if AC-NAV defined)
  □ State persistence works as specified
  □ Return navigation works
```

**Blocker** when:
- the entry point doesn't exist or isn't discoverable
- the happy path cannot be completed end-to-end
- error messages don't match the specification
- an async operation completes but the user isn't notified
- navigation breaks the journey
- auth or error handling tests are missing

> "Can a user actually USE this feature by following the journey from entry to success?"

If the answer is NO or MAYBE, that is a Blocker.

## Result

The completion signal's `Lens results:` line gives `functional_completeness: pass` or
`blocking-<N>` (its Blockers) under `enforce`, and `functional_completeness: <N>`, the number of
findings tagged `functional-completeness`, under `advise`; the build session copies it into the
Trust Ledger as `standards.functional_completeness`. Never `n/a`: the script already found the
journey design. When it found none, this lens was not handed to you, and you leave the field
out.