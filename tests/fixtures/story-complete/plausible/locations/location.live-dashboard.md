```json
{
  "id": "location.live-dashboard",
  "type": "location",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "system_state": {
    "script_installed": true,
    "has_data": true,
    "minimum_data_age": "at least one recorded pageview"
  },
  "connections": {
    "reached_from": ["location.empty-dashboard"],
    "leads_to": [],
    "characters_who_visit": ["character.indie-dev"],
    "objects_present": ["object.analytics-tracker"],
    "rules_in_effect": ["rule.no-personal-data"]
  }
}
```

# Location: Live Dashboard

## What This Place Is

The Plausible dashboard in its operational state — `has_data: true`, metrics populated, time series showing real traffic. This is the location where the analytics tool is being used rather than installed or waited for.

Two qualitatively different scenes occur here: the normal reading scene (`scene.reading-the-dashboard`), where the character interprets traffic they understand, and the adversarial scene (`scene.unexplained-spike`), where the character encounters data they cannot explain. The location is the same; the world state differs only in whether the data makes sense to the character.

## The Atmosphere

Readable. The design contract of Plausible is that a non-expert should be able to read the dashboard without training. The most important number — unique visitors today — is at the top, large, unambiguous. Everything below it is supporting context: where they came from, which pages they read, which countries they are in.

The character's relationship to this dashboard is different from every analytics tool they used before. They can read it in thirty seconds and have a useful picture of their site's reach. They do not feel surveilled by their own tool.

## What Is Present Here

Unique visitor count for the current period. Page view count. Bounce rate. Visit duration. Top pages table. Top referrers table. Countries map. Device and browser breakdown. A time-series chart covering the selected date range. All values are aggregates. No individual visit is visible.

## How You Arrive

From `location.empty-dashboard` when the first pageview is recorded, transitioning `has_data` from false to true. On subsequent visits, by navigating directly to the dashboard URL.

## How You Leave

By closing the browser or navigating away. There is no action taken in this location that produces a world change — the character reads data here, they do not produce it.

## Connections

- Reached from: `location.empty-dashboard`
- Objects present: `object.analytics-tracker`
- Rules in effect: `rule.no-personal-data`
