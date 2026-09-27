```json
{
  "id": "story.first-week-with-plausible",
  "type": "story",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "character": "character.indie-dev",
  "story_type": "onboarding",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "scenes": [
    "scene.embed-tracking-script",
    "scene.first-data-arrives",
    "scene.reading-the-dashboard"
  ],
  "entry_conditions": [
    { "condition": "character has a Plausible account or self-hosted instance configured" },
    { "condition": "character has write access to the target site's source" }
  ],
  "world_effects": [
    "object.analytics-tracker is active on the character's site",
    "character.indie-dev has read their first week of traffic data",
    "character.indie-dev has confirmed rule.no-personal-data is in effect",
    "character.indie-dev has a working model of who reads their site and from where",
    "the product has delivered its primary value claim: legible, privacy-respecting traffic insight"
  ],
  "connections": {
    "follows_from": [],
    "leads_to": [],
    "contrasts_with": [],
    "foreshadows": []
  },
  "emotional_arc": [
    {
      "scene": "scene.embed-tracking-script",
      "beat": "the character converts thirty seconds of mechanical action into a commitment — the hope that this tool will be different from the ones they abandoned is now staked on a single script tag"
    },
    {
      "scene": "scene.first-data-arrives",
      "beat": "the zero becomes a number and the character experiences the specific relief of trust confirmed — not excitement at scale, but the quiet satisfaction of a tool that did exactly what it said it would"
    },
    {
      "scene": "scene.reading-the-dashboard",
      "beat": "the character arrives with a question and leaves with an answer they did not expect — the insight is non-obvious, the product is legible without training, and the character now owns a mental model of their audience for the first time"
    }
  ]
}
```

# Story: First Week with Plausible

## The Journey

A developer who runs their own site wants to understand whether anyone is reading what they publish — without compromising their visitors' privacy. They have tried other analytics tools before and abandoned each one: too complex, too invasive, or both.

This story begins at `scene.embed-tracking-script`: the character adds a one-line script to their site's `<head>` and deploys it. The act takes thirty seconds. What it means is a decision made: they have chosen this tool and committed to its model.

The story continues at `scene.first-data-arrives`: the character watches the empty dashboard update for the first time. A visitor count that was zero becomes one. The moment is small and significant — the tool is working, the pipeline is intact, the privacy model is holding.

It ends at `scene.reading-the-dashboard`: after a week, the character opens the dashboard and reads it. They learn something specific and non-obvious about their traffic in under two minutes, without consulting documentation. The product has delivered what it claimed to deliver.

The adversarial variant — `scene.unexplained-spike` — is not in the main story sequence. It branches from `scene.first-data-arrives` and returns to the same terminal state. It tests the same rule under different conditions: the character encounters a traffic anomaly they cannot explain, and the tool's privacy model means they never will. The adversarial scene does not end the story differently — it ends it honestly.

## How We Know It Worked

At the conclusion of this story:

1. **The character has a working analytics setup** — the script is deployed, the tracker is collecting, the dashboard is live. This is table stakes. It is also the precondition for everything else.

2. **The character has read their traffic without training** — they opened the dashboard, read it, and extracted a useful insight in under two minutes. The product's legibility claim is validated.

3. **The character trusts the tool** — not blindly, but specifically: they can see that no personal data is present in the dashboard. The rule's assertion is not theoretical; it is visible. The character's privacy policy remains honest.

4. **The product has not overcomplicated the character's life** — the character did not spend an hour in configuration, did not need to read a manual, did not encounter a feature set that made them feel like they were using the wrong tool. Simplicity is a product value, and the story validates it.

## Where It Can Go Wrong

**The character never understands the first insight.** The dashboard is populated but the character cannot determine what the data means. The referrer says "Direct / None" for everything. The top page is the homepage. The country map shows nothing unexpected. The character closes the dashboard having learned nothing they did not already know. This is a failure of the first-week experience, and it may result in the tool being removed before it has had time to accumulate meaningful data.

**The character's privacy policy becomes untrue.** A future version of Plausible changes the data model in a way that violates `rule.no-personal-data`. The character does not notice. Their site now collects data their privacy policy says they do not collect. The story's world_effect ("character has confirmed rule.no-personal-data is in effect") becomes false retroactively. This is the rule's escalation condition.

**The character abandons the tool after the unexplained spike.** They encounter the limitation in `scene.unexplained-spike` — the inability to identify the cause of anomalous traffic — and conclude the tool is insufficient. The product's privacy model, which was a selling point at installation, becomes a source of frustration at the moment of highest curiosity. Churn triggered by design trade-offs, not by bugs.

## Connections

This story is self-contained. It has no `follows_from` — the character's prior analytics experience is backstory, not a preceding story in this universe. It has no `leads_to` — where the character goes after the first week is not modelled here.

At the scene level, `scene.reading-the-dashboard` and `scene.unexplained-spike` are connected by `contrasts_with` — they occur at the same location, interact with the same object, operate under the same rule, and produce qualitatively different character experiences based on the data state they encounter.
