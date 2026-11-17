#### Check for Orphaned Files

**This step is a blocking gate.** Close-out does not proceed until the worktree is clean, because a merge or cleanup would lose whatever is left behind.

Before any merge or cleanup operation, thoroughly check for uncommitted or untracked files that could be permanently lost.

```bash
WORKTREE=[from tasks/<slug>.md header]
cd "${WORKTREE}"

# Get COMPLETE list of all changes - do NOT truncate
echo "=== UNCOMMITTED CHANGES (modified/deleted/staged) ==="
git status --porcelain 2>/dev/null | grep -v "^??"

echo ""
echo "=== UNTRACKED FILES (new files not in git) ==="
git status --porcelain 2>/dev/null | grep "^??"

echo ""
echo "=== STASHED CHANGES (made on this branch) ==="
# git stash list is repo-wide; keep only the stashes made on the task branch
BRANCH=$(git rev-parse --abbrev-ref HEAD)
git stash list | grep -F -e ": WIP on ${BRANCH}:" -e ": On ${BRANCH}:"

# Also check for any work-in-progress
echo ""
echo "=== UNPUSHED COMMITS ==="
git log origin/$(git rev-parse --abbrev-ref HEAD)..HEAD --oneline 2>/dev/null || echo "No remote tracking branch"
```

**Display the full status to the user every time**, so they see what would be lost:
```
WORKTREE STATUS CHECK - CLOSE-OUT GATE

Worktree: ${WORKTREE}
Branch: ${CURRENT_BRANCH}

UNCOMMITTED CHANGES: [count] files
[List ALL files - M=modified, D=deleted, A=added, R=renamed]
  M  src/components/Button.tsx
  M  src/utils/helpers.ts
  D  src/old-file.ts

UNTRACKED FILES: [count] files
[List ALL files - these are NOT in git at all]
  ?? src/new-feature.ts
  ?? tests/new-test.spec.ts
  ?? docs/notes.md

STASHED CHANGES: [count] stashes
[List the stashes made on this branch; stashes from other branches belong to other work and are left out]

UNPUSHED COMMITS: [count] commits
[List commits on branch not yet pushed to remote]
```

---

**CASE A: Worktree is CLEAN (no uncommitted, no untracked, no stashes)**
```
✅ WORKTREE IS CLEAN

No uncommitted changes, untracked files, or stashes detected.
All work has been committed and is safe.

Proceeding to Determine Close Strategy (push & PR, or local merge)...
```
Continue to Determine Close Strategy.

---

**CASE B: UNCOMMITTED CHANGES exist**

```
🚨 UNCOMMITTED CHANGES DETECTED - ACTION REQUIRED

The following [N] files have changes that are NOT committed:

  M  src/components/Button.tsx        (modified)
  M  src/utils/helpers.ts             (modified)
  D  src/old-file.ts                  (deleted)
  A  src/staged-new.ts                (staged but not committed)

⚠️  WARNING: These changes will be PERMANENTLY LOST if not committed.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

OPTIONS:

  1. COMMIT ALL CHANGES (Recommended)
     Stage and commit all uncommitted changes before closing out.
     This preserves your work in the git history.

  2. SHOW DIFF FIRST
     Display the actual changes in each file so you can review
     what would be lost before deciding.

  3. DISCARD ALL CHANGES
     Permanently delete all uncommitted changes and proceed.
     ⚠️  THIS CANNOT BE UNDONE.

  4. ABORT CLOSE-OUT
     Stop the close-out so you can manually review and
     handle changes yourself.

How would you like to proceed? [1/2/3/4]:
```

**If user selects 1 (Commit all):**
```bash
cd "${WORKTREE}"

# Stage ALL changes (modified, deleted, new)
git add -A

# Show what will be committed
echo "The following will be committed:"
git status --short

# Commit with descriptive message
git commit -m "$(cat <<'EOF'
chore: include all uncommitted work before close-out

This commit includes work that was not previously committed
before running /sparkle:close.

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"

# Capture new commit SHA
NEW_SHA=$(git rev-parse HEAD)
echo "Committed: ${NEW_SHA}"
```
Update `tasks/<slug>.md` header with new commit SHA.
**Re-run the orphaned-files check** to verify worktree is now clean before proceeding.

**If user selects 2 (Show diff):**
```bash
cd "${WORKTREE}"

# Show full diff of all uncommitted changes
git diff
git diff --cached  # Also show staged changes
```
Display the diff output, then **re-prompt** with the same options.

**If user selects 3 (Discard):**
```
⚠️  CONFIRM DISCARD

You are about to PERMANENTLY DELETE the following changes:
[List all uncommitted files again]

Type "DISCARD" to confirm, or anything else to cancel:
```

**If user types "DISCARD":**
```bash
cd "${WORKTREE}"
git checkout -- .
git reset HEAD .
```
Continue to check for untracked files.

**If user does not confirm:**
Re-prompt with the original options.

