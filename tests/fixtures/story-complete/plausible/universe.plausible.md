```json
{
  "id": "universe.plausible",
  "type": "universe",
  "version": "1.0",
  "status": "active",
  "genre": "product-spec",
  "universe_role": "standard",
  "owned_by": "platform-team",
  "assertions": [
    {
      "id": "assert.embed-declares-script-installed",
      "type": "outcome_exists",
      "description": "scene.embed-tracking-script must declare script-installed \u2014 the precondition for any data arriving.",
      "subject": "scene.embed-tracking-script",
      "outcome": "script-installed"
    },
    {
      "id": "assert.first-data-declares-dashboard-live",
      "type": "outcome_exists",
      "description": "scene.first-data-arrives must declare dashboard-live \u2014 reading-the-dashboard is meaningless until the dashboard is live.",
      "subject": "scene.first-data-arrives",
      "outcome": "dashboard-live"
    }
  ]
}
```

# Universe: Plausible Analytics

Plausible is a product-spec universe: an open-source web-analytics product
brief expressed as a Narrative State Machine. It exercises the product-spec
genre profile and demonstrates the framework on a real SaaS onboarding flow.

## Invariants

**Data cannot precede installation.** `scene.embed-tracking-script` must
declare `script-installed`. Nothing in the dashboard arc is reachable until
the tracking script is embedded.

**The dashboard must go live before it can be read.**
`scene.first-data-arrives` must declare `dashboard-live`; the
reading-the-dashboard and unexplained-spike scenes depend on a live
dashboard as their entry world-state.
