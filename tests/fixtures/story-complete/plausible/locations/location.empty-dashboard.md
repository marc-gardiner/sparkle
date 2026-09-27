```json
{
  "id": "location.empty-dashboard",
  "type": "location",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "system_state": {
    "script_installed": true,
    "has_data": false,
    "waiting_for": "first pageview"
  },
  "connections": {
    "reached_from": ["location.embed-config"],
    "leads_to": ["location.live-dashboard"],
    "characters_who_visit": ["character.indie-dev"],
    "objects_present": ["object.analytics-tracker"],
    "rules_in_effect": ["rule.no-personal-data"]
  }
}
```

# Location: Empty Dashboard

## What This Place Is

The Plausible dashboard in the state immediately after the script is installed but before any visits have been recorded. The script is live. The collection pipeline is running. Nothing has arrived yet.

This is a distinct location from `location.live-dashboard` because the character's experience here is fundamentally different: they are waiting, not reading. The interface is technically functional — the dashboard exists, the time range selector works, the top-pages table is present — but every metric reads zero.

## The Atmosphere

Anticipatory. The work is done on the character's end. The site is updated, the script is deployed, the tracking is active. Now the character waits for the world to confirm that someone arrived. This is a familiar feeling for anyone who has shipped something and then watched an analytics tool for the first sign of life.

The empty state also carries a quiet reassurance: no data means nothing has gone wrong yet. The rule is being honoured. No personal data has been collected — because no data has been collected at all.

## What Is Present Here

A dashboard with zero values in every metric. A "no data yet" state or a flat line starting from the installation time. The Plausible interface, fully functional, waiting.

## How You Arrive

By opening the Plausible dashboard after deploying the embed script. The script is installed; tracking is active; data has not yet arrived.

## How You Leave

When the first pageview is recorded. The dashboard transitions from `has_data: false` to `has_data: true`. The character is now at `location.live-dashboard`.

## Connections

- Reached from: `location.embed-config`
- Leads to: `location.live-dashboard`
- Objects present: `object.analytics-tracker`
- Rules in effect: `rule.no-personal-data`
