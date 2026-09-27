```json
{
  "id": "rule.no-personal-data",
  "type": "rule",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "category": "privacy",
  "assertion": "No visitor personal data (IP address, device fingerprint, cookie value, or session identifier) is stored, logged, or transmitted by the analytics-tracker at any point in the collection pipeline. All data is aggregated at the point of collection. A query against any stored data must be unable to reconstruct the behaviour of any individual visitor.",
  "applies_to": ["object.analytics-tracker"],
  "review_frequency": "on-architecture-change",
  "actant_roles": {
    "story.first-week-with-plausible": "Helper"
  },
  "escalation_threshold": "Any stored field that could, in combination with other stored fields, re-identify a visitor across sessions",
  "mitigation": "IP addresses are hashed with a daily-rotating salt and the hash is discarded after the daily unique count is computed. No hash is stored. Cookie jar is never written. Fingerprinting APIs are not called.",
  "tags": ["oss-product-brief", "poc", "product-spec"]
}
```

# Rule: No Personal Data

## What This Rule Enforces

The analytics tracker must not, at any point in the data collection pipeline, produce a record that identifies, or could be used to identify, an individual visitor. This applies to IP addresses, device fingerprints, cookie values, session identifiers, and any derived field that functions as a stable per-visitor identifier.

The rule is satisfied when a database administrator with full read access to the analytics store cannot answer the question: "what did visitor X do on this site across two separate visits?" If the question is answerable, the rule is violated.

This rule exists because the character has a privacy policy that makes a specific promise to their visitors: no tracking. The analytics tool must make that promise keepable. If the tool's data model makes the promise unkind — technically true but ethically hollow — the rule is violated even if no IP address is stored under a field named `ip_address`.

## Consequence of Violation

If this rule is violated, the analytics tool becomes indistinguishable from the tools the character explicitly chose not to use. The character removes it. The privacy policy is either updated (removing the promise) or the tool is removed. There is no middle path — the character's trust is not recoverable by a data minimisation patch after the fact.

## Connections

Governs: `object.analytics-tracker`
Referenced in: `scene.embed-tracking-script`, `scene.first-data-arrives`, `scene.reading-the-dashboard`, `scene.unexplained-spike`
