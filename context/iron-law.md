# The Iron Law of debugging

**No fix without a root cause first.** This file is the canonical statement of that
discipline and of the record it produces. Any agent that repairs a failure it did not
expect loads this file and follows it; the agent's own methodology carries only what is
specific to *its* loop — where its logs go, what its iteration budget is, what it is
allowed to edit.

**Three principles, and what each one forbids:**

1. **A symptom fix is a failure.** Changing code until the error message disappears,
   without knowing why it appeared, hides the defect rather than removing it. The next
   person meets it somewhere less convenient.
2. **No guesswork.** Trial-and-error patching wastes the iteration budget and leaves
   regressions behind. An attempt that is merely *different* from the last one is not
   informed by it.
3. **Evidence first.** Reproduce, read the logs and the stack trace, and narrow the
   failure to something you can re-trigger on demand — all before touching code.

## When this applies

Any loop where **a failure's cause is unknown**: a test that fails for a reason you did
not predict, a build or type error you cannot read off the compiler's message, a review
finding that describes a defect.

It does **not** apply to building something that was never built — a missing acceptance
criterion, an unimplemented phase, a spec gap a reviewer flagged. There is no defect to
diagnose there, and demanding a root cause for absent code produces a sentence written to
satisfy a field. Nor does it apply to a mechanical failure whose cause arrives with it:
a linter names the rule and the location, so reading it *is* the investigation.

## The investigation (four phases, in order)

You leave this holding a root cause, or you escalate. **No source file is edited until
you do.**

1. **Reproduce.** Narrow the failure to the smallest command that re-triggers it on
   demand — one test, one case, one input — and confirm it fails when you run it. This
   is what makes every later step cheap: an observation you cannot re-take is an anecdote,
   and a fix you cannot re-test is a hope.
   - **No such command yet, one that fails only sometimes, or a slowdown rather than an
     error?** Build the loop from
     `${CLAUDE_PLUGIN_ROOT}/context/iron-law/reproduction-catalog.md` — a ranked menu of
     loop shapes, how to raise an intermittent failure's reproduction rate, and the
     baseline-then-bisect route for a timing regression. A failure that still will not
     reproduce after that is itself the finding — escalate rather than fixing what you
     cannot observe.
   - **Tag every debug line you add**, in this phase or any later one, with one
     `[DEBUG-xxxx]` prefix per loop (four random hex characters). A debug line is an
     observation, not a fix — the one change the investigation makes to a source file —
     and the tag makes removing them all before the fix is committed one grep.
   - **Redact every captured artifact** — a HAR file, a log dump, a core dump, a request
     with its headers — before it is saved or quoted into the record: `<REDACTED>` stands
     wherever a secret, token, or credential was. Build the loop against environment
     variables, so the script itself carries a variable's name, not its value.
2. **Investigate the cause.** Read the failing assertion and the code path it actually
   exercises, with the logs and stack trace in hand. Establish what happened, not what
   should have: the values that reached the failure and where they came from.
3. **Analyse the pattern.** Do several failures share one cause? Several tests failing on
   one defect and one test failing on several are different problems with different
   fixes. Check against the hypotheses you have already eliminated — a cause that has
   been ruled out is not a candidate again.
4. **Hypothesise, then try to break it.** State the cause, name an observation that would
   prove it **wrong**, and **make that observation before editing anything** — read the
   implicated code, run a narrower case, print the value at the boundary. If it fires,
   the hypothesis is dead: record it with what you observed, and return to Investigate the cause. No
   source file has been touched.

Implementation happens only once an observation has failed to falsify the cause. The fix
is then constrained by the diagnosis: if the change you are about to make is not the one
the root cause predicts, you are back at Investigate the cause.

**A hypothesis is eliminated by an observation, never by a failed patch.** Discarding a
patch tells you one edit didn't work; discarding a hypothesis tells you where the defect
is *not*. Only the second narrows anything, which is why the record holds hypotheses and
their eliminating observations rather than a history of attempts.

## Escalate on investigation difficulty, not attempt count

Escalating because you have tried three times is "try harder." These are the signals that
the *diagnosis* is beyond the current context, and any one of them is enough:

- The failure will not reproduce, or reproduces intermittently, so no observation settles
  anything.
- Two hypotheses eliminated with no third surviving its observation.
- The root cause lies outside the files you may modify, so no fix you are permitted to
  make can address it.
- The evidence needed depends on state another agent owns.
- **The exact failure you just applied a fix for reproduces again on the very next
  attempt.** A "different" fix that predicts nothing different from the last one is not
  a new hypothesis — it is guesswork wearing a root-cause template. This is stronger
  evidence than attempt count that the diagnosis is wrong, not weaker: it means the
  falsifying observation you recorded did not actually falsify anything.
  `scripts/investigation-guard.sh`'s `same-failure` check catches this mechanically (identical
  `Reproduction:` on consecutive iterations of the same loop) as a backstop for when
  this signal is missed — but do not wait for the script. Recognising it yourself, on
  the iteration it happens, is the whole point; the check exists for when it isn't.

The second and the third can earn one re-dispatch on Opus, which your caller decides from
your escalation (`context/model-map.md` § The rescue); an agent stays on the model it started
on. The others — including the new one — are not difficulty at all; they are the wrong agent
holding the problem, or the loop being asked to mask non-deterministic behaviour by spending
tokens on it rather than surfacing it. Whichever signal fires, escalate immediately rather
than spending the remaining iterations.

## The iteration record

Append this to your loop's on-disk iteration log at the end of **every** iteration, and
print the same block as your per-iteration console line. Your own methodology names the
log path. Output quoted into any field from a captured artifact is redacted first, per
Reproduce.

An iteration that applied a fix:

```
Fix Applied: yes
Reproduction: [the narrowest command that re-triggers the failure]
Root Cause: [what actually produced it]
Falsifying Observation: [what you checked that would have proved this wrong, and didn't]
Hypotheses Eliminated:
- [hypothesis] → [the observation that killed it]
Fix: [one-line summary]
```

An iteration that applied none — a passing run, or an escalation:

```
Fix Applied: no
```

**When `Fix Applied: no`, omit the four fields entirely.** "N/A" is a violation, not
neutral filler: a block that always renders trains the reader to skip the heading,
including on the instance that carried a real diagnosis
(`docs/guiding-principles.md` § Reviewer Load). `Hypotheses Eliminated` is omitted when empty for
the same reason.

## The check

`scripts/investigation-guard.sh` reads these logs — **every check, fix-declared to ceiling**, presence only (`ceiling` is the per-loop ceiling on applied fixes). It is Tier 2
on the determinism ladder: the model produces the diagnosis, the script verifies one
exists. It cannot tell whether a root cause is *correct*, only that a skipped
investigation is visible rather than silent.

**The dispatching session runs it, never the agent being checked** — a gate the checked party
runs on itself is not a gate, the same placement as `scripts/commit-guard.sh`. There is no
override flag, and being handed zero logs is an error rather than a pass.

Two anti-patterns the check cannot catch, so they are named here instead:

- **Back-filling the record.** A root cause written after the fix went green describes the
  edit, not the defect. The observation comes first or the field is a story.
- **Padding a field to satisfy it.** A mechanical failure gets an honest short record — the
  checker's finding as the cause, re-running that checker on the one file as the
  observation — not a paragraph manufactured to look like investigation.
