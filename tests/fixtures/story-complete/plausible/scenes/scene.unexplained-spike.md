```json
{
  "id": "scene.unexplained-spike",
  "type": "scene",
  "version": "1.0",
  "status": "active",
  "scene_type": "adversarial",
  "owned_by": "product-team",
  "primary_character": "character.indie-dev",
  "location": "location.live-dashboard",
  "object": "object.analytics-tracker",
  "pass_threshold": 0.85,
  "prominence": "major",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "preconditions": [
    { "source": "scene.first-data-arrives", "outcome": "first-pageview-recorded" },
    { "condition": "location.live-dashboard.system_state.has_data == true" },
    { "condition": "traffic volume for a recent period is significantly above the character's baseline" }
  ],
  "expected_outcomes": [
    {
      "id": "scene.unexplained-spike/o1",
      "outcome": "**The spike is clearly visible in the time-series chart** — the character can identify the anomaly without being told where to look."
    },
    {
      "id": "scene.unexplained-spike/o2",
      "outcome": "**The top page associated with the spike is identifiable** — the character can determine which content received the unusual traffic."
    },
    {
      "id": "scene.unexplained-spike/o3",
      "outcome": "**The referrer breakdown, while incomplete, is not misleading** — \"Direct / None\" is presented as \"direct or unknown,\" not as \"no referrer\"; the character understands that absence of referrer data is not the same as absence of a referrer."
    },
    {
      "id": "scene.unexplained-spike/o4",
      "outcome": "**The character understands that the limitation is by design, not a bug** — the dashboard does not imply that deeper data is available but hidden behind a paywall or permission wall; the design makes clear that the data does not exist."
    },
    {
      "id": "scene.unexplained-spike/o5",
      "outcome": "**The character does not feel betrayed by the tool** — the limitation was disclosed in the product's documentation and design; the character chose this tool knowing this was its model; encountering the limitation is uncomfortable but not surprising."
    }
  ],
  "connections": {
    "follows_from": ["scene.first-data-arrives"],
    "leads_to": [],
    "contrasts_with": ["scene.reading-the-dashboard"],
    "rules_in_effect": ["rule.no-personal-data"]
  },
  "world_change": [
    {
      "id": "privacy-tradeoff-experienced",
      "description": "Character has directly encountered the concrete cost of the no-personal-data rule — an unexplained traffic spike that aggregate data alone cannot resolve"
    }
  ],
  "character_state": {
    "emotional": "stunned",
    "expectation": "the dashboard will show them what caused the spike — a referrer, a share, something traceable — so they can understand and reproduce the moment",
    "fear": "the tool they chose will turn out to be insufficient at exactly the moment it matters most, leaving them with a confirmed anomaly and no explanation"
  },
  "character_state_after": {
    "emotional": "peaceful",
    "shift": "they sit with the unanswered question long enough to recognise it as the price of the trade they made consciously — the tool did not fail them; the data does not exist; they chose a tool that does not collect it, and that choice still feels correct even when it costs them an answer"
  }
}
```

# Scene: The Unexplained Spike

The dashboard shows a traffic spike: three times the usual daily visitors, concentrated in a two-hour window yesterday. The referrer column shows "Direct / None" for most of it, and a referrer domain the character does not recognise for a smaller portion. The character wants to know what happened. The tool cannot tell them.

This scene is the primary adversarial test of `rule.no-personal-data`. The rule is not violated — but it is felt. The character encounters, for the first time, the concrete cost of the privacy model. They cannot drill down. They cannot see who visited or what they read in sequence. They cannot identify the single visitor who might have shared the link and triggered the spike. The tool is doing exactly what it promised. What it promised is, in this moment, insufficient.

The scene does not end in product failure. It ends in a design trade-off made visible.

## Setup

`character.indie-dev` opens `location.live-dashboard` and immediately sees the spike on the time-series chart. Yesterday's bar is three times the height of the surrounding days. The number of unique visitors for that day is significantly above baseline.

They did not publish anything yesterday. They have not been mentioned in anything they know about. The referrer breakdown shows mostly "Direct / None" — which means either the traffic came directly (typed URL, bookmark, email link without UTM) or the referrer was stripped by HTTPS downgrade. A small portion shows a referrer domain they do not recognise.

The character wants to understand what happened. They open the Plausible dashboard expecting to find an answer.

## The Interaction

The character tries every available filter and view. They look at the referrer domain they do not recognise — it is a URL aggregator or social platform they do not use. They look at the top pages — the spike hit one particular post disproportionately. The post is two years old; they did not share it recently.

They want to know: who shared it? From where? Which single visitor, or group of visitors, triggered the cascade? They cannot answer this. The dashboard does not have that data. `rule.no-personal-data` means no visit-level record was kept. The spike happened; the aggregate is visible; the cause is not.

The character has two responses available to them:

1. Accept the limitation and move on. The spike happened. The post got traffic. It was probably linked somewhere. They may never know where. That is the trade they made.

2. Begin searching externally. They search for the post title in social platforms. They check whether the referrer domain has a public feed. They triangulate from context. They may find the answer — or not.

Either way, the tool has nothing more to offer. It gave them the aggregate. The aggregate is accurate. It is also, in this case, incomplete.

## Expected Outcomes

- **The spike is clearly visible in the time-series chart** — the character can identify the anomaly without being told where to look.
- **The top page associated with the spike is identifiable** — the character can determine which content received the unusual traffic.
- **The referrer breakdown, while incomplete, is not misleading** — "Direct / None" is presented as "direct or unknown," not as "no referrer"; the character understands that absence of referrer data is not the same as absence of a referrer.
- **The character understands that the limitation is by design, not a bug** — the dashboard does not imply that deeper data is available but hidden behind a paywall or permission wall; the design makes clear that the data does not exist.
- **The character does not feel betrayed by the tool** — the limitation was disclosed in the product's documentation and design; the character chose this tool knowing this was its model; encountering the limitation is uncomfortable but not surprising.

## When It Goes Wrong

**The dashboard implies that per-visitor data is available but restricted.** A "Upgrade to Pro" call-to-action appears on the referrer drilldown. The character now believes the data exists but costs money to access. This is a product design failure — `rule.no-personal-data` means the data does not exist; implying it does exist behind a paywall is both a lie and a privacy concern.

**The character concludes the tool is broken.** The spike is real; the data is accurate; but the character interprets the absence of explanation as a malfunction. They file a bug report or uninstall the tool. The scene ends in churn that was caused by insufficient communication of the design model, not by a product defect.

**The character uses external investigation to identify an individual visitor.** They cross-reference the referrer domain's public posts with the time window, find the share, identify the user who shared it. This is outside the tool's scope — the tool did not enable it. But the character now has data that `rule.no-personal-data` was designed to prevent being collected. The rule held; the world did not.

## World Change

After this scene:

- `character.indie-dev` has experienced the concrete cost of the privacy model
- The character's trust in the tool is either deepened (they accepted the trade-off consciously) or strained (they feel the limitation more acutely than they anticipated)
- The spike remains unexplained in the system — no new world state is produced by reading the dashboard
- `rule.no-personal-data` has been empirically validated under adversarial conditions: the tool did not produce per-visitor data even when the character wanted it

## Connections

- Follows from: `scene.first-data-arrives`
- Contrasts with: `scene.reading-the-dashboard` — same location, same object, same rule; different character state and data conditions
- Rules in effect: `rule.no-personal-data` (validated, not violated)
