## Phase Completion Checklist

```
✓ PHASE [X] BUILD COMPLETE

Subagents executed:
- [x] TDD Agent: [N] tests across [M] files (RED→GREEN), initial implementation complete (secure by design)
- [x] Test Batches:
      - Batch 1 [Component A]: [N] tests, [F] fixes, lint: PASS
      - Batch 2 [Component B]: [N] tests, [F] fixes, lint: PASS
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
- [x] DEDICATED-TASK upgrades: [N] deferred to product (or "None")

Git Operations:
- [x] Phase committed to feature/<slug>
- [x] Feature branch pushed to remote (no PR — /sparkle:close opens it)

Sparkle files:
- [x] tasks/<slug>.md phase marked complete; this phase's Trust Ledger block written (`phase_gate: pending`)
- [x] technology.md updated (if technology changes)
- [x] architecture.md updated (if architecture changes)
- [x] product.md updated with security debt (if any deferred)
- [x] All Sparkle file updates committed on feature/<slug>

Status: PHASE_COMPLETE
Next: Review commit → /sparkle:build for next phase

Next likely: /sparkle:build <slug>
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
- [x] DEDICATED-TASK upgrades deferred: [count] (see product.md)

Git Operations:
- [x] All phase commits on feature/<slug>
- [x] Feature branch pushed to remote (no PR — /sparkle:close opens it)

Sparkle files:
- [x] tasks/<slug>.md: All phases marked complete, Status=BUILD_COMPLETE
- [x] product.md: Security debt documented (if any)
- [x] All Sparkle file updates committed on feature/<slug>

Status: BUILD_COMPLETE
Next: /sparkle:verify to run it the way a user would, then /sparkle:reflect, then /sparkle:close

Next likely: /sparkle:reflect <slug>
```

The final display always ends with the `Next likely:` breadcrumb —
`/sparkle:build <slug>` when phases remain, `/sparkle:reflect <slug>` when all
phases are complete.
