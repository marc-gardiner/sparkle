# Defect classes, probes, and tells

The reusable part of a bug hunt. Each class below has produced real, verified defects in production
code. Work the classes against the areas the aim step ranked: the class tells you *what to
look for*, the probe tells you *how to look*, and the tells tell you *where it is likely to be*.

Language-neutral. Substitute your stack's equivalents.

---

## Money conservation

Anything that creates, moves, refunds, credits, or discounts value.

**The invariant:** value out can never exceed value in, per source, cumulatively, forever.

**Probes**
- For every write of a money row, ask *what bounds this amount?* Trace the bound. A cap against a
  configured maximum is not a cap against the source amount.
- For every refund/credit, ask *does anything sum the prior refunds against this same source?*
  Single-refund logic that looks correct is almost always missing the cumulative check.
- Where money is carried forward (a change, a transfer, a swap), check both halves: the credit on
  the new record **and** the debit on the old one. Duplication happens when only one side is
  written.
- Where two amounts are combined, check the currency/unit is compared first. Minor-unit integers of
  different currencies add up perfectly and mean nothing.
- Where a discount is applied, ask *what if it is already paid?* Look for a balance that can go
  negative with no refund path.
- Where one aggregate refund is issued against a multi-payment record, check which source payment it
  references. "Most recent payment" is a common, wrong shortcut.

**Tells:** an error message mentioning a check you cannot find in the code (e.g. "already refunded")
— the cap was *intended* and never written. A max-amount config field that is the only validation on
the path.

---

## Clock, calendar, and time zone

**Probes**
- Every local→UTC conversion: what happens on the spring-forward date in a zone whose transition is
  at midnight? Local midnight does not exist there; unguarded conversion throws. Grep for the
  conversion function and check each call site for an invalid-time guard.
- Every UTC→local: is the comparison the *user* experiences done in their zone? A validity window,
  an expiry date, or a "today" comparison evaluated in UTC silently robs every user west of UTC of
  the last hours of the window.
- Ambient `now()` reached for deep inside domain logic instead of injected — untestable, and usually
  in the wrong zone.
- Instant vs wall-clock storage: columns that mean "a point in time" and columns that mean "a time on
  a calendar" need different types and different comparisons. Mixing them either throws or silently
  shifts by the offset.
- Deadlines and expiry: what clock computes them, and does a background job use the same one?

**Tells:** a comment saying UTC was chosen "to sidestep" a type or Kind issue — that is a known
shortcut with an unmeasured correctness cost. Any date arithmetic on a `.Date` / `.date()` of a UTC
instant.

---

## Numeric limits and type width

**Probes**
- Money or duration math in a 32-bit type: find the largest legitimately configurable input and
  multiply it by the largest legitimate quantity. Does it overflow?
- Checked casts and narrowing conversions — they turn a config mistake into a 500 at the worst
  moment (commit/checkout), not at config time.
- Is there a validation cap at configuration time at all? Two layers are needed: reject the absurd
  value on the way in, and fail cleanly rather than crashing if it gets through.

**Tells:** `checked(...)`, `(int)` casts, `parseInt`, unbounded quantity fields with no max.

---

## Idempotency, retries, and replay

**Probes**
- Cleanup paths that use a request-scoped cancellation token: if the client aborted, the token is
  already cancelled and the cleanup throws before it runs — leaving a claim locked until some
  nightly prune. Cleanup uses a *fresh, uncancellable* token.
- Compare every branch of the error handling. If the `catch` path was fixed for this, check the
  early-return / status-code path — fixes routinely land on one branch only.
- Replay fidelity: what does the stored response record? If it records status + body but not
  headers, every replayed `201 Created` loses its `Location` and clients that follow it break.
- Retry exhaustion: what does the caller see after the last retry? A raw 500 with no retriable
  signal is a bug, not a limit.
- Id allocation via `MAX(id)+1` or similar: two writers race and one gets a constraint violation
  surfaced as a 500.

**Tells:** a comment on one branch explaining a cancellation-token fix, absent on the sibling
branch. Any hard-coded retry count with no terminal-state handling.

---

## Status-set drift

**The shape:** the same conceptual set — "live", "blocking", "cancellable", "active" — is written out
as a literal list in four different files. One of them is missing a member.

**Probes**
- Grep for enum/status array literals and diff them against each other. Any asymmetry is a candidate.
- For each list, ask which operation it guards, and whether that operation should really treat the
  missing member differently.

**Tells:** three lists agree and the fourth is shorter. New statuses added later (a draft state, a
pre-registered state, an unclaimed state) are the ones that get missed.

**The fix worth recommending:** one shared constant used by every site, so they cannot drift again.

---

## Deletion, anonymization, and cascade gaps

**Probes**
- For every delete/anonymize path, enumerate every table or collection that references the record —
  and check each one is either blocked, cascaded, or deliberately orphaned.
- Privacy scrubs: after the scrub, does anything downstream still need the scrubbed field (an email
  for a notification, a name on a live record)?
