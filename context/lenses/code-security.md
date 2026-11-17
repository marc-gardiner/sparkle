# Lens: code-security

> *Is the code free of the known classes of security flaw?*
> One of `build-standards-agent`'s lenses. It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.
>
> **Standards:** OWASP ASVS 5.0.0 is the pinned standard (every item carries its requirement
> number). The [OWASP Top 10:2025](https://top10.owasp.org/2025/) is the second named standard
> (checked 2026-11-08; the official site lists it as the current edition): its ten categories
> are mapped in § OWASP Top 10:2025 further down, and `§ OWASP Top 10:2025 rows` holds the rows added for them. A newer
> edition is a deliberate edit, never a silent update.

```
┌─────────────────────────────────────────────────────────────────┐
│ SECURITY REVIEW IS NON-NEGOTIABLE                                │
│                                                                   │
│ Every standards check that loads this lens includes it.          │
│ Security issues are always Blocker severity unless trivial to fix.│
└─────────────────────────────────────────────────────────────────┘
```

## Code-level questions

- Are there injection risks (SQL, command, XSS)?
- Is user input validated at boundaries?
- Are secrets exposed in code or logs?
- Is sensitive data properly protected?
- Are error messages safe (no stack traces to users)?

## Code-Level Security Checklist

For EVERY file reviewed, check these categories. **Standard:** [OWASP ASVS 5.0.0](https://github.com/OWASP/ASVS/releases/tag/v5.0.0_release), pinned.
`[1.2.4 L1]` cites requirement `v5.0.0-1.2.4` and its ASVS level; `[Sparkle]`: ASVS has no match.
A tag that opens with a Top 10 id (`[A05:2025; 1.2.6 L2]`) names the Top 10:2025 category the row
also answers; a finding on such a row quotes both.
Target level L1, or L2 for auth, payment or personal-data work; every item is checked at both.

### Input Validation
```
□ All user inputs sanitized at system boundaries              [2.2.2 L1]
□ Type, length, format, and range validated                   [2.2.1 L1]
□ Allowlists used over denylists where possible               [2.2.1 L1]
□ Invalid input rejected early (fail fast)                    [Sparkle]
```

### Injection Prevention
```
□ SQL: Parameterized queries only (no string concatenation)   [1.2.4 L1]
□ Command: No shell execution with user data (or properly escaped)  [1.2.5 L1]
□ XSS: Output properly encoded for context (HTML, JS, CSS, URL)     [1.2.1-1.2.3 L1]
□ Path traversal: File paths validated and canonicalized      [5.3.2 L1]
```

### Authentication/Authorization
```
□ Auth uses established libraries (no custom crypto)          [11.2.1 L2]
□ Sessions managed securely (secure cookies, expiration)      [3.3.1 L1, 7.3.1-7.3.2 L2]
□ Permissions checked server-side (not just UI)               [8.3.1 L1]
□ Principle of least privilege applied                        [8.2.1-8.2.2 L1]
```

### Data Protection
```
□ Sensitive data never logged (passwords, tokens, PII)        [16.2.5 L2]
□ Secrets not hardcoded in source                             [13.3.1 L2]
□ Encryption used for sensitive data at rest                  [14.2.4 L2]
□ HTTPS enforced for data in transit                          [12.2.1 L1]
□ Error messages don't expose sensitive info                  [16.5.1 L2]
```

### Security Anti-Patterns
```
❌ Blocker if found:
- eval()/exec() with any external input                       [1.3.2 L1]
- SQL string concatenation                                    [1.2.4 L1]
- Disabled SSL/TLS verification                               [12.3.2 L2]
- Hardcoded credentials or API keys                           [13.3.1 L2]
- Deprecated crypto algorithms (MD5, SHA1 for passwords)      [11.4.1 L1, 11.4.2 L2]
- Stack traces exposed to users                               [16.5.1 L2]
```

### Configuration Anti-Patterns (12-Factor)

**Reference**: `${CLAUDE_PLUGIN_ROOT}/context/environment-management.md`. Every item is
`[Sparkle]` except the two marked.

```
❌ Blocker if found:
- Hardcoded API keys, tokens, or secrets                      [13.3.1 L2]
- Hardcoded production URLs or endpoints
- Environment-specific logic in business code (if production then...)
- Database credentials in source code                         [13.3.1 L2]
- Commands that overwrite .env (cp .env.example .env, echo > .env)
- Code that modifies .env files programmatically
- Tests that require overwriting .env to pass

⚠️ Major to fix:
- Hardcoded localhost URLs (use config with defaults)
- Magic numbers for timeouts/limits (use named config)
- Missing .env.example for required variables
- No startup validation for required config
- Tests using .env instead of .env.test or inline vars
```

### OWASP Top 10:2025 rows

Added for the categories the six sections above did not reach (ids, names and CWE numbers come from the
[Top 10:2025](https://top10.owasp.org/2025/); the wording is Sparkle's own). Each row is
something the diff shows. API routes are also read by the `api-security` lens: where a row says
so, that lens's row is the finding's id and this one is not counted twice.

```
A01 Broken Access Control
□ A handler that takes an object id checks this caller may use this object, not only that
  the caller is signed in (API routes: API1:2023)               [A01:2025; 8.2.2 L1]
□ A new route, action or file is denied until a rule allows it; a missing rule never means
  allowed                                                       [A01:2025; 8.2.1 L1]
□ A request that changes state and relies on a cookie session has a forgery defence (a token,
  or a method plus header check the browser cannot send cross-site)  [A01:2025; 3.5.3 L1]
□ A redirect target taken from input is checked against an allowlist [A01:2025; 3.7.2 L2]
□ CORS allows a fixed origin or one checked against an allowlist, never `*` or the request's
  own Origin echoed back on a credentialed route        [A01:2025, A02:2025; 3.4.2 L1]
□ A URL taken from input and fetched by the server is checked against an allowlist of scheme,
  host and port (API routes: API7:2023)                         [A01:2025; 1.3.6 L2]

A02 Security Misconfiguration
□ No default account or password ships, and none is created at start-up [A02:2025; 6.3.2 L1]
□ Debug mode, test routes and sample code are off or absent on the production path
                                                                [A02:2025; 13.4.2 L2]
□ A cookie the change sets carries Secure, HttpOnly (when scripts do not need it) and a
  SameSite value                                [A02:2025; 3.3.1 L1, 3.3.2 L2, 3.3.4 L2]
□ Responses the change adds send the browser security headers the app already sets
  elsewhere (HSTS, nosniff, CSP)                [A02:2025; 3.4.1 L1, 3.4.3 L2, 3.4.4 L2]
□ An XML parser the change builds has external entities and DTDs turned off [A02:2025; 1.5.1 L1]

A03 Software Supply Chain Failures (known-vulnerable components: § Dependency Security Audit)
□ A dependency the change adds comes from the registry the project uses, and its lock file
  changes with the manifest; a version is not left floating     [A03:2025; 15.2.4 L3]
□ A CI or build file the change edits does not run an unpinned third-party action or an
  unverified downloaded script, and does not print a secret     [A03:2025; Sparkle]

A04 Cryptographic Failures
□ A token, id, reset code or key meant to be unguessable comes from a cryptographic random
  source, not Math.random, random or rand                       [A04:2025; 11.5.1 L2]
□ No ECB mode, and encryption is authenticated (GCM or encrypt-then-MAC)
                                                [A04:2025; 11.3.1 L1, 11.3.2 L1, 11.3.3 L2]
□ An IV or nonce is fresh for each message, not a constant or a counter reset on restart
                                                                [A04:2025; 11.3.4 L3]
□ A TLS setting the change adds allows TLS 1.2 or 1.3 only      [A04:2025; 12.1.1 L1]
□ Passwords are hashed with a slow, salted password hash (argon2, bcrypt, scrypt, PBKDF2),
  not a fast hash                                               [A04:2025; 11.4.2 L2]

A05 Injection
□ Data reaching LDAP, XPath, a NoSQL filter, a template or an expression language is
  parameterized or escaped for that interpreter; a template is never built from input
                                   [A05:2025; 1.2.4 L1, 1.2.6 L2, 1.2.7 L2, 1.3.7 L2]
□ A class, method or function name taken from input is checked against an allowlist before it
  is looked up or called                                        [A05:2025; 1.3.2 L1]
□ Input written into an HTTP header or a redirect has its line breaks removed or encoded
                                                                [A05:2025; 1.2.1 L1]

A06 Insecure Design (the category itself is not checked here; see the table)
□ An upload checks size, then extension and content type against what the feature expects,
  and is not stored where the server would run it
                                                [A06:2025; 5.2.1 L1, 5.2.2 L1, 5.3.1 L1]
□ A function that is expensive or can be abused in bulk (sign-up, search, export, message
  send) has a per-caller limit (API routes: API4:2023, API6:2023) [A06:2025; 2.4.1 L2]

A07 Authentication Failures
□ A login, password-reset or one-time-code route limits repeated attempts [A07:2025; 6.3.1 L1]
□ A wrong user and a wrong password give the same message, status and about the same time
                                                                [A07:2025; 6.3.8 L3]
□ A new session token is issued on login, and logout or expiry makes the old one stop
  working on the server                            [A07:2025; 7.2.4 L1, 7.4.1 L1]
□ A signed token is verified before its contents are used: signature, an allowlist of
  algorithms, expiry and audience      [A07:2025; 9.1.1 L1, 9.1.2 L1, 9.2.1 L1, 9.2.3 L2]
□ Password rules set a minimum length, impose no composition rules, and reject the most
  common passwords                                 [A07:2025; 6.2.1 L1, 6.2.4 L1]

A08 Software or Data Integrity Failures
□ Untrusted bytes are not turned back into objects with a format that restores arbitrary
  types (pickle, Java serialization, BinaryFormatter, unsafe YAML load)
                                                                [A08:2025; 1.5.2 L2]
□ Code, a plugin or an update that is downloaded has its checksum or signature verified
  before it runs                                                [A08:2025; Sparkle]
□ A script or stylesheet loaded from another host is a pinned version with an integrity
  attribute                                                     [A08:2025; 3.6.1 L3]
□ A request body is not bound whole onto a stored object; the writable fields are listed
  (API routes: API3:2023)                                       [A08:2025; 15.3.3 L2]

A09 Security Logging & Alerting Failures (logging mechanics: the `observability` lens)
□ A failed login, a refused permission check and a rejected security input each write a log
  line that says who and what, with no secret in it
                                       [A09:2025; 16.3.1 L2, 16.3.2 L2, 16.3.3 L2]
□ User-supplied text written to a log is encoded so it cannot add or fake a line
                                                                [A09:2025; 16.4.1 L2]

A10 Mishandling of Exceptional Conditions (general error handling: the `fault-tolerance` lens)
□ A check that decides access, identity or validity denies when it throws; no catch block
  turns a failed check into a pass or skips it                  [A10:2025; 16.5.3 L2]
□ A change that writes several records either completes as one transaction or undoes every
  step when one fails                                           [A10:2025; 2.3.3 L2]
```

## Dependency Security Audit

**For every dependency, existing and new:** `[A03:2025; 15.2.1 L1]`

### Identify Dependencies Used
- List all dependencies imported/used in changed files
- Note version currently in use (from lock file or dependency file)
- Flag any NEW dependencies added in this phase

### Check for Security Updates
For each dependency, check:
- Changelog/release notes for security patches
- CVE databases for known vulnerabilities
- GitHub Security Advisories
- NPM audit / pip-audit / cargo-audit / go vuln check (as applicable)

### Assess Upgrade Feasibility
For dependencies with available security updates:

| Factor | Assessment |
|--------|------------|
| **Scope** | How many files use this dependency? |
| **Breaking Changes** | API changes between versions? |
| **Test Coverage** | Do tests cover the dependency usage? |
| **Risk Level** | Critical (auth, crypto) vs Low (formatting)? |

### Categorize Recommendations

**IN-SPRINT** (include in current build):
- Minor version bumps (1.2.3 → 1.2.4)
- No breaking changes
- Limited scope (few files affected)
- Critical security fixes

**DEDICATED-TASK** (defer to the `security-debt` roadmap item):
- Major version bumps (1.x → 2.x)
- Breaking API changes
- Wide scope (many files affected)
- Requires extensive testing

## OWASP Top 10:2025

**Second named standard:** [OWASP Top 10:2025](https://top10.owasp.org/2025/), checked
2026-11-08. The ids and names below are copied from the official category pages; every row's
wording is Sparkle's own. Each category is mapped against the seven checklist sections above: **covered** (rows here check
it, or rows here and another lens together do), **partly covered** (rows check part of it and
the last column names the rest), **not checked** (a diff cannot show it, and the last column says
why). Where another lens or dimension owns a part, it is named, not repeated.

| ID | Category | Verdict | Checked by | Not checked here, or owned elsewhere |
|----|----------|---------|------------|--------------------------------------|
| [A01:2025](https://top10.owasp.org/2025/A01_2025-Broken_Access_Control/) | Broken Access Control | covered | Authentication/Authorization (permissions and least privilege); Injection Prevention (path traversal); the added OWASP rows (A01) | API routes also read by `api-security` (API1:2023, API5:2023, API7:2023) |
| [A02:2025](https://top10.owasp.org/2025/A02_2025-Security_Misconfiguration/) | Security Misconfiguration | covered | Data Protection and Security Anti-Patterns (error messages and TLS); Configuration Anti-Patterns (configuration); the added OWASP rows (A02) | API routes also read by `api-security` (API8:2023); infrastructure and cloud settings are not in a code diff |
| [A03:2025](https://top10.owasp.org/2025/A03_2025-Software_Supply_Chain_Failures/) | Software Supply Chain Failures | partly covered | § Dependency Security Audit; the added OWASP rows (A03) | Known-vulnerable packages are read by the `supply-chain` dimension and `scripts/dependency-audit.sh`; the SBOM, build-system access and staged roll-out are process, not diff |
| [A04:2025](https://top10.owasp.org/2025/A04_2025-Cryptographic_Failures/) | Cryptographic Failures | covered | Data Protection (encryption and HTTPS); Security Anti-Patterns (deprecated algorithms and TLS verification); the added OWASP rows (A04) | Key rotation and where keys live are deployment, not diff |
| [A05:2025](https://top10.owasp.org/2025/A05_2025-Injection/) | Injection | covered | Injection Prevention (SQL, command, XSS); Input Validation; Security Anti-Patterns (eval); the added OWASP rows (A05) | Nothing the diff can show is left out |
| [A06:2025](https://top10.owasp.org/2025/A06_2025-Insecure_Design/) | Insecure Design | not checked | the added OWASP rows (A06) check only the two weaknesses it lists that a diff shows (uploads, abuse of costly functions) | Missing or weak control design, threat models and secure design patterns need the design in hand, not a diff; Sparkle has no step that asks for a threat model |
| [A07:2025](https://top10.owasp.org/2025/A07_2025-Authentication_Failures/) | Authentication Failures | partly covered | Authentication/Authorization (libraries and sessions); Data Protection and Security Anti-Patterns (secrets and hard-coded credentials); the added OWASP rows (A07) | API routes also read by `api-security` (API2:2023); whether multi-factor authentication is offered and how recovery works are product decisions, not diff |
| [A08:2025](https://top10.owasp.org/2025/A08_2025-Software_or_Data_Integrity_Failures/) | Software or Data Integrity Failures | covered | the added OWASP rows (A08) | API routes also read by `api-security` (API3:2023); build and release pipelines are under A03 |
| [A09:2025](https://top10.owasp.org/2025/A09_2025-Security_Logging_and_Alerting_Failures/) | Security Logging & Alerting Failures | partly covered | Data Protection (no sensitive data in logs); the added OWASP rows (A09) | Logger, structure and tracing are the `observability` lens's; alert thresholds, retention, tamper protection and playbooks are operations, not diff |
| [A10:2025](https://top10.owasp.org/2025/A10_2025-Mishandling_of_Exceptional_Conditions/) | Mishandling of Exceptional Conditions | covered | Data Protection and Security Anti-Patterns (error messages and stack traces); the added OWASP rows (A10) | Caught, handled and swallowed errors, and async errors, are the `fault-tolerance` lens's |

## Report section

Required in every report when this lens is loaded. The build session parses it at the standards check for
IN-SPRINT and DEDICATED-TASK upgrades. The code-security evidence line comes from
§ Result, not from this section's verdict.

```
## Security Review

### Code-Level Security
- Status: [PASS / ISSUES FOUND]
- Files Reviewed: [N]
- Issues: [list with file:line references, or "None"]

### Dependency Security Audit
- Dependencies in Scope: [N]
- New Dependencies Added: [list or "None"]
- Security Updates Available: [list with current → target versions]

### Upgrade Recommendations

#### IN-SPRINT (fix in current build):
- [dependency]: [current] → [target]
  - Reason: [CVE/security note]
  - Scope: [N files]
  - Breaking: No

#### DEDICATED-TASK (add to the `security-debt` roadmap item):
- [dependency]: [current] → [target]
  - Reason: [CVE/security note]
  - Scope: [N files affected]
  - Breaking Changes: [Yes - details]
  - Suggested Task: "[Create task description]"
  - Priority: [HIGH/MEDIUM/LOW]

### Security Verdict
[PASS / PASS WITH DEFERRED UPGRADES / Blocker ISSUES]
```

## Result

The completion signal's `Lens results:` line gives `code_security: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `code_security: <N>`, the number of findings tagged
`code-security`, under `advise`; `scripts/quality-evidence.sh` reads it from the report the hook
keeps.