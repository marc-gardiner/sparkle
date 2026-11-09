# Init — the `e2e` subcommand

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/ignite.md` when `/sparkle:ignite e2e` is
invoked. Populates `.sparkle/e2e-config.md` via a one-question-at-a-time interview.
This is a one-time setup per project (re-runnable when the env or persona map
changes).

The interview gathers project-specific E2E infrastructure: base URLs, auth strategy,
credential vault location, persona-role → test-account map, viewport presets,
parallelism cap, isolation strategy, and screenshot retention.

**Note**: this subcommand also adds the `## E2E` section (project-wide ergonomics) to
`sparkle-config.md`, only if it is not there yet (`§ Add the E2E Section`). Users edit
it freely afterwards; a re-run never overwrites it. A project with no E2E has no such section.

`commands/ignite.md` has already run the preflight and classified the subcommand
before loading this file; the phase gate executed
the **Phase Gate: /sparkle:ignite e2e** section of `phase-gates.md`, whose only
behaviour is the soft overwrite prompt in `§ Overwrite Prompt` below.

---

## When It Runs

- Auto-invoked by `/sparkle:ignite`'s default flow on greenfield projects (after `technology.md` is drafted) — only when the user opts in
- Invokable directly any time to update config (`/sparkle:ignite e2e`; re-run prompts before overwriting)

## Sparkle Integration

**Reads:**
- `.sparkle/product.md` — Key Personas section (used to suggest persona roles)
- `.sparkle/technology.md` — Detected base URLs, dev environment hints

**Creates / updates:**
- `.sparkle/e2e-config.md` — full config per `${CLAUDE_PLUGIN_ROOT}/templates/e2e-config-template.md`
- `.sparkle/sparkle-config.md` — the `## E2E` section, added only when absent

**Does not touch:**
- `.auth/` — credential vault is the user's job; this subcommand only records its path
- `ux-patterns.md` — UX patterns belong to `/sparkle:ignite ux`

## Workflow

### Parse Args

`commands/ignite.md` has already consumed the `e2e` token. What remains:

```
Remaining $ARGUMENTS:
  --force      # skip the "config already exists" prompt
  (no args)    # standard interactive run
```

### Overwrite Prompt

The phase gate has no hard checks here. Its only behaviour: if
`.sparkle/e2e-config.md` already exists, prompt:

```
.sparkle/e2e-config.md already exists.

Overwrite? [y/N]:
```

With `--force`, skip the prompt and overwrite.

### Discover Project Context

Read (silently — for question prefill, not output):
- `.sparkle/product.md` — extract Key Personas (`Personas:` or `## Key Personas` section). Each role becomes a row in the persona-map question.
- `.sparkle/technology.md` — look for any URL fields under "Development Environment" or "Deployment" that could be the dev base URL.

If `product.md` is missing or empty, default to `["admin", "user"]` for the persona prompt.

### Conduct the Interview (One Question at a Time)

Ask each question, wait for the user's answer, validate, store, then move to the next. Echo the running config back to the user every 3-4 questions so they can sanity-check.

Nothing is saved until the final confirmation. A run that is cancelled starts again at Q1.

**Q1. Base URL(s)**

```
Q1/12: What's the primary dev URL for E2E runs?

(This is the URL E2E will navigate to at the start of every run. Examples:
 https://dev.example.com, http://localhost:3000, https://d2u2ygnmvhdf5h.cloudfront.net)

Detected from technology.md: <if found, prefill suggestion>

Primary dev URL:
```

After the user answers, ask:

```
Optional: do you have a staging URL for pre-prod smoke runs? (Y/N)
```

If Y, ask for the URL.

**Q2. Auth strategy**

```
Q2/12: How should E2E authenticate?

  1. token         — inject pre-captured tokens from .auth/<persona>.json files.
                     Fastest; requires you to capture tokens before each run.
  2. login         — drive the IDP login UI on every run.
                     Slower but resilient to expired tokens.
  3. token+fallback — try token first; fall back to login on 401.
                     Recommended (default).

Choose [1/2/3] (default: 3):
```

