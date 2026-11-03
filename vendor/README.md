# Vendor Directory

Third-party assets bundled with the plugin so commands and agents can rely on them without runtime downloads.

## axe.min.js (axe-core 4.10.2)

- **Source**: https://cdnjs.cloudflare.com/ajax/libs/axe-core/4.10.2/axe.min.js
- **Upstream repo**: https://github.com/dequelabs/axe-core
- **License**: MPL-2.0 (Mozilla Public License v2.0)
- **Used by**: `agents/e2e-walker-agent.md` — injected via `mcp__claude-in-chrome__javascript_tool` after each navigation that changes URL, then `axe.run()` is called to capture deterministic accessibility violations.
- **Refresh procedure**: bump the version in this README and replace `axe.min.js` with the matching CDN download. Run a `/sparkle:verify` browser walk after refreshing to confirm injection still works (some axe major versions change the runtime API; the walker assumes `window.axe.run()` returns a Promise resolving with `{passes, violations, incomplete}`).