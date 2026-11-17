# Quality

The quality topology for the Hello World fixture read as a product with a web UI and an HTTP
API in front of it, and no model calls. `benchmark/harness.py` copies this file into the staged
fixture as `.sparkle/quality.md` when a run's config sets `quality_topology` to it
(`benchmark/README.md`). The fixture's code stays the one-file CLI, so the UI and API lenses find
no surface on a run; what this exercises is the topology: the dimensions raised, lowered and
turned off, and how each reaches the evidence lines. The default fixture run has no
`quality.md` and gets the registry's defaults.

Every entry carries its reason in the comment above it. Dimensions not listed keep the
registry's default (`context/quality-registry.yaml`).

## Topology

```yaml
dimensions:
  # Raised from off: a web UI is held to WCAG 2.2 AA, which the browser walk checks.
  # Kept on purpose, though this fixture has no UI: on a run, verify runs the command, not a
  # browser walk, so the evidence line reads "not covered — no per-phase reading is recorded
  # for it yet". The `enforce` check passes because the registry names a checker. That line is what a project
  # sees when it enforces a dimension nothing measured, so the run keeps showing it. A fixture
  # with a real UI is Phase 15's (docs/quality-programme-design.md § The standards agent's lenses, Item 7b).
  - id: accessibility
    mode: enforce
    standard: "WCAG 2.2 AA (W3C Recommendation, 12 December 2024)"

  # Raised from off: it has a checker, and an API's inputs are where edge cases hide.
  - id: technique-breadth
    mode: advise

  # Raised from off to advise only: nothing measures it yet, so it cannot be enforced (the `enforce` check).
  - id: latency
    mode: advise

  # Does not apply: the product makes no model calls.
  - id: llm-security
    mode: "n/a — the product makes no model calls"

  # Named off, so the trust package says so: the API has no outside consumers yet, and
  # versioning starts at 1.0.
  - id: api-compatibility
    mode: off

  # Named off: the UI is one screen, so there is nothing yet to be consistent with.
  - id: ux-consistency
    mode: off
```