**Q3. Credential vault path**

```
Q3/12: Where do you keep persona auth tokens?

(Default: .auth/ — must be in .gitignore. E2E reads .auth/<persona>.json files
 in token mode and writes refreshed tokens here in token+fallback mode.)

Vault path [.auth/]:
```

After the user answers, **Grep** `.gitignore` for the vault path. If not present, warn:

```
⚠️  Warning: '<vault-path>' is NOT in .gitignore. Auth tokens are sensitive.
   Add it now? [Y/n]:
```

If Y, append the path to `.gitignore`.

**Q4. Token file naming convention**

```
Q4/12: Token file naming convention?

(Default: <persona>.json — e.g., admin.json, user.json. E2E looks up by persona
 role from the persona map below.)

Pattern [<persona>.json]:
```

**Q5. Login flow selectors** (only if auth strategy is `login` or `token+fallback`)

```
Q5/12: Login form selectors (CSS or text-based)

  Username field selector [input[name="username"]]:
  Password field selector [input[name="password"]]:
  Submit button selector  [button[type="submit"]]:

Q5b/12: Post-login wait condition

  How does E2E know login succeeded?
    1. URL matches /
    2. URL matches /dashboard
    3. URL matches custom pattern (you provide)
    4. Specific element appears (you provide selector)

Choose [1/2/3/4]:
```

**Q6. Persona-role → test-account map**

For each persona role discovered in product.md (or `["admin", "user"]` if none found):

```
Q6.<n>/12: Persona role: <role>

  Test account email:
  Auth reference (token path or env var name like $TEST_ADMIN_PW):
```

After all roles, ask:

```
Add another persona role? [y/N]:
```

If y, prompt for role name + test account + auth reference. Repeat until N.

**Q7. Viewport presets**

```
Q7/12: Viewport presets

  Desktop viewport [1280×720]:
  Mobile viewport [375×667 (iPhone SE)]:

Add additional breakpoints? [y/N]:
```

If y, prompt for breakpoint name + width × height.

**Q8. Parallelism cap**

```
Q8/12: Maximum parallel browser tabs?

(E2E may run multiple walker agents in parallel. Each opens its own Chrome tab.
 Higher = faster but more memory. Default: 4)

max_parallel_tabs [4]:
```

**Q9. Isolation strategy**

```
Q9/12: Isolation strategy across personas

  When walkers under DIFFERENT personas would run in parallel, they collide on
  cookies (same Chrome window = shared cookie jar). Options:

  1. auto                — probe for incognito support; fall back to
                           same-persona-only if unavailable. (RECOMMENDED)
  2. same-persona-only   — explicit conservative. Walkers under the same persona
                           run in parallel; different personas serialize.
  3. incognito           — reserved for a future Claude-in-Chrome release.
                           Selecting today errors at the phase gate.

Choose [1/2/3] (default: 1):
```

**Q10. Auth-cookie names** (for cross-persona session reset)

```
Q10/12: Names of auth cookies the app sets on login

(E2E scrubs these cookies between persona groups. Examples for AWS Cognito:
 CognitoIdentityServiceProvider.<clientId>.LastAuthUser
 CognitoIdentityServiceProvider.<clientId>.accessToken)

Enter cookie names one per line; empty line to finish (or just press enter
to skip — E2E will use localStorage.clear() + /logout navigation only):
```

**Q11. Logout URL**

```
Q11/12: Logout URL path?

(E2E navigates here between persona groups to force a fresh session.
 Default: /logout. Set to empty to skip.)

logout_url [/logout]:
```

**Q12. Screenshot retention**

```
Q12/12: Screenshot retention policy?

  1. keep all
  2. keep only findings-related (drop screenshots not referenced in findings)
  3. keep N most recent runs (you specify N)

Choose [1/2/3] (default: 3 with N=10):
```

