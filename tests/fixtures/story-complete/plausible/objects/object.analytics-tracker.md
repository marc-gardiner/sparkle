```json
{
  "id": "object.analytics-tracker",
  "type": "object",
  "version": "1.0",
  "status": "active",
  "owned_by": "product-team",
  "tags": ["oss-product-brief", "poc", "product-spec"],
  "connections": {
    "scenes": [
      "scene.embed-tracking-script",
      "scene.first-data-arrives",
      "scene.reading-the-dashboard",
      "scene.unexplained-spike"
    ],
    "rules": ["rule.no-personal-data"],
    "depends_on": []
  }
}
```

# Object: Analytics Tracker

## What This Does

Records anonymised, aggregated pageview data for a website and makes it available in a dashboard. For each page visit, it captures: the page URL, the referrer, the country (derived from IP, which is never stored), the device type, and the browser. It counts unique visitors using a daily hash that is not stored and cannot be reversed. It produces a time-series view of traffic, a referrer breakdown, a top-pages list, and a country map.

The embed is a single `<script>` tag. No cookies are set on the visitor's device. No fingerprint is computed. No session is tracked across pages. No personal data crosses a network boundary.

## What It Does Not Do

It does not track individual visitors across sessions. It does not store IP addresses. It does not set cookies or use local storage. It does not record mouse movements, click events, or scroll depth. It does not integrate with advertising platforms. It does not produce per-user reports. It cannot tell you which visitor triggered a traffic spike — only that a spike occurred and, in aggregate, where the traffic came from.

This is not a limitation to work around. It is the product's primary design decision. The things this object does not do are the reason the character trusts it.

## What It Depends On

A working `<script>` embed on the target site. A running Plausible instance (self-hosted or cloud). Network access between the visitor's browser and the Plausible instance at page load time.

## Connections

- Scenes: `scene.embed-tracking-script`, `scene.first-data-arrives`, `scene.reading-the-dashboard`, `scene.unexplained-spike`
- Rule: `rule.no-personal-data`
