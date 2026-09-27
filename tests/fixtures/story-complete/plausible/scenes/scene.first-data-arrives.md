```json
{
  "id": "scene.first-data-arrives",
  "type": "scene",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "primary_character": "character.indie-dev",
  "location": "location.empty-dashboard",
  "object": "object.analytics-tracker",
  "scene_type": "standard",
  "prominence": "major",
  "pass_threshold": 1.0,
  "preconditions": [
    {
      "source": "scene.embed-tracking-script",
      "outcome": "script-installed"
    },
    {
      "condition": "location.empty-dashboard.system_state.has_data == false"
    },
    {
      "condition": "at least one visitor has loaded the tracked site"
    }
  ],
  "world_change": [
    {
      "id": "first-pageview-recorded",
      "description": "at least one pageview appears in the analytics dashboard; the empty-dashboard state has resolved",
      "outcome_type": "verification"
    },
    {
      "id": "dashboard-live",
      "description": "location.live-dashboard is now the character's analytics home; has_data transitions to true",
      "outcome_type": "state-change"
    }
  ],
  "tags": [
    "oss-product-brief",
    "poc",
    "product-spec"
  ],
  "expected_outcomes": [
    {
      "id": "scene.first-data-arrives/o1",
      "outcome": "**At least one pageview appears in the dashboard without a manual page refresh trigger** — the data arrives; the empty state resolves."
    },
    {
      "id": "scene.first-data-arrives/o2",
      "outcome": "**The data is interpretable without instructions** — the character can read the top-pages entry and understand what it means without consulting documentation."
    },
    {
      "id": "scene.first-data-arrives/o3",
      "outcome": "**No visitor-identifying information is visible** — there is no IP address, no device identifier, no name, no email in the dashboard. The visit is a count, not a record."
    },
    {
      "id": "scene.first-data-arrives/o4",
      "outcome": "**The referrer, if present, is a domain — not a full URL with query parameters** — referrer data is not being over-collected; the tracker is not capturing UTM parameters from personal links."
    }
  ],
  "connections": {
    "follows_from": [
      "scene.embed-tracking-script"
    ],
    "leads_to": [
      "scene.reading-the-dashboard"
    ],
    "contrasts_with": [],
    "rules_in_effect": [
      "rule.no-personal-data"
    ]
  },
  "character_state": {
    "emotional": "anxious",
    "expectation": "the dashboard will update and show a real visitor count — confirming the pipeline is live and the tool is not silently broken",
    "fear": "the zero will persist indefinitely, meaning something is wrong with the installation they cannot diagnose, and the tool will never produce useful data"
  },
  "character_state_after": {
    "emotional": "relieved",
    "shift": "the zero becomes a number — small, but real — and with it arrives the specific relief of confirmed trust: the tool did what it claimed, the privacy rule is visibly holding, and the waiting is over"
  }
}
```

# Scene: First Data Arrives

The empty dashboard becomes a live one. This is the moment the tool becomes real — not because the number is large, but because there is a number at all. The character waited for this. The wait may have been minutes or it may have been a day, depending on how much traffic their site gets. The transition from zero to one is the scene's event.

This scene is not about the data. It is about trust. The character installed this tool because they believed it would do what it claimed. The first data point is the confirmation that the tracking pipeline is working and that the privacy model is holding.

## Setup

The character is at `location.empty-dashboard`. The script has been installed and deployed. The dashboard reads zero on every metric. The precondition `script-installed` is satisfied. A visitor (not the character's own test visit) has loaded the tracked site — or the character has loaded it from a device or browser they know is not blocked.

The character is watching the dashboard. They may have it open in a tab, refreshing occasionally. They may have walked away and returned. Either way, they are about to see the transition.

## The Interaction

The dashboard updates. The visitor count increments. The time-series chart acquires its first data point. The top pages table populates with one row. The referrers table may populate, or it may show "Direct / None" if the visitor navigated to the site without a referrer.

The character sees this. The number is small — possibly one, possibly a few if traffic arrived while they were not watching. What matters is that it is not zero.

The character looks at the data and understands it immediately: someone visited, they came from somewhere, they looked at a page. The dashboard has delivered on its promise of legibility. `rule.no-personal-data` is visibly in effect — the character can see that a visit happened but cannot see who visited.

The location transitions: `has_data` moves from `false` to `true`. The character is now at `location.live-dashboard`.

## Expected Outcomes

- **At least one pageview appears in the dashboard without a manual page refresh trigger** — the data arrives; the empty state resolves.
- **The data is interpretable without instructions** — the character can read the top-pages entry and understand what it means without consulting documentation.
- **No visitor-identifying information is visible** — there is no IP address, no device identifier, no name, no email in the dashboard. The visit is a count, not a record.
- **The referrer, if present, is a domain — not a full URL with query parameters** — referrer data is not being over-collected; the tracker is not capturing UTM parameters from personal links.

## When It Goes Wrong

**The data does not arrive.** The dashboard remains empty despite confirmed visits. The tracker is not firing correctly — most likely a CSP issue, a wrong `data-domain`, or a caching layer stripping the script from the served HTML. The character must return to `scene.embed-tracking-script` and diagnose.

**The data arrives but the character cannot read it.** The dashboard is populated but the character cannot determine which page the visitor viewed or where they came from. This is a dashboard design failure — the primary information is not legible without context. The scene fails its expected outcome.

**The character sees their own test visit alongside real visits.** They cannot distinguish between them. This is correct behaviour — `rule.no-personal-data` ensures that the character's own visit is treated identically to every other visit. The dashboard does not say "you visited this page." It says "someone visited this page." If the character needs to filter their own traffic, Plausible provides an optional browser-based exclusion mechanism; it is not automatic.

## World Change

After this scene:

- `location.empty-dashboard.system_state.has_data: true` — the dashboard is now live
- `location.live-dashboard` is the character's new primary analytics location
- `object.analytics-tracker` has produced its first output: a pageview record that honours `rule.no-personal-data`
- The character has confirmed the tool is working as described

## Connections

- Follows from: `scene.embed-tracking-script`
- Leads to: `scene.reading-the-dashboard`
- Rules in effect: `rule.no-personal-data`