### Render the Config

Compose `.sparkle/e2e-config.md` from the answers, using `${CLAUDE_PLUGIN_ROOT}/templates/e2e-config-template.md` as the structure. Substitute the answered values into:
- `## Environments` table (one row per URL the user provided; mark the dev URL as Default: yes)
- `## Auth` block (strategy, vault, file pattern, login selectors when applicable)
- `## Persona Map` table (one row per persona)
- `## Viewports` table (defaults plus any extras)
- `## Execution` block (max_parallel_tabs, isolation_strategy, auth_cookies_to_clear, logout_url, screenshot_retention)

Set `**Status**: Configured` and `**Last Updated**: <today, YYYY-MM-DD>`.

### Echo + Confirm

Show the rendered config to the user (full file contents). Ask:

```
Write this to .sparkle/e2e-config.md? [Y/n]:
```

On Y, write the file. On n, ask which question to revise and re-prompt only that question, then re-render.

### Add the E2E Section

After the file is written, add this section to `.sparkle/sparkle-config.md` unless a `## E2E`
heading is already there (never overwrite one; the user may have edited it). `sparkle-config-template.md`
does not carry it, so a project that never sets up E2E never has it. Set `default_environment`
to the `name` of the environment marked Default in the file you just wrote:

```markdown
## E2E

Project-wide defaults for `/sparkle:verify`. Edit freely. All keys are optional; omitted keys fall back to plugin defaults.

- **default_sections**: happy,mobile   # happy | mobile | negatives | errors | all
- **default_skip_ux_check**: false     # true = treat --skip-ux-check as on by default
- **default_environment**: <default env name>   # an `environments[*].name` from e2e-config.md
- **artifact_git_policy**: ignore      # ignore | commit: whether run-scoped artifacts (screenshots, GIFs) are committed with the report
```

### Verify .gitignore

After writing, **Grep** `.gitignore` for the vault path. If absent:

```
⚠️  Important: <vault-path> is not in .gitignore. Adding now to protect
   credentials. (You can review with `git diff .gitignore`.)
```

Append the path. If `.gitignore` doesn't exist, create it with the vault path entry.

### Suggest Next Steps

```
✓ .sparkle/e2e-config.md written.

Next steps:
  1. Capture pre-auth tokens for at least one persona (only needed for token
     or token+fallback strategy). Typical workflow:
       - Log in to the app manually
       - Export localStorage + cookies to .auth/<persona>.json
       (Specific tooling varies by app — see your team's runbook.)

  2. Optionally run /sparkle:ignite ux to scaffold ux-patterns.md
     (E2E's UX-conformance pass requires this file unless you pass
     --skip-ux-check).

  3. When you have a task with a journey doc, run:
       /sparkle:verify <task-slug>
```

---

## Usage

```
/sparkle:ignite e2e           # standard interactive setup
/sparkle:ignite e2e --force   # overwrite an existing e2e-config.md without prompting
```

---

## Error Handling

| Situation                                          | Behavior                                                              |
|----------------------------------------------------|-----------------------------------------------------------------------|
| User cancels mid-interview                         | Write nothing; do not write a half-built `e2e-config.md`. The next run starts at Q1 |
| Vault path is not in `.gitignore`                  | Prompt to add; user can decline (warned but not blocked)              |
| `product.md` is missing                       | Default persona prompt to `admin` + `user`; user can add more         |
| User selects `incognito` isolation strategy        | Allow; warn that today the `/sparkle:verify` phase gate will fail; record |
|                                                    | (forward-compatible — works once Claude-in-Chrome adds support)       |

---

## Notes

- This subcommand is **idempotent**: re-running with the same answers produces the same `e2e-config.md`. Use `--force` to skip the overwrite prompt in CI.
- Persona roles are case-sensitive throughout Sparkle. Match what `product.md` declares.
