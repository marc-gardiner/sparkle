# Lens: operability — configuration (12-factor)

> *Can someone who did not write it deploy, configure and run it?* This lens checks the part
> the standards agent always checked: that configuration lives outside the code.
> One of `build-standards-agent`'s lenses. It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

**Reference**: `${CLAUDE_PLUGIN_ROOT}/context/environment-management.md`.

## When it applies

`scripts/quality-lenses.sh` loads this lens when the change has a `service` surface: it handles
requests, runs a background job or calls another service. A command-line script has no
deployment to run, so the lens is skipped for it.

## What to check

- Are all configurable values externalized?
- Are environment variables used for config?
- Are there any hardcoded URLs, ports, or endpoints?
- Are secrets properly externalized (not in code)?
- Are sensible defaults provided for non-sensitive config?
- Is there startup validation for required config?

**Blocker:** a hardcoded production URL or endpoint (a 12-factor violation).

**Major:** hardcoded configuration of any other kind:

```
Symptom: URLs, ports, API endpoints, or environment-specific values embedded in code
Examples:
  - fetch('http://localhost:3000/api')
  - const API_URL = 'https://api.production.com'   (Blocker: production)
  - const timeout = 30000  // without named constant or config
Fix: Use environment variables with config objects
```

A secret or credential in code is the code-security lens's finding (its Data Protection and
Configuration Anti-Patterns sections), not this one's: report it once, there.

## Result

The completion signal's `Lens results:` line gives `operability: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `operability: <N>`, the number of findings tagged `operability`,
under `advise`; `scripts/quality-evidence.sh` reads it from the report the hook keeps.