# Lens: resource-use — performance

> *Does it stay within its CPU, memory, size and energy budget?* This lens checks the part the
> standards agent always checked: the obvious performance faults in the change. Measured
> budgets come later (ROADMAP.md Phase 87, Wave 3a).
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

## What to check

- Are there obvious N+1 patterns?
- Are there unnecessary loops or iterations?
- Has caching been considered where it matters?
- Are there memory leak risks?

**Blocker:** a performance issue that causes a problem, such as an N+1 query on a request
path, a leak in long-running code, or a loop over unbounded input.

**Major:** a missed caching chance, or a needless extra pass over data.

**Minor:** a small optimization.

## Result

The completion signal's `Lens results:` line gives `resource_use: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `resource_use: <N>`, the number of findings tagged
`resource-use`, under `advise`; the build session copies it into the Trust Ledger as
`standards.resource_use`.