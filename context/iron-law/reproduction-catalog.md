# Building a reproduction loop

Loaded from `context/iron-law.md`'s Reproduce step when no command re-triggers the failure yet, when
the one you have fails only sometimes, or when the defect is a slowdown rather than an
error. Everything else in the investigation is mechanical once the loop exists, so spend
the effort here. The target is a **tight loop**: one command, a pass/fail signal, the same
answer every run, seconds per run — a 2-second deterministic loop beats a 30-second flaky
one even when the flaky one is more realistic. The ordering and techniques below follow
mattpocock/skills'
[`diagnosing-bugs`](https://github.com/mattpocock/skills/blob/main/skills/engineering/diagnosing-bugs/SKILL.md).

## The menu — cheapest and closest to the defect first

Take the first rung that re-triggers the failure. Move down only when the rung above cannot
reach the defect. Whichever rung you land on, its command is what the record's
`Reproduction:` field names.

1. **Failing test at the nearest test seam** — unit when the defect sits in one function,
   integration when it sits where two parts meet, end-to-end only when nothing narrower
   reaches it. It also becomes the regression test the fix ships with, which is why it is
   first.
2. **HTTP script** — a `curl` call (or equivalent) against a running dev server, asserting
   on the status and the body.
3. **CLI + snapshot diff** — run the command on a fixture input and diff its output against
   a known-good snapshot.
4. **Headless-browser script** — Playwright or Puppeteer driving the one interaction that
   fails, asserting on the DOM or the console.
5. **Replayed capture** — a recorded request, event, or trace, saved to disk and fed through
   the implicated code path on its own. Redact it before it is saved (`context/iron-law.md`,
   Reproduce).
6. **Throwaway harness** — a scratch script that calls the implicated code directly, its
   dependencies stubbed. Keep it outside the source tree, so the commit carries the fix and
   its test only.
7. **Property / fuzz loop** — generate inputs until one fails, for a defect only some inputs
   reach. The failing input it finds becomes rung 1's test.
8. **Bisection harness** — a script that exits 0 on a good revision and 1 on a bad one, run
   by [`git bisect run`](https://git-scm.com/docs/git-bisect#_bisect_run) between a
   known-good commit and the failing one. For a regression: the commit it lands on is
   evidence for Investigate the cause, not the root cause itself.
9. **Differential loop** — the same input through two versions or two configurations, outputs
   diffed. The first point where they diverge is where to look.
10. **Human-in-the-loop script** — last resort, for a failure only a person can trigger or
    see (hardware, a third-party UI, a visual defect). Script every step a machine can do,
    prompt for the one it can't, and record the person's pass/fail. A subagent has no person
    to prompt: write the script, then escalate with it attached — that hands over a
    ready-made loop instead of a description.

## Intermittent failures — raise the rate

The target is a **higher reproduction rate**, not a clean one-shot repro. Loop the trigger a
hundred times, run copies in parallel, add load, narrow the timing window by injecting a
sleep at the suspected race (a debug line, so it carries the loop's `[DEBUG-xxxx]` tag).
Stop when the rate is high enough that one run settles an observation.

Record the rate, not a single run: `Reproduction:` names the loop and its baseline
(`7 failures in 100 runs`), a falsifying observation compares rates, and a fix is confirmed
by the same loop at the same count returning zero. The escalation signal in
`context/iron-law.md` — *reproduces intermittently, so no observation settles anything* —
fires when these techniques still leave the rate too low to settle one, not at the first
flaky run.

## Timing regressions — baseline, then bisect

A slowdown is the named exception to the Iron Law's "read the logs": it prints no error to
read, and added logging moves the timing you are measuring. Take a **baseline** on a
known-good revision instead — a timing harness, a profiler, a query plan — repeated enough
times that run-to-run noise is known. Then bisect (rung 8), with a threshold above that noise
as the pass/fail line. The commit it lands on and the profiler's hotspot in that commit
together are the starting evidence for Investigate the cause.
