# Lens: fault-tolerance — error handling

> *Does it fail gracefully when something it depends on fails?* This lens checks the part the
> standards agent always checked: how the change handles its errors.
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## What to check

- Are errors caught and handled appropriately?
- Are error messages helpful?
- Is there silent error swallowing?
- Are async errors handled (if applicable)?

**Blocker:** error handling is non-negotiable. A call the change adds that can fail, and whose
failure is neither handled nor passed on, is Blocker, and so is an error swallowed silently
(including an async error nothing awaits or catches). Example: `src/api/users.ts:67` —
`JSON.parse()` on request input with no try/catch.

**Major:** an error that is handled, but whose message does not tell the reader what went
wrong or what to do.

Error messages that leak sensitive detail (stack traces to users) are the code-security lens's
finding, not this one's.

## Result

The completion signal's `Lens results:` line gives `fault_tolerance: pass` or `blocking-<N>`
(its Blockers) under `enforce`, and `fault_tolerance: <N>`, the number of findings tagged
`fault-tolerance`, under `advise`; the build session copies it into the Trust Ledger as
`standards.fault_tolerance`.