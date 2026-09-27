```json
{
  "id": "location.embed-config",
  "type": "location",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "system_state": {
    "script_installed": false,
    "target_site": "character's own site",
    "access_level": "full — character controls this codebase"
  },
  "connections": {
    "reached_from": [],
    "leads_to": ["location.empty-dashboard"],
    "characters_who_visit": ["character.indie-dev"],
    "objects_present": ["object.analytics-tracker"],
    "rules_in_effect": []
  }
}
```

# Location: Embed Config

## What This Place Is

The character's code editor, site template, or CMS theme editor — wherever the HTML `<head>` of the target site is modified. This is not a Plausible interface. It is the character's own environment, briefly, for the purpose of adding one line of script.

The location is significant because it is the only moment in the product flow where the character's site and the analytics tool are in the same context at the same time. After this, they operate independently: visitors load the site, the tracker records what it records, and the dashboard reflects what happened. The embed is the connection between them.

## The Atmosphere

Familiar and low-stakes. The character has been here before — every tool that involves a script tag brings them here. The operation itself takes thirty seconds. What the character is actually doing is making a decision: they are committing to this tool. Adding the script is an act of trust, not just a technical step.

## What Is Present Here

The target site's source code. A `<head>` element waiting for one more child. The Plausible installation instructions, which contain a single code snippet. Nothing else is required.

## How You Arrive

From a Plausible account setup flow, following an instruction that says: "Add this snippet to the `<head>` of every page you want to track." The character has that snippet. They open their editor. They add it.

## How You Leave

By deploying the change. Once the script tag is live on the site, this location has done its job. The character's next destination is `location.empty-dashboard` — the dashboard that is now waiting for its first data point.

## Connections

- Leads to: `location.empty-dashboard`
- Objects present: `object.analytics-tracker`
- Characters who visit: `character.indie-dev`
