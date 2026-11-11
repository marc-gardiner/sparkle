# E2E Configuration

This file is created by the setup interview `/sparkle:verify` runs on a project's first browser walk (`context/verify/e2e-init.md`), and edited by hand after that. It carries project-specific E2E infrastructure (base URLs, persona credentials, auth strategy, viewport presets, isolation strategy).

**Companion file**: `.sparkle/sparkle-config.md` `## E2E` section carries project-wide *ergonomic* defaults (default sections, artifact git policy). Keep secrets/infra here; keep ergonomics there.

---

**Status**: [Not Configured | Configured]
**Last Updated**: [YYYY-MM-DD]

## Environments

| Name     | Base URL                            | Default |
|----------|-------------------------------------|---------|
| dev      | https://dev.example.com             | yes     |
| staging  | https://staging.example.com         | no      |

> `/sparkle:verify` refuses to run against environments where `name == "prod"`. There is no override flag — production E2E must be intentionally invoked via a separate (future) command.

## Auth

- **Strategy**: token+fallback
  - `token` — inject localStorage/cookies from `.auth/<persona>.json`, hard-reload. Fastest.
  - `login` — drive the IDP UI. Slower but resilient to expired tokens.
  - `token+fallback` (default) — try token first; on auth failure or 401, fall back to `login` and cache fresh tokens back to `.auth/<persona>.json`.
- **Credential vault**: `.auth/` (must be in `.gitignore`)
- **Token file pattern**: `.auth/<persona>.json`
- **Login selectors** (only when strategy includes `login`):
  - username: `input[name="username"]`
  - password: `input[name="password"]`
  - submit:   `button[type="submit"]`
  - post-login wait: url matches `/` or `/dashboard`

## Persona Map

Each row maps a persona role discovered in the profile's Personas section → a test account → an auth reference (token path or env var name for password).

| Role             | Test Account                  | Auth Reference                       |
|------------------|-------------------------------|--------------------------------------|
| admin            | testadmin@example.com         | .auth/admin.json or $TEST_ADMIN_PW   |
| user             | testuser@example.com          | .auth/user.json                      |

## Viewports

| Name    | Width | Height | Default For      |
|---------|-------|--------|------------------|
| desktop | 1280  | 720    | all non-mobile   |
| mobile  | 375   | 667    | mobile section   |

## Execution

- **max_parallel_tabs**: 4
- **isolation_strategy**: auto          # auto | same-persona-only | incognito
  - `auto` (default) — probes incognito support at run start; falls back to `same-persona-only` if unavailable. Today this always falls back; the Claude-in-Chrome MCP does not yet expose incognito tab creation.
  - `same-persona-only` — explicit conservative. Walkers with the same resolved persona run in parallel; walkers with different personas serialize.
  - `incognito` — reserved for a future Claude-in-Chrome release. Selecting today errors at the phase gate.
- **auth_cookies_to_clear**:            # cookie names to scrub between persona groups
    # - CognitoIdentityServiceProvider.<clientId>.LastAuthUser
    # - CognitoIdentityServiceProvider.<clientId>.accessToken
- **logout_url**: /logout               # path to hit for forced logout (or empty to skip)
- **screenshot_retention**: keep 10 most recent runs
- **default_timeout_ms**: 15000
- **ux_pattern_check**: enabled

## Notes

- The credential vault directory MUST be added to `.gitignore`. E2E artifacts may include screenshots that contain test-account PII; configure `artifact_git_policy` in `sparkle-config.md` accordingly.
- `--persona-override` flags warn when the supplied address does not match the project's documented test-account pattern. Update the Persona Map rather than relying on overrides for repeated runs.