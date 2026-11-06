# Lens: code-security

> *Is the code free of the known classes of security flaw?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at Major at most: advise never blocks.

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
Target level L1, or L2 for auth, payment or personal-data work; every item is checked at both.

### 1. Input Validation
```
□ All user inputs sanitized at system boundaries              [2.2.2 L1]
□ Type, length, format, and range validated                   [2.2.1 L1]
□ Allowlists used over denylists where possible               [2.2.1 L1]
□ Invalid input rejected early (fail fast)                    [Sparkle]
```

### 2. Injection Prevention
```
□ SQL: Parameterized queries only (no string concatenation)   [1.2.4 L1]
□ Command: No shell execution with user data (or properly escaped)  [1.2.5 L1]
□ XSS: Output properly encoded for context (HTML, JS, CSS, URL)     [1.2.1-1.2.3 L1]
□ Path traversal: File paths validated and canonicalized      [5.3.2 L1]
```

### 3. Authentication/Authorization
```
□ Auth uses established libraries (no custom crypto)          [11.2.1 L2]
□ Sessions managed securely (secure cookies, expiration)      [3.3.1 L1, 7.3.1-7.3.2 L2]
□ Permissions checked server-side (not just UI)               [8.3.1 L1]
□ Principle of least privilege applied                        [8.2.1-8.2.2 L1]
```

### 4. Data Protection
```
□ Sensitive data never logged (passwords, tokens, PII)        [16.2.5 L2]
□ Secrets not hardcoded in source                             [13.3.1 L2]
□ Encryption used for sensitive data at rest                  [14.2.4 L2]
□ HTTPS enforced for data in transit                          [12.2.1 L1]
□ Error messages don't expose sensitive info                  [16.5.1 L2]
```

### 5. Security Anti-Patterns
```
❌ Blocker if found:
- eval()/exec() with any external input                       [1.3.2 L1]
- SQL string concatenation                                    [1.2.4 L1]
- Disabled SSL/TLS verification                               [12.3.2 L2]
- Hardcoded credentials or API keys                           [13.3.1 L2]
- Deprecated crypto algorithms (MD5, SHA1 for passwords)      [11.4.1 L1, 11.4.2 L2]
- Stack traces exposed to users                               [16.5.1 L2]
```

### 6. Configuration Anti-Patterns (12-Factor)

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

## Dependency Security Audit

**For ALL dependencies (existing and new), you MUST:** `[15.2.1 L1]`

### Step 1: Identify Dependencies Used
- List all dependencies imported/used in changed files
- Note version currently in use (from lock file or dependency file)
- Flag any NEW dependencies added in this phase

### Step 2: Check for Security Updates
For each dependency, check:
- Changelog/release notes for security patches
- CVE databases for known vulnerabilities
- GitHub Security Advisories
- NPM audit / pip-audit / cargo-audit / go vuln check (as applicable)

### Step 3: Assess Upgrade Feasibility
For dependencies with available security updates:

| Factor | Assessment |
|--------|------------|
| **Scope** | How many files use this dependency? |
| **Breaking Changes** | API changes between versions? |
| **Test Coverage** | Do tests cover the dependency usage? |
| **Risk Level** | Critical (auth, crypto) vs Low (formatting)? |

### Step 4: Categorize Recommendations

**IN-SPRINT** (include in current build):
- Minor version bumps (1.2.3 → 1.2.4)
- No breaking changes
- Limited scope (few files affected)
- Critical security fixes

**DEDICATED-TASK** (defer to product.md):
- Major version bumps (1.x → 2.x)
- Breaking API changes
- Wide scope (many files affected)
- Requires extensive testing

## Report section

Required in every report when this lens is loaded. The build session parses it at Step 8a for
IN-SPRINT and DEDICATED-TASK upgrades. The Trust Ledger's `standards.security` comes from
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

#### DEDICATED-TASK (add to product.md):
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
`code-security`, under `advise`; the build session copies it into the Trust Ledger as
`standards.security`.