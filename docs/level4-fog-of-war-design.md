# Level 4 Planning — Fog of War (design sketch, pre-spike)

> **Note (Phase 97, v11.0.0):** `graph/workflow-graph.yaml` and the `build.phase-each` node
> were removed. A build is now a sequence of phases in the task file's
> `## Implementation Roadmap`, each approved before the next
> (`scripts/phase-approval-check.sh`). Read the node ids below as that, not as a graph.

> **Note (2026-11-03):** Levels were removed in 10.0.0 and Phase 48 merged into `ROADMAP.md` Phase 81 (Decision maps), where this plan stays open; read "Level 4" as large work Scout splits into many tasks.

**Status**: Not built. This is a design sketch laying out the problem and the option space for
`ROADMAP.md` Phase 48's spike — it is deliberately not a finished design, because the spike's
first job is confirming the problem is real before anyone designs a fix for it.
**Date**: 2026-08-23
**Roadmap**: `ROADMAP.md` Phase 48 (Wayfinder — fog of war for Level 4 planning)
**Decision driver**: Phase 20 already proved once that forcing a loop into the workflow graph's
schema when it doesn't actually fit produces a worse design than leaving it as prose (the recovery
ladder). This document exists so the same discipline applies here — spike first, prototype in
prose second, touch the graph schema last and only if the prose version proves it's needed.

---

## 1. The problem, as currently built

`context/levels/level4-planning.md` step 12 is *"Phased implementation roadmap"* — and the plan
template's `### Implementation Roadmap` section asks for every phase up front, each with a target
date, component list, milestone, and verification gate:

```markdown
#### Phase 1: Foundation - Target: [Date]
- Components: [List]
- Milestone: [Criteria]
- Verification: [Gate criteria]

#### Phase 2: Core Features - Target: [Date]
...
```

The checkpoint that gates leaving planning (`level4-planning.md`, "Checkpoint") asks *"Implementation
roadmap defined? [YES/NO]"* as a single yes/no — there's no provision for "phase 3 onward is not
yet knowable," only complete or incomplete. Once building starts, `build.phase-each`
(`graph/workflow-graph.yaml`, landed in Phase 20) iterates that pre-enumerated list one phase at a
time. Nothing in the graph or the level-4 templates represents a phase that is real, in scope, and
deliberately not yet specified.

## 2. Why this might be a real gap, and why it might not be

**The case that it's real:** any planning method that asks you to fully specify a multi-month
architectural effort before writing a line of code is asking for information that doesn't exist
yet. A phase 4 that depends on what phase 2 discovers cannot honestly get a target date and a
verification gate at plan time — those fields get filled in with a guess, and the guess either
turns out right by luck or gets silently revised later with no record that it was ever a guess.

**The case that it's not:** Sparkle's Level 4 workflow already includes `/sparkle:design`
(mandatory for L4) as a place where a specific unresolved design decision gets settled before the
phase that depends on it is built — and phases can, in practice, get added or revised at any point
via a normal roadmap edit, since `ROADMAP.md` itself is a living document, not a frozen contract.
It's possible the *actual* failure mode Sparkle has hit is milder than wayfinder's — not "the map
can't be drawn yet" but "the map gets redrawn without anyone recording that it changed," which is
a different, cheaper problem.

**This is exactly why Phase 48 starts with a spike, not a design.** The question the spike has to
answer first: has a real Level 4 task in this repo's own history actually hit the shape where a
later phase couldn't be honestly scoped at plan time — not "could this happen in theory," but "did
it happen." If the answer is no, this document's remaining sections are solving a problem Sparkle
hasn't had yet, and Phase 48 should be deferred rather than built.

## 3. The borrowed concepts, if the spike finds a real case

From [mattpocock/skills'
`wayfinder`](https://github.com/mattpocock/skills/blob/main/skills/engineering/wayfinder/SKILL.md),
adapted vocabulary — not a wholesale adoption of its issue-tracker-backed map:

- **Fog of war.** A deliberately incomplete view: work that's in scope for the destination but not
  yet sharp enough to plan as a real phase. Wayfinder's own test for what belongs here: *"the test
  is whether you can state the question precisely now, not whether you can answer it now."*
- **The frontier.** In wayfinder's model, the open, unblocked, unclaimed tickets — the edge of
  what's currently knowable. Sparkle's adapted version would be narrower: the next phase (or
  phases) whose scope is sharp enough to build, versus the fog sitting behind it.
- **Fog-or-phase test, adapted from wayfinder's fog-or-ticket test.** A later phase gets planned
  now if its scope is already sharp even though it's blocked on an earlier phase finishing first.
  It stays fog if the question can't yet be phrased precisely — regardless of how coarse or fine
  the eventual phase turns out to be once it graduates.
- **Graduation.** Resolving a phase can make what was fog specifiable — wayfinder's map moves that
  content out of "not yet specified" and into a real ticket one patch at a time, never
  pre-slicing the fog into phase-sized pieces before it's ready.

**What this document is *not* proposing:** wayfinder's own map lives as an issue on a tracker, with
native blocking edges and HITL/AFK ticket typing. None of that is in scope here — `ROADMAP.md`
Phase 37 already scoped (and deliberately limited) Sparkle's issue-tracker integration, and Level 4
fog, if it's real, is a planning-document concept, not a new tracker integration. The borrowing
is the *test* (fog vs. sharp-but-blocked) and the *vocabulary*, not the mechanism.

## 4. If the spike confirms a real case — the staged path

Mirroring the staged discipline `docs/story-complete-integration-design.md` § 5 already uses for a
different multi-part change: build the smallest version, use it on a real task, decide the next
step only after.

1. **Prose only, no graph change.** Add a `§ Not Yet Specified` section to
   `templates/task-template.md`'s Level 4 template, next to the existing `### Implementation
   Roadmap` section — a place to name a suspected later phase without giving it a target date, a
   component list, or a verification gate it can't honestly carry yet. This alone might close the
   gap from § 2 without touching anything else.
2. **Use it on one real Level 4 task.** Confirm the fog-or-phase test is actually decidable in
   practice, not just in the abstract — does a person (or the planning agent) reliably know which
   bucket a given later phase belongs in?
3. **Only then, evaluate `build.phase-each`.** Whether `graph/workflow-graph.yaml` needs a schema
   change to formally support graduating a fog entry into a new phase mid-build is a separate,
   later question — and it inherits Phase 20's own finding on the recovery ladder: a loop that
   doesn't cleanly fit the graph's flat, provenance-ledger model stays prose, correctly, rather
   than being forced into a shape it doesn't hold. If step 1 and 2 fully close the gap without a
   graph change, that is the better outcome, not a fallback.

## 5. Open questions this sketch deliberately leaves open

- Does the fog-or-phase test hold up against a real task, or does Level 4 planning's existing
  `/sparkle:design` step already cover the same ground under a different name? (§ 2's "milder
  failure mode" possibility.)
- If a graph change is eventually warranted, does provenance recording for a graduated phase reuse
  `build.phase-each`'s existing entered/completed row shape, or does graduation need its own
  ledger event distinct from a normal phase transition?
- Is "not yet specified" scoped per-task (this Level 4 effort's own fog) or could it ever apply
  across tasks (a roadmap-level fog, closer to wayfinder's original scope)? Nothing in § 2's
  evidence points at the roadmap-level case being real — noted only so a future reader doesn't
  assume it was considered and rejected; it simply hasn't been asked yet.

None of these are answered here. They're the spike's job, not this document's.