**If user selects 4 (Abort):**
```
Close-out stopped at your request: the worktree still has uncommitted changes. [CLOSE-OUT ABORTED]
Review them with `git status` and `git diff` in ${WORKTREE}.
Fix: commit them (`git add -A`, `git commit -m "your message"`), then run /sparkle:close again.
```
**STOP** - Do not proceed.

---

**CASE C: UNTRACKED FILES exist (after handling uncommitted, or if no uncommitted)**

```
🚨 UNTRACKED FILES DETECTED - ACTION REQUIRED

The following [N] files are NOT tracked by git:

  ?? src/new-feature.ts
  ?? tests/new-test.spec.ts
  ?? docs/notes.md
  ?? .env.local

⚠️  WARNING: These files will be PERMANENTLY DELETED when the worktree is removed.
    They are not in git history and cannot be recovered.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

OPTIONS:

  1. ADD AND COMMIT ALL (Recommended)
     Add all untracked files to git and commit them.
     This preserves them in the git history.

  2. REVIEW FILES FIRST
     Show the contents/first lines of each untracked file
     so you can decide if they're important.

  3. SELECT FILES TO KEEP
     Choose which files to add to git and which to abandon.

  4. ABANDON ALL UNTRACKED
     Delete all untracked files and proceed.
     ⚠️  THIS CANNOT BE UNDONE.

  5. ABORT CLOSE-OUT
     Stop the close-out so you can manually handle files.

How would you like to proceed? [1/2/3/4/5]:
```

**If user selects 1 (Add and commit all):**
```bash
cd "${WORKTREE}"

# Stage all untracked files
git add -A

# Show what will be committed
echo "The following will be committed:"
git status --short

# Commit
git commit -m "$(cat <<'EOF'
chore: include untracked files before close-out

This commit includes files that were not previously tracked
before running /sparkle:close.

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"

NEW_SHA=$(git rev-parse HEAD)
echo "Committed: ${NEW_SHA}"
```
Update `tasks/<slug>.md` header with new commit SHA.
**Re-run the orphaned-files check** to verify worktree is now clean before proceeding.

**If user selects 2 (Review files):**
```bash
cd "${WORKTREE}"

# For each untracked file, show first 10 lines or file info
for file in $(git ls-files --others --exclude-standard); do
    echo ""
    echo "=== ${file} ==="
    if [[ -f "$file" ]]; then
        head -10 "$file"
        LINES=$(wc -l < "$file")
        echo "... (${LINES} total lines)"
    else
        echo "[directory or special file]"
    fi
done
```
Display file previews, then **re-prompt** with the same options.

**If user selects 3 (Select files):**
```
Enter the files you want to KEEP (space-separated), or "all" for all, or "none" to abandon all:

Files:
  1. src/new-feature.ts
  2. tests/new-test.spec.ts
  3. docs/notes.md
  4. .env.local

Your selection (e.g., "1 2" or "all" or "none"):
```
Add selected files to git, remove unselected with `git clean`, then commit.
**Re-run the orphaned-files check**.

**If user selects 4 (Abandon all):**
```
⚠️  CONFIRM ABANDON

You are about to PERMANENTLY DELETE the following files:
[List all untracked files again]

Type "DELETE" to confirm, or anything else to cancel:
```

**If user types "DELETE":**
```bash
cd "${WORKTREE}"
git clean -fd
```
Continue to Determine Close Strategy.

**If user selects 5 (Abort):**
```
Close-out stopped at your request: the worktree still has untracked files. [CLOSE-OUT ABORTED]
Review them with `git status` in ${WORKTREE}.
Fix: add and commit what you want to keep (`git add [files]`, `git commit -m "your message"`), then run /sparkle:close again.
```
**STOP** - Do not proceed.

---

**CASE D: STASHED CHANGES exist**

```
⚠️  STASHED CHANGES DETECTED

The following stashes exist and may contain work you want to keep:

  stash@{0}: WIP on fix/fix-auth-null-pointer: abc123 Some commit message
  stash@{1}: On fix/fix-auth-null-pointer: Experimental changes

These stashes will remain in the repository but may be forgotten.

OPTIONS:
  1. Apply and commit stash(es)
  2. Keep stashes as-is (they'll remain in git)
  3. Drop stashes (delete them)

How would you like to proceed? [1/2/3]:
```

Handle based on selection, then continue checking.

---

**FINAL VERIFICATION before proceeding to Determine Close Strategy:**

```bash
cd "${WORKTREE}"
STATUS=$(git status --porcelain)
STASHES=$(git stash list | grep -F -e ": WIP on ${BRANCH}:" -e ": On ${BRANCH}:")

if [[ -n "$STATUS" ]] || [[ -n "$STASHES" ]]; then
    echo "The worktree is still not clean after handling. [WORKTREE NOT CLEAN]"
    echo "Fix: run git status in ${WORKTREE}, commit or discard what it lists, then run /sparkle:close again."
    exit 1
fi
```

```
✅ WORKTREE VERIFIED CLEAN

All changes have been handled:
- Uncommitted changes: [committed/discarded]
- Untracked files: [committed/deleted]
- Stashes: [applied/kept/dropped]

Proceeding to Determine Close Strategy (push & PR, or local merge)...
```