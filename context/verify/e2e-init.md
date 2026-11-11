# Verify — first-walk setup: the E2E config interview

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md` (check 2) when a browser
walk starts and `.sparkle/e2e-config.md` is missing. Verify asks the questions itself, one at a
time, writes `.sparkle/e2e-config.md` and the `## E2E` section of `sparkle-config.md`, and then
walks. There is no separate setup command: nothing here runs unless the walk needs it.

The interview gathers project-specific E2E infrastructure: base URLs, auth strategy,
credential vault location, persona-role → test-account map, viewport presets,
parallelism cap, isolation strategy, and screenshot retention.

The `## E2E` section (project-wide ergonomics) is added to `sparkle-config.md` only if it is
not there yet (`§ Add the E2E Section`). Users edit it freely afterwards; nothing overwrites it. A
project with no E2E has no such section.

`commands/verify.md` has already run the preflight and chosen the browser walk, and the phase
gate checked that a journey exists. The interview is part of the gate's check 2; the checks after
it read the file this writes.

---

## When It Runs

- Once per project, the first time a web task reaches the browser walk with no
  `.sparkle/e2e-config.md` (looked up as `e2e-gate.md` says: working tree, the
  `chore/sparkle-admin` tip, then `<metadata_branch>`).
- Never on a later walk: a project that has the file is not asked again. To change the config,
  edit the file by hand; to be asked again, delete it.

## Who Can Be Asked

The interview needs a person. Use the test ignite's Story Complete Spec Gate Offer uses
(`context/ignite/ignite-flow.md`): can anyone be asked? A cloud routine or a `claude -p` run
cannot. Everything else can.

### When nobody can be asked

Write nothing: no `e2e-config.md`, no `## E2E` section, no `.gitignore` edit. Read
the profile and the project's own docs as in § Discover Project Context, then print this block, listing
only the answers that have no default and could not be found, and **STOP** (the walk does not run):

```
SETUP NEEDED: .sparkle/e2e-config.md is missing and nobody can be asked.

Nothing was written. The browser walk needs these answers:
  - Q1  the dev URL to walk (none was found in the project's docs or its Run command)
  - Q6  a test account email and auth reference for each persona: <roles from the profile's Personas, or admin and user>

Every other question has a default (auth token+fallback, vault .auth/, 4 tabs, and so on).

To fix it, run /sparkle:verify <slug> once in an interactive session, where you will be asked,
or write .sparkle/e2e-config.md by hand from templates/e2e-config-template.md.
```

If Q1's URL was found in the project's docs or its Run command, leave Q1 out of the list. The block is printed even
then: persona accounts are never guessed, and the file is what the walk reads.

## Sparkle Integration

**Reads:**
- `.sparkle/profile.md` — its Personas section (used to suggest persona roles) and its `### Run` command under `## Commands` (a port or URL it names is a base-URL hint)
- The project's own README and CONTRIBUTING (found by the probe's `DOCS ===` list) — a dev URL they name

**Creates / updates:**
- `.sparkle/e2e-config.md` — full config per `${CLAUDE_PLUGIN_ROOT}/templates/e2e-config-template.md`, committed on the `chore/sparkle-admin` PR (§ Write the Setup Files)
- `.sparkle/sparkle-config.md` — the `## E2E` section, added only when absent, committed the same way
- `.gitignore` — the credential vault path, when it was missing (an ordinary project file: it rides the task's branch, in verify's own commit)

**Does not touch:**
- `.auth/` — credential vault is the user's job; this setup only records its path
- `ux-patterns.md` — `${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` drafts it, after the walk

## Workflow

### Discover Project Context

Read (silently — for question prefill, not output):
- `.sparkle/profile.md` — extract the role slugs from its `## Personas` section. Each role becomes a row in the persona-map question.
- `.sparkle/profile.md` `### Run`, then the README and CONTRIBUTING — look for a URL or port that could be the dev base URL. The profile holds no URL of its own: the answer is stored in `e2e-config.md`.

If the profile has no `## Personas` section, default to `["admin", "user"]` for the persona prompt.

### Conduct the Interview (One Question at a Time)

Ask each question, wait for the user's answer, validate, store, then move to the next. Echo the running config back to the user every 3-4 questions so they can sanity-check.

Nothing is saved until the final confirmation. A run that is cancelled starts again at Q1.

**Q1. Base URL(s)**

```
Q1/12: What's the primary dev URL for E2E runs?

(This is the URL E2E will navigate to at the start of every run. Examples:
 https://dev.example.com, http://localhost:3000, https://d2u2ygnmvhdf5h.cloudfront.net)

Detected from the project's docs: <if found, prefill suggestion>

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

For each persona role discovered in the profile (or `["admin", "user"]` if none found):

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

On Y, write the files (§ Write the Setup Files). On n, ask which question to revise and re-prompt only that question, then re-render.

### Add the E2E Section

Along with the config file, add this section to `.sparkle/sparkle-config.md` unless a `## E2E`
heading is already there (never overwrite one; the user may have edited it). `sparkle-config-template.md`
does not carry it, so a project that never walks a browser never has it. Set `default_environment`
to the `name` of the environment marked Default in the file you just wrote:

```markdown
## E2E

Project-wide defaults for `/sparkle:verify`. Edit freely. All keys are optional; omitted keys fall back to plugin defaults.

- **default_sections**: happy,mobile   # happy | mobile | negatives | errors | all
- **default_skip_ux_check**: false     # true = treat --skip-ux-check as on by default
- **default_environment**: <default env name>   # an `environments[*].name` from e2e-config.md
- **artifact_git_policy**: ignore      # ignore | commit: whether run-scoped artifacts (screenshots, GIFs) are committed with the report
```

### Write the Setup Files

Both files are Core State, so they land on the rolling `chore/sparkle-admin` PR, not on the
task's branch (`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`). Follow the mechanics in
`${CLAUDE_PLUGIN_ROOT}/commands/roadmap.md` § Admin Write Path (freshness check, stash-around-checkout
in the primary checkout, one commit, push, create or extend the PR, return to the previous branch):

- The primary checkout is the one `scripts/worktree-root.sh` calls MAIN: the parent of
  `git rev-parse --path-format=absolute --git-common-dir`. Verify itself runs in the task's worktree;
  the admin commit is made from MAIN, then verify carries on in the worktree.
- ONE commit, `verify(setup): e2e config for <slug>`, holding `.sparkle/e2e-config.md` and the
  `sparkle-config.md` with the `## E2E` section added. Read `sparkle-config.md` from the
  `chore/sparkle-admin` tip when it is there, else from `<metadata_branch>`, add the section, and
  commit that, so no other edit is lost.
- Add one line to the admin PR's running `## Changes` list: `Set up E2E config (first browser
  walk of <slug>)`. The PR's title, labels and body follow `context/pr-conventions.md`; this commit is
  `additive`.
- If the PR cannot be opened (no `gh`, not signed in), leave the branch pushed, print its URL, and
  carry on with the walk: the files are on that branch, so the walk finds them by the lookup in
  `e2e-gate.md`. Never fall back to committing on the task's branch or on a protected branch.

The walk then reads the files by that lookup, from the `chore/sparkle-admin` tip, until the PR
merges and they reach the task's branch with it.

### Verify .gitignore

After writing, **Grep** `.gitignore` for the vault path. If absent:

```
⚠️  Important: <vault-path> is not in .gitignore. Adding now to protect
   credentials. (You can review with `git diff .gitignore`.)
```

Append the path. If `.gitignore` doesn't exist, create it with the vault path entry. This edit is
in the task's worktree and is not part of the admin commit: verify's own commit (Step 7 of
`e2e.md`) carries it.

### Suggest Next Steps

Print this, then go straight on to the walk:

```
✓ .sparkle/e2e-config.md written (on the chore/sparkle-admin PR).

If the strategy is token or token+fallback, capture pre-auth tokens for at least one persona
before the walk can log in. Typical workflow:
  - Log in to the app manually
  - Export localStorage + cookies to .auth/<persona>.json
  (Specific tooling varies by app — see your team's runbook.)
```

A walk that cannot authenticate says so in its own findings.

---

## Error Handling

| Situation                                          | Behavior                                                              |
|----------------------------------------------------|-----------------------------------------------------------------------|
| User cancels mid-interview                         | Write nothing; do not write a half-built `e2e-config.md`. The walk does not run. The next run starts at Q1 |
| Nobody can be asked                                | Write nothing, print the SETUP NEEDED block, stop (§ When nobody can be asked)       |
| Vault path is not in `.gitignore`                  | Prompt to add; user can decline (warned but not blocked)              |
| The profile has no Personas section           | Default persona prompt to `admin` + `user`; user can add more         |
| User selects `incognito` isolation strategy        | Allow; warn that today the `/sparkle:verify` phase gate will fail; record |
|                                                    | (forward-compatible — works once Claude-in-Chrome adds support)       |
| The admin PR cannot be opened                      | Leave the branch pushed, print its URL, carry on                      |

---

## Notes

- A run that completes the interview with the same answers produces the same `e2e-config.md`.
- Persona roles are case-sensitive throughout Sparkle. Match what the profile's Personas section declares.