- Background sweeps that delete children: do they leave the parent header/cart/envelope behind?

**Tells:** a "blocking statuses" list (see status-set drift) guarding the delete. Soft-delete flags that some
queries filter on and others don't.

---

## Silently dropped input

**The shape:** a field is accepted by the request model, echoed back in the response, and never
persisted or enforced. The API looks like it supports the feature. It doesn't.

**Probes**
- For each field on a request DTO, trace it to **both** storage and enforcement. Echoing it back is
  not enforcement.
- Query-string and header parsing: does it go through the same converters as the body? Enum and
  casing converters commonly apply to JSON bodies only.

**Tells:** a response field that maps straight from the request rather than from the stored record.
Known TODOs and "flagged for later" notes in the project's own docs — these are pre-verified
candidates; a hunt should mine the project's ROADMAP/CHANGELOG for them.

---

## Lookup and matching semantics

**Probes**
- Human-entered lookups (email, reference number, name): exact and case-sensitive matching is a bug
  wherever a human types the value.
- Keys assumed unique but not constrained: what happens with duplicates? Silently resolving to the
  first/oldest row is a data-dependent behaviour nobody documented.
- Search over ranges: is the boundary inclusive on the right side, and is that intentional? Check
  the asymmetric cases against a stated rule.

---

## Contract fidelity

**Probes**
- Every status/state the domain can be in — is it representable on the wire? States invisible or
  masked in the response make clients unable to act on them.
- Error codes: is every failure mapped, or do some escape as unhandled 500s?
- Compare the published contract (OpenAPI/schema) against the actual routes both directions. Drift
  grows every release.

**Tells:** a mapper with a `default:` arm that collapses several states into one.

---

## Concurrency

**Probes**
- Every check-then-act across a transaction boundary (TOCTOU): availability checked, then reserved.
- Writers into an exclusion/unique constraint that can race: do they serialize on something first? A
  constraint alone can deadlock concurrent inserters rather than cleanly rejecting one.
- Per-item isolation in batch jobs: does one bad item abort the rest of the batch (or the rest of the
  tenants)?

**Tells:** a retry loop around a concurrency error — it is hiding a missing lock, not solving it.
Recommend the structural fix, never the retry.

---

## Arbitrary member of a set

**The shape:** a rule that must consider every member of a collection is computed from one arbitrary
member — the first leg, the most recent payment, the earliest date.

**Probes:** any `.First()`, `.Last()`, `.Single()`, `[0]`, or `ORDER BY … LIMIT 1` inside a rule
calculation. Ask: is one member genuinely authoritative, or is this a silent assumption that the set
has exactly one?

---

## Dead and divergent helpers

Low severity but cheap to spot: a helper that duplicates logic living elsewhere, with a subtle
difference, and is no longer called — or worse, is called on one path only.

---

## The tells, collected

Scan for these first when time is short. Each one found a real, severe defect.

**Every tell below describes a shape, so every one of them is searchable.** When a tell fires, do
not stop at the instance in front of you — grep or AST-match the repo for the same shape and check
each hit. One search; it routinely yields more than the reading did.

1. **An error message describing a check that does not exist.** The author intended the bound and
   never wrote it.
2. **A comment admitting a shortcut** ("to sidestep…", "for now…", "simplest correct…").
3. **A fix on one branch and not its sibling** — check `catch` vs early-return, create vs update,
   read vs write. Then search for the *other* siblings: a correct fix that landed in one module and
   not the three that share the concern is the single most productive shape to sweep for. Where the
   original fix left a comment naming the bug it closed, that comment text is the search term.
4. **The same constant list in four files.** Search for the values, not the identifier — the fourth
   copy is usually the one that spelled it differently.
5. **A field echoed but not stored.**
6. **A retry count with no terminal handling.**
7. **The project's own known-issue notes** — flagged-but-unfixed items in ROADMAP/CHANGELOG/design
   docs are pre-identified bugs waiting for a repro test.
8. **Hand-maintained artifacts next to generated ones** (contracts, schemas, manifests) — they drift.

---

## Severity by impact

Assign severity from what the defect costs, not from how clever the find was. The scale is
`taxonomy://FINDING_SEVERITY`: Blocker, Major, Minor. For a sweep, Blocker means "fix before the next
release" (`${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md` § Severity and INFO). There is no INFO: a
deliberate decision worth revisiting is a `KNOWN NOT BUG:` line.

| Severity | Meaning |
|---|---|
| **Blocker** | Invents or destroys money or inventory; loses or corrupts data or accounting; leaks across tenants or users; breaks a documented contract; deletes live records. |
| **Major** | Wrong results in a reachable edge case; a crash (a 5xx) on valid input. |
| **Minor** | Narrow, cosmetic, or dead code. |

Inflating severity to fill a list is the one failure a hunt cannot recover from: the count stays
honest, so a short list from a heavily reviewed area is a good result.
