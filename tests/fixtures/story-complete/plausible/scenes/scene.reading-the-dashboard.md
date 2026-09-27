```json
{
  "id": "scene.reading-the-dashboard",
  "type": "scene",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "primary_character": "character.indie-dev",
  "location": "location.live-dashboard",
  "object": "object.analytics-tracker",
  "scene_type": ["resolution", "happy-path"],
  "prominence": "major",
  "pass_threshold": 0.85,
  "preconditions": [
    {
      "source": "scene.first-data-arrives",
      "outcome": "first-pageview-recorded"
    },
    {
      "condition": "location.live-dashboard.system_state.has_data == true"
    }
  ],
  "tags": [
    "oss-product-brief",
    "poc",
    "product-spec"
  ],
  "expected_outcomes": [
    {
      "id": "scene.reading-the-dashboard/o1",
      "outcome": "**The character can identify at least one specific, non-obvious insight from the dashboard without applying any filters** — a referrer they did not expect, a page getting unexpected traffic, a country that surprises them. The insight must come from the data, not be inferable without it."
    },
    {
      "id": "scene.reading-the-dashboard/o2",
      "outcome": "**The character reads the full dashboard in under two minutes** — legibility is a product requirement; the dashboard does not require training to interpret."
    },
    {
      "id": "scene.reading-the-dashboard/o3",
      "outcome": "**The character's question (\"what happened this week?\") is answered** — not necessarily completely, but meaningfully; they leave with more useful understanding than they arrived with."
    },
    {
      "id": "scene.reading-the-dashboard/o4",
      "outcome": "**The character does not feel surveilled by their own tool** — they understand exactly what the tool collected; there is no data they did not expect to see; no metric prompts the thought \"wait, how does it know that?\""
    }
  ],
  "connections": {
    "follows_from": [
      "scene.first-data-arrives"
    ],
    "leads_to": [],
    "contrasts_with": [
      "scene.unexplained-spike"
    ],
    "rules_in_effect": [
      "rule.no-personal-data"
    ]
  },
  "world_change": [
    {
      "id": "dashboard-read",
      "description": "Character has successfully used the primary dashboard interface and has a concrete model of their site's audience — referrers, top pages, and country distribution"
    }
  ],
  "character_state": {
    "emotional": "curious",
    "expectation": "the dashboard will answer the question 'what happened this week?' with at least one piece of information they did not already know",
    "fear": "the data will be populated but uninterpretable — rows of numbers with no insight attached, confirming that analytics tools are always more complex than they look"
  },
  "character_state_after": {
    "emotional": "confident",
    "shift": "they close the dashboard with a concrete, non-obvious fact about their audience that they did not have before — the product delivered legible insight without training, and the character now owns a mental model of who reads their site"
  }
}
```

# Scene: Reading the Dashboard

The character opens the dashboard and reads it. This is the core use of the product — not installation, not configuration, but the moment of understanding what the tool collected and what it means. The scene is the "aha moment": the character learns something useful about their site's audience that they did not know before.

This scene is also the primary test of the product's design claim: that the dashboard is legible without training. The character should be able to read their traffic in under a minute and leave with at least one actionable or interesting insight. If they cannot, the product has failed regardless of whether the data is accurate.

## Setup

`character.indie-dev` opens `location.live-dashboard`. It has been running for a week — or at least long enough that the data reflects something meaningful: a published post, a referral from somewhere, a country they did not expect.

The precondition `first-pageview-recorded` is satisfied. The dashboard is fully populated. The character has not looked at it since the first-data scene. They are coming back to it with a genuine question: "what happened this week?"

## The Interaction

The character scans the dashboard top to bottom. They see:

- Unique visitors this week. The number is modest — their site is not large. But it is real, and it is legible.
- A referrer they recognise: a link from a newsletter, or a social post, or another blog. This is the insight. They did not know this traffic was coming from there.
- A top page that is not their homepage. A post from two months ago is getting traffic today. Something linked to it.
- A country they did not expect — a meaningful portion of their audience is not where they assumed.

The character spends ninety seconds on the dashboard. They leave with three pieces of information they did not have when they arrived. None of the three required a query, a filter, or a trained eye. They appeared at the top of the page, in the order of relevance, without decoration.

The character is not converting these insights into action. They are not A/B testing. They are not building a funnel. They are understanding their audience. That is the whole job of this product for this character.

## Expected Outcomes

- **The character can identify at least one specific, non-obvious insight from the dashboard without applying any filters** — a referrer they did not expect, a page getting unexpected traffic, a country that surprises them. The insight must come from the data, not be inferable without it.
- **The character reads the full dashboard in under two minutes** — legibility is a product requirement; the dashboard does not require training to interpret.
- **The character's question ("what happened this week?") is answered** — not necessarily completely, but meaningfully; they leave with more useful understanding than they arrived with.
- **The character does not feel surveilled by their own tool** — they understand exactly what the tool collected; there is no data they did not expect to see; no metric prompts the thought "wait, how does it know that?"

## When It Goes Wrong

**The dashboard is populated but the character cannot extract an insight.** All traffic is "Direct / None." No referrer is visible. The top page is the homepage. The character learns that some number of people visited, but not why or from where. This is not a product failure — it is a data failure. The traffic genuinely has no referrer. But it feels like a failure, and the character loses trust.

**The character sees a metric they did not expect and cannot explain.** Not an anomaly in the data — an unexpected metric category. "Session duration: 0 seconds" for every visit. This produces confusion, not insight. The character's relationship to the dashboard becomes suspicious.

**The character cannot remember why the referrer traffic arrived.** They published something, someone linked it, traffic came — but they did not write it down and the dashboard only shows the traffic, not the context. The tool did its job; the character's workflow did not. The insight is present but unactionable without the character's own memory.

## World Change

After this scene:

- `character.indie-dev` has `dashboard_read: true` — they have successfully used the product's primary interface
- The character now has a model of their audience: where they come from, what they read, roughly which countries they are in
- The product has delivered its core value: aggregated, privacy-respecting insight about a small site's traffic
- No world state changes in the system — the dashboard is read-only; reading it produces no new data

## Connections

- Follows from: `scene.first-data-arrives`
- Contrasts with: `scene.unexplained-spike`
- Rules in effect: `rule.no-personal-data`
