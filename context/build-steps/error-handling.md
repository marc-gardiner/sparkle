## Error Handling

### Worktree Not Found
If Step 0.5 cannot find or create the worktree:
```
The worktree for <slug> is not at the expected path, <worktree_root>/<type>-<slug>/. [WORKTREE NOT FOUND]
Fix: check that <type>/<slug> exists (run /sparkle:spec <slug> if not), then run /sparkle:build <slug> again.
```
Step 0.5b creates the worktree with `scripts/worktree-setup.sh` (`context/git-operations.md` §Create Worktree).
**STOP** - Do not proceed with build.

### Integration Verification Failing After Max Iterations (or a same-failure recurrence, whichever comes first)
If the affected tests, the full suite, the build or the lint still fail after Step 7's
2 fixes — or the loop escalates earlier because the identical failure reproduced right
after a claimed fix (`context/iron-law.md`; the I8 case in
`context/build-steps/step7-integration-verification.md`):
```
⚠️ ESCALATION: Step 7 failing after [N] fix(es)
- Failing check: [affected tests | full suite | build | lint]
- Failing tests or errors: [list]
- Root causes recorded: [one line per fix log]
- Same-failure recurrence: [yes — <reproduction> repeated after a claimed fix | no — budget exhausted]
- Human intervention required before this phase continues
```

### Standards / Adversarial Blocker Issues Persist
If Blocker issues (a standards violation, or a defect an adversarial test exposed)
remain after the fix loop's budget:
```
⚠️ ESCALATION: Blocker review issues unresolved
- Remaining issues: [list]
- Proceeding with issues noted
- Human review recommended before next phase
```
