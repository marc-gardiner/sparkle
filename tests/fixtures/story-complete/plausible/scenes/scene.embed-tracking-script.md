```json
{
  "id": "scene.embed-tracking-script",
  "type": "scene",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "primary_character": "character.indie-dev",
  "location": "location.embed-config",
  "object": "object.analytics-tracker",
  "scene_type": "threshold",
  "prominence": "major",
  "pass_threshold": 1.0,
  "preconditions": [
    {
      "condition": "character has a Plausible account or self-hosted instance"
    },
    {
      "condition": "character has access to the target site's source"
    },
    {
      "condition": "location.embed-config.system_state.script_installed == false"
    }
  ],
  "world_change": [
    {
      "id": "script-installed",
      "description": "tracking script tag is deployed on the target site with correct data-domain; analytics pipeline is active",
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
      "id": "scene.embed-tracking-script/o1",
      "outcome": "**The script tag is present and deployed on the target site** — verifiable by viewing source; the Plausible script URL is in the `<head>`."
    },
    {
      "id": "scene.embed-tracking-script/o2",
      "outcome": "**The Plausible dashboard updates when the character visits their own site** — the installation self-test passes; at least one pageview appears within 30 seconds."
    },
    {
      "id": "scene.embed-tracking-script/o3",
      "outcome": "**No cookies are present in the character's browser after loading the tracked page** — `document.cookie` is empty; local storage contains no Plausible keys."
    },
    {
      "id": "scene.embed-tracking-script/o4",
      "outcome": "**The character's own test visit is not distinguishable from any other visit** — the dashboard shows a pageview; it does not show which visitor triggered it."
    }
  ],
  "connections": {
    "follows_from": [],
    "leads_to": [
      "scene.first-data-arrives"
    ],
    "contrasts_with": [],
    "rules_in_effect": [
      "rule.no-personal-data"
    ]
  },
  "character_state": {
    "emotional": "hopeful",
    "expectation": "the script will work and the dashboard will confirm it within seconds of their first self-test visit",
    "fear": "they have installed yet another tool that will sit unused after one confused session — that the simplicity promise will not survive contact with their actual site"
  },
  "character_state_after": {
    "emotional": "trusting",
    "shift": "the binary outcome resolves in their favour: the script fires, the pageview appears, no cookies land in the browser — the tool did exactly what it said it would, and that small confirmation is enough to move from evaluation to commitment"
  }
}
```

# Scene: Embed the Tracking Script

The character adds one line to their site's `<head>`. Nothing more is required. This scene is short and its outcome is binary: the script is either present and deployed, or it is not. There is no configuration, no options to set, no decision to defer. The complexity of the tool is upstream (installation) and downstream (interpretation). The embed itself is not complex.

What this scene actually is, beneath the technical act, is a commitment. The character has evaluated Plausible — read the documentation, understood the privacy model, confirmed the self-hosting requirements or accepted the cloud pricing — and decided to install it. The thirty-second embed is the physical expression of that decision.

## Setup

`character.indie-dev` is in `location.embed-config` — their site's codebase, open in an editor. They have the Plausible tracking snippet in front of them: a `<script>` tag with a `data-domain` attribute pointing to their site's hostname. The `system_state` is `script_installed: false`.

The character is not uncertain about how to do this. They have added third-party scripts before. The uncertainty, if any, is about whether this tool will justify the installation — whether a week from now they will look at the dashboard and see something useful, or whether this will be another tool that gets uninstalled after one confused session.

## The Interaction

The character pastes the snippet into the `<head>` of their site template. They commit the change. They deploy. The change propagates to the live site in seconds or minutes depending on their hosting setup.

They open the Plausible dashboard in a new tab. The dashboard loads. It is empty — `has_data: false`. The script is installed. No visits have been recorded yet. The rule is being honoured: no data exists because nothing has happened, not because the rule prevents it.

The character may visit their own site once, immediately, to confirm the script is firing. The dashboard should register a visit within a few seconds. If it does, the installation is confirmed. If it does not, there is a misconfiguration somewhere — most likely a wrong domain in the `data-domain` attribute, or a content security policy blocking the script.

## Expected Outcomes

- **The script tag is present and deployed on the target site** — verifiable by viewing source; the Plausible script URL is in the `<head>`.
- **The Plausible dashboard updates when the character visits their own site** — the installation self-test passes; at least one pageview appears within 30 seconds.
- **No cookies are present in the character's browser after loading the tracked page** — `document.cookie` is empty; local storage contains no Plausible keys.
- **The character's own test visit is not distinguishable from any other visit** — the dashboard shows a pageview; it does not show which visitor triggered it.

## When It Goes Wrong

**Wrong domain in `data-domain`.** The script fires but the request goes to the wrong site record in Plausible. The dashboard remains empty. The character checks the browser network tab and sees the request is being made — but no data appears in the dashboard. The fix is to correct the `data-domain` attribute and redeploy.

**Content security policy blocks the script.** The character's site has a CSP header that whitelists external script sources. Plausible's script URL is not on the list. The browser silently drops the script. No pageviews are recorded. The fix requires either adding the Plausible domain to the CSP or self-hosting the script at the same origin.

**The character visits their site from a browser with an ad blocker that blocks Plausible.** The installation test produces zero pageviews. The character concludes the installation failed. It did not — other visitors, without ad blockers, will be tracked normally. The fix is to use a browser without the relevant block list for the self-test, or to accept that some portion of traffic will never be measured.

## World Change

After this scene:

- `location.embed-config.system_state.script_installed: true`
- `object.analytics-tracker` is active on the character's site
- `location.empty-dashboard.system_state.has_data: false` — the dashboard exists and is waiting
- `rule.no-personal-data` is in effect — every visit that the tracker records will honour it
- The character is committed to this tool; the evaluation phase is complete

## Connections

- Leads to: `scene.first-data-arrives`
- Rules in effect: `rule.no-personal-data`
