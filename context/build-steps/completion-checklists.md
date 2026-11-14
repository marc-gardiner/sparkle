## Phase Completion Checklist

```
✓ PHASE [X] BUILD COMPLETE

Subagents executed:
- [x] TDD Agent: [N] tests across [M] files (RED→GREEN), initial implementation complete (secure by design)
- [x] Affected Tests (Step 7.0): [N] tests, [F] fixes, mode: [affected | full-suite fallback]
- [x] Integration Verification:
      - Tests: PASS ([N]/[N] passing)
      - Build: PASS
      - Lint: PASS
- [x] Standards Agent (Step 8a): PASS
- [x] Security Review: PASS [or DEFERRED UPGRADES: N]
- [x] Adversarial Verifier (Step 8b): mutation [K]/[M] killed, [N] edge-case tests added, [S] survivor(s) logged
- [x] Documentation: Updated

Build & Quality Summary:
- [x] All tests passing: [N] tests
- [x] Build verification: PASS (command: [build command])
- [x] Lint verification: PASS (command: [lint command])
- [x] Type checking: PASS (if applicable)

Security Summary:
- [x] Code-level security: Verified (XSS, SQL injection, etc.)
- [x] Dependency audit: [N] dependencies reviewed
- [x] IN-SPRINT upgrades: [N] applied (or "None needed")
- [x] DEDICATED-TASK upgrades: [N] deferred to the security-debt roadmap item (or "None")

Git Operations:
- [x] Phase committed to <type>/<slug>
- [x] Task branch pushed to remote (no PR — /sparkle:close opens it)

Sparkle files:
- [x] tasks/<slug>.md phase marked complete; this phase's Trust Ledger block written (`phase_gate: pending`)
- [x] profile.md updated (if a command, the layout, a test pattern or the stack changed)
- [x] security-debt roadmap item updated (if any upgrade deferred)
- [x] All Sparkle file updates committed on <type>/<slug>

Status: PHASE_COMPLETE
Next: Review commit → /sparkle:build for next phase

Next likely: /sparkle:build <slug>   (in a fresh session)
```

---

## Final Phase Completion Checklist (All Phases Done)

```
✓ ALL IMPLEMENTATION PHASES COMPLETE

Implementation:
- [x] All [N] phases complete
- [x] All tests passing: [count]
- [x] All builds passing: verified each phase
- [x] All linting passing: verified each phase
- [x] All standards checks passed
- [x] All security reviews passed
- [x] All adversarial verifications clean (survivors logged to the Trust Ledger)

Build & Quality Summary (All Phases):
- [x] Tests: [count] total tests passing
- [x] Build: All phases verified
- [x] Lint: All phases verified
- [x] Type checking: All phases verified (if applicable)

Security Summary (All Phases):
- [x] Code-level vulnerabilities: None (verified each phase)
- [x] Total dependencies audited: [count]
- [x] IN-SPRINT upgrades applied: [count]
- [x] DEDICATED-TASK upgrades deferred: [count] (see the security-debt roadmap item)

Git Operations:
- [x] All phase commits on <type>/<slug>
- [x] Task branch pushed to remote (no PR — /sparkle:close opens it)

Sparkle files:
- [x] tasks/<slug>.md: All phases marked complete, Status=BUILD_COMPLETE
- [x] security-debt roadmap item: deferred upgrades documented (if any)
- [x] All Sparkle file updates committed on <type>/<slug>

Status: BUILD_COMPLETE
Next: /sparkle:verify to run it the way a user would, then /sparkle:close

Next likely: /sparkle:verify <slug>   (in a fresh session)
```

The final display always ends with the `Next likely:` breadcrumb —
`/sparkle:build <slug>` when phases remain, `/sparkle:verify <slug>` when all
phases are complete.
