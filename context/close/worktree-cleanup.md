### Worktree Cleanup (TASK CLOSE-OUT ONLY - If Git Repository)

**ONLY for Mode B (Task Close-Out)** - Skip for Phase Close-Outs.

Read the **Worktree** field from the `tasks/<slug>.md` header (branch tip). If no worktree, skip this step.

Worktrees live under the root `scripts/worktree-root.sh` gives (`${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Worktree Location; default `~/sparkle-wt/<repo-slug>/`), one directory per branch with slashes flattened to hyphens — e.g., `~/sparkle-wt/myrepo/fix-fix-auth-null-pointer/` for `fix/fix-auth-null-pointer`.

Read the **close strategy** determined in `context/close/merge-and-pr.md § Determine Close Strategy`.

#### `push-and-pr` — Preserve Worktree and Branch (DEFAULT)

The PR is open and review may require follow-up commits, so **nothing is removed now**:

```
ℹ️  Worktree and task branch preserved for the open PR.

   Worktree: ${WORKTREE}
   Branch:   ${BRANCH}

   Auto-cleanup: when the PR merges, sparkle removes the worktree and prunes
   at the next discovery (the next /sparkle:* command run).

   Manual cleanup (if needed sooner):
     git worktree remove ${WORKTREE} && git worktree prune
         git branch -d ${BRANCH} && git push origin --delete ${BRANCH}
```

Update the `tasks/<slug>.md` header fields (task-branch checkout):
```markdown
**Worktree Cleaned**: NO (preserved for PR; auto-removed at next discovery after merge)
**Branch Deleted**: NO (preserved for PR)
```

Skip the rest of this step.

---

#### Final safety check (`local-merge` only)

**Before removing the worktree, perform one final check to ensure nothing is lost.**

```bash
WORKTREE=[from tasks/<slug>.md header]
cd "${WORKTREE}"

# Final status check
echo "=== FINAL WORKTREE STATUS CHECK ==="
git status --porcelain
git stash list
```

**If ANY output from status or stash list:**
```
🚨 SAFETY CHECK FAILED - WORKTREE NOT CLEAN

Cannot remove worktree - uncommitted work detected:

[Show output from git status]

This should have been handled by the orphaned-files check. Something may have changed
since then, or the earlier step was skipped.

OPTIONS:
  1. Go back and handle changes (returns to the orphaned-files check)
  2. Abort close-out

How would you like to proceed? [1/2]:
```

Do not remove the worktree until this check passes: removal deletes any uncommitted work for good.
Do not use `--force` to bypass uncommitted changes.

**If worktree is clean:**
```
✅ Final safety check passed - worktree is clean
Proceeding with cleanup...
```

#### Remove Worktree (`local-merge` only)

```bash
WORKTREE=[from tasks/<slug>.md header]

# Attempt normal removal (will fail if not clean - this is intentional)
git worktree remove "${WORKTREE}"
```

**If removal fails:**
```
The worktree could not be removed. It may have uncommitted changes, be locked by another process, or hit a file permission problem. [WORKTREE REMOVAL FAILED]
Error: [git error message]
Fix: run `git status` in ${WORKTREE}, clear what it shows, then run /sparkle:close again.
```
**STOP** - Do not proceed. Never use `--force` as it could destroy uncommitted work.

#### Delete Task Branch (`local-merge` only)

The task branch has been merged locally (into a non-protected target) and is no longer needed.

```bash
BRANCH="[branch from tasks/<slug>.md header]"  # e.g., fix/fix-auth-null-pointer

# Safe delete (only if fully merged)
git branch -d "${BRANCH}"
```

**If delete fails (not fully merged):**
```
⚠️  BRANCH NOT FULLY MERGED

Branch ${BRANCH} contains commits not in the target branch.

This could mean:
- The local merge didn't complete successfully
- There are commits that weren't included in the merge

Unmerged commits:
[Show: git log ${TARGET_BRANCH}..${BRANCH} --oneline]

OPTIONS:
  1. Force delete branch (commits will only exist in reflog for 90 days)
  2. Keep branch for reference
  3. Abort and investigate

How would you like to proceed? [1/2/3]:
```

**If user selects 1 (Force delete):**
```
⚠️  CONFIRM FORCE DELETE

The following commits will no longer have a branch reference:
[List unmerged commits]

Type "FORCE DELETE" to confirm:
```

If confirmed:
```bash
git branch -D "${BRANCH}"
```

**If user selects 2 (Keep):**
```
Branch ${BRANCH} preserved for reference.
You can delete it later with: git branch -D ${BRANCH}
```

**If user selects 3 (Abort):**
Print "The task branch was left as it is. [CLOSE-OUT ABORTED]" and "Fix: run `git log ${TARGET_BRANCH}..${BRANCH} --oneline` to see the unmerged commits, then run /sparkle:close again." **STOP** - Do not proceed.

#### Prune Worktrees (`local-merge` only)

```bash
git worktree prune
```

#### Record Cleanup in the Task File (`local-merge` only)

Update the `tasks/<slug>.md` header fields:

```markdown
**Worktree Cleaned**: YES
**Branch Deleted**: YES
```