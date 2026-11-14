# Promote structural observations (advisory, never a gate)

Loaded by `/sparkle:close`'s close-out (`commands/close.md` § Promote Structural Observations)
only when the capture or a reflection has a non-empty `### Technical Debt & Future Work`
section. "§ Report" below is `commands/close.md` § Report.

**Purpose**: give the capture's `### Technical Debt & Future Work` section (and the reflection's, if there is one) the
same promotion path `### Extractable Learnings` has — read it, judge it, and
route what survives to `.sparkle/roadmap/` as `status: proposed`.

The Futures Ledger step (just before this one in the close-out) records the measurable half of what this change cost the
structure and fires a threshold when a *trend* crosses a leverage point. It cannot see
**why** a seam is missing, and no scanner can. That half is written by `/sparkle:reflect`
and, until now, was read by nothing — one file wrote the section and no file consumed it.
This step consumes it.

**Runs after the Futures Ledger step, and depends on it having run.** That order is what
lets the ledger's numbers and the reflection's reasons land in one roadmap item instead of
two.

**This step CANNOT fail the close.** Same posture as the Futures Ledger, and for a stronger
reason: these items are taste. A blocking structure gate at the branch altitude would stall
the close on an opinion, which is the one thing the no-override doctrine is *not* for. Gate
the guardrails; advise the plan.

**Read and judge.** Read the section from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/reflection/<slug>-capture.md` (and `<slug>-reflection.md` if it exists) — the
same read the rules-extraction step makes for Extractable Learnings, so no second fetch.

For each item, apply the one judgment this step makes (**Tier 3 — it stays a judgment**; see
`${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md`):

```
Does the item name a FUTURE COST — something a named change will make
expensive, slow, or risky, and for whom?

NO  (it restates the code: "low cohesion", "tightly coupled", "duplication")
    → DO NOT PROMOTE. Leave it in the capture (or reflection) it came from.
      Report it in § Report as not-promoted with the reason, so the gap is
      visible rather than silent.

YES → continue below.
```

Two competent reviewers can disagree about whether a cost is worth paying, which is why this
is not a check. They cannot disagree about whether a sentence names one at all — so if you
find yourself arguing the item's merits, you have already passed the test and should promote.

**Reuse the scan — do not re-derive it.** The facts are already measured. **Read
the scan file from the Futures Ledger step** (`$SCAN`, the path its `mktemp` printed; a variable does not last between Bash calls); never re-run
`structure-scan.sh`, and never count lines, imports, or files by hand.

If the item names a production file that appears in the scan's `HOTSPOTS`, `LARGE_LIST`, or
`MAX_LINES_FILE`, quote that file's reading in the roadmap item verbatim (`MAX_LINES`,
`MAX_IMPORTS`, or the hotspot streak). If it names no file the scan knows, promote it with no
numbers — an unmeasurable observation is exactly what this section exists to carry, and
inventing a metric for it is worse than having none.

**Merge with this run's crossings, then route.**

```
FOR each promotable item:
    IF a crossing from the Futures Ledger step in THIS run covers the same file or seam:
        → DO NOT open a second item. Append the observation to that
          crossing's roadmap file under "## Why it matters", and report
          it in § Report as merged into <feat-slug>.
          (The ledger contributed the what; the reflection the why.
          Two items for one problem is how a roadmap stops being read.)

    ELSE IF .sparkle/roadmap/<feat-slug>.md already exists with
            status: proposed for the same concern:
        → Append under "## Why it matters" and add <slug> to the
          "Observed in" list. Do not restate an existing bullet.

    ELSE:
        → Create .sparkle/roadmap/<feat-slug>.md (slug per
          ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md):

          ---
          version: next
          status: proposed
          priority: low
          created: <today>
          ---

          # <Title>

          ## Why it matters
          <the item verbatim — the cost it names is the content>

          ## Measurement
          <the scan reading, or "not measurable — structural
           observation from <slug>'s reflection">

          **Observed in**: <slug>
```

Write no `tasks:` graph. Scout splits the item (`/sparkle:roadmap feature scout`) when a human
schedules it — guessing a split here would put a plan nobody reviewed in front of the next
session as though it were approved.

**Do not open a task, and do not fix it now** — the same rule as a threshold crossing, for the
same reason. An observation promoted at close time is an input to planning, not an
interruption of the close that surfaced it.

**Routing**: `roadmap/<feat-slug>.md` is **Core State** → written in the Core State target
checkout chosen in `commands/close.md` § Route Bookkeeping by Taxonomy Bucket, exactly like a
Futures Ledger crossing. Report the promotions in
§ Report.
