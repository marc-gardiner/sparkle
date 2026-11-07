# Plausible Analytics — Narrative State Machine Universe

## Overview

Plausible is a minimal viable `product-spec` universe modelling the first-week onboarding experience of [Plausible Analytics](https://plausible.io) — an open-source, privacy-respecting web analytics tool. It is a proof-of-concept demonstrating that Story Complete works on a real, publicly documented product without requiring access to internal specs.

The universe models three scenes in sequence: embed the tracking script, watch the first data arrive, read the dashboard at the end of the first week. The adversarial variant (`scene.unexplained-spike`) branches from the third scene and represents the honest limitation of a privacy-first analytics model — the character encounters anomalous traffic she cannot explain, because the tool's privacy model means she never will.

## Canonical Source

Based on: **[Plausible Analytics](https://plausible.io)** — open-source web analytics  
Source material: public product documentation, privacy policy, and UI  
This universe models the product's publicly stated behaviour, not internal implementation details.

## Current Status

**Phase:** 3 — Full Scene Coverage (Complete)  
**Nodes Authored:** 11 (all active)

| Type | Count | Status |
|---|---|---|
| Characters | 1 | active |
| Locations | 3 | active |
| Objects | 1 | active |
| Rules | 1 | active |
| Scenes | 4 | active |
| Stories | 1 | active |


The Pass 3 warnings are known and accepted for this POC universe:
- **INVEST V** — no scene carries `scene_type: happy-path`; the main story is a happy path in substance but the label is absent
- **INVEST T** — `scene.unexplained-spike` (the adversarial scene) is linked via `contrasts_with` from `scene.reading-the-dashboard` but is not in the story's `scenes[]` and does not carry `scene_type: adversarial`; the INVEST T check requires the label on the contrasted node to fire the pass
- **SPIDR R** — all three main scenes reference `rule.no-personal-data`, which has an `escalation_threshold`; this triggers the R-dimension inform: a measurable bound is a rule a first story could relax and a later one enforce. (Before Story Complete's SPIDR gate spec 2.0 this was the P, Performance, inform.)

These warnings reflect intentional POC scope decisions, not authoring errors.

## Design Notes

### Scene Graph

```
scene.embed-tracking-script (threshold)
  └─[script-installed]──► scene.first-data-arrives (standard)
        └─[dashboard-live]──► scene.reading-the-dashboard (resolution)
                                    └─[contrasts_with]──► scene.unexplained-spike (adversarial variant — not in story scenes[])
```

### The Privacy Trade-off

`rule.no-personal-data` is the physics of this world: Plausible does not collect personally identifiable information. This rule is the product's primary value proposition and its primary limitation. The character trusts the tool *because* of this rule. The character cannot explain an anomalous traffic spike *because* of this rule. The same constraint that earns trust also limits insight. The adversarial scene (`scene.unexplained-spike`) is not a failure of the product — it is an honest modelling of the design trade-off.

### Emotional Arc

`story.first-week-with-plausible` declares a full `emotional_arc` — one of the few small universes to do so:

| Scene | Beat |
|---|---|
| `scene.embed-tracking-script` | The character converts thirty seconds of mechanical action into a commitment — hope staked on a single script tag |
| `scene.first-data-arrives` | The zero becomes a number — the specific relief of trust confirmed, not excitement at scale |
| `scene.reading-the-dashboard` | The character arrives with a question and leaves with an answer they did not expect — the product is legible without training |

### Invariants (from `universe.plausible.md`)

**Data cannot precede installation.** `scene.embed-tracking-script` must declare `script-installed`. Nothing in the dashboard arc is reachable until the tracking script is embedded.

**The dashboard must go live before it can be read.** `scene.first-data-arrives` must declare `dashboard-live`. Both `scene.reading-the-dashboard` and `scene.unexplained-spike` depend on this as their entry world-state.

## File Structure

```
universes/plausible/
├── README.md (this file)
├── universe.plausible.md (active)
├── characters/
│   └── character.indie-dev.md (active)
├── locations/
│   ├── location.embed-config.md (active)
│   ├── location.empty-dashboard.md (active)
│   └── location.live-dashboard.md (active)
├── objects/
│   └── object.analytics-tracker.md (active)
├── rules/
│   └── rule.no-personal-data.md (active)
├── stories/
│   └── story.first-week-with-plausible.md (active, onboarding)
└── scenes/
    ├── scene.embed-tracking-script.md (active, threshold)
    ├── scene.first-data-arrives.md (active, standard)
    ├── scene.reading-the-dashboard.md (active, resolution)
    └── scene.unexplained-spike.md (active, adversarial — contrasts_with reading-the-dashboard)
```

## How To Navigate This Universe

**For Stakeholders:** Read `story.first-week-with-plausible` — it summarises the full onboarding journey including the emotional arc without requiring scene-level detail.

**For Designers:** Read `rule.no-personal-data` first — it is both the product's value proposition and the constraint that shapes every scene. Then read the three main scenes in order, then `scene.unexplained-spike` to understand the trade-off at its sharpest.

**For Evaluators/Testers:** This is a small, clean universe for learning the scene fixture format. Start with `scene.embed-tracking-script` (the simplest fixture) and work forward. `scene.unexplained-spike` is the best example of an adversarial case that does not represent a product bug.

---

**Universe Created:** Phase 1 (oss-product-brief POC)  
**Phase 3 Completed:** Phase 1 (small enough to author completely in one pass)  
**Last Updated:** 2026-05-20  
