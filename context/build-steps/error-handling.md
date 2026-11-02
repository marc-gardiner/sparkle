## Error Handling

### Worktree Not Found
If Step 0.5 cannot find or create the worktree:
```
❌ ERROR: Worktree not found at expected path
- Expected: <worktree_root>/feature-<slug>/
- Resolution: Verify feature/<slug> exists (run /sparkle:spec if not), then
  re-run /sparkle:build — Step 0.5b creates the worktree with
  scripts/worktree-setup.sh (context/git-operations.md §Create Worktree)
```
**STOP** - Do not proceed with build.

### Batch Test Failures After Max Iterations (or a same-failure recurrence, whichever comes first)
If a batch still fails after 3 iterations — or escalates earlier because the identical
failure reproduced right after a claimed fix (`context/iron-law.md`; the "no re-dispatch
first" case in `context/build-steps/step6-test-execution.md`):
```
⚠️ ESCALATION: Batch [BATCH_NAME] failing after [N] attempt(s)
- Failing tests: [list]
- Attempted fixes: [list]
- Same-failure recurrence: [yes — <reproduction> repeated after a claimed fix | no — budget exhausted]
- Proceeding with other batches
- Human intervention required for this batch
```

### Integration Regression After Batch Completion
If full suite fails after batches pass:
```
⚠️ INTEGRATION REGRESSION DETECTED
- Passing batches caused conflict
- Conflicting tests: [list]
- Spawning focused fix agent...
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
