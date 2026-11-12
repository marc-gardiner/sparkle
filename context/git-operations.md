# Git Operations Reference

Centralized reference for git operations used throughout the Claude Code workflow.

## Git Environment Detection

### Check if Git Repository

```bash
git rev-parse --git-dir 2>/dev/null
```

**Returns:**
- Success (exit 0): Is a git repository
- Failure (exit 1): Not a git repository

---

### Detect Git Provider

Sparkle targets GitHub only (see § PR/MR Creation).

**Step 1: Check CLI Tool**

```bash
which gh
```

A zero exit code means the CLI is available; non-zero means not found.

**Step 2: Parse Remote URL**

```bash
git remote get-url origin 2>/dev/null
```

**Step 3: Map URL to Provider**

| URL Pattern | Provider |
|-------------|----------|
| `github.com` | GitHub |
| Other/None | Unknown or Local-only |

**Example Logic:**
```bash
REMOTE_URL=$(git remote get-url origin 2>/dev/null)

if [[ "$REMOTE_URL" == *"github.com"* ]]; then
  PROVIDER="GitHub"
else
  PROVIDER="Unknown"
fi
```

---

### Detect Default Branch

Try each method in order until one succeeds. Run each as a **separate** Bash call (no `&&` or `||` chaining):

```bash
# Method 1: From remote HEAD (if remote exists)
git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'
```

```bash
# Method 2: From local repo default
git symbolic-ref --short HEAD
```

```bash
# Method 3: Check for common branch names
git show-ref --verify --quiet refs/heads/main
```

```bash
git show-ref --verify --quiet refs/heads/master
```

Use the first method that returns a result. If Method 3 `main` check succeeds (exit code 0), use `main`. If `master` check succeeds, use `master`. Otherwise default to `develop`.

---

## Working Tree Operations

### Check Working Tree is Clean

```bash
git status --porcelain
```

**Returns:**
- Empty output: Working tree is clean
- Non-empty output: Uncommitted changes exist

**Parse Output:**
```bash
if [[ -z $(git status --porcelain) ]]; then
  echo "Clean"
else
  echo "Dirty"
  git status --porcelain  # List changed files
fi
```

---

### Get Changed Files Count

```bash
# In worktree, count files changed vs. main branch
git diff --stat main | tail -1

# Or just count:
git diff --name-only main | wc -l
```

---

## Worktree Operations

### Worktree Location

Worktrees live under one directory per project, and `scripts/worktree-root.sh` is the only thing that says which. Every command asks it; none repeats the rule:

```bash
WORKTREE_ROOT="$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "$(pwd)" "<metadata_branch>")"
```

It takes the first of these that has a value:

1. A person's own choice: one path in `.sparkle/.local/worktree_root` (gitignored, so it never reaches anyone else).
2. The shared `worktree_root` key in `.sparkle/sparkle-config.md`, read from `<metadata_branch>`. `/sparkle:ignite` writes it as the generic `~/sparkle-wt/<repo-slug>/`.
3. The built-in default, the same `~/sparkle-wt/<repo-slug>/`.

A leading `~` and `<repo-slug>` (the repository's directory name, lower-cased and kebab-cased) are filled in for you. The per-branch directory name is the branch with slashes flattened to hyphens:

```
~/sparkle-wt/myrepo/fix-fix-auth/         ← fix/fix-auth
~/sparkle-wt/myrepo/docs-update-readme/   ← docs/update-readme
```

Worktrees are reserved for task branches, `<type>/<slug>` (`scripts/worktree-setup.sh` refuses any other) — the two admin branches use stash-around-checkout instead (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).

### Create Worktree

Use `scripts/worktree-setup.sh` rather than constructing `mkdir -p`/`git worktree add` by hand — it resolves local-vs-remote-vs-new-branch itself and rejects any base ref not prefixed `origin/` (never off local main). See `commands/build.md` Step 0.5b for the calling convention and what each exit code means.

```bash
SLUG="[slug]"
TYPE="[the task's type in Scout's graph: feat, fix, refactor, ...]"
BRANCH="${TYPE}/${SLUG}"
WORKTREE_ROOT="$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "$(pwd)" "${METADATA_BRANCH}")"

git fetch origin
# branch-routing.md § Base Ref by Bucket: task branch → origin/<pr_target>
# (collapsed, == origin/<metadata_branch>); the admin branches → origin/<metadata_branch>.
bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "$(pwd)" "${WORKTREE_ROOT}" "${BRANCH}" "origin/${PR_TARGET}"
```

Omit the fourth argument (base ref) when `${BRANCH}` already exists locally or on `origin` — the script only needs it to cut a genuinely new branch. Exit 0 prints `WORKTREE_PATH=`/`BRANCH=` on stdout; exit 1 is a `git worktree add` failure (e.g. a stale worktree path already exists — `git worktree prune` then retry); exit 2 is a usage error.

---

### List Worktrees

```bash
git worktree list
```

**Output Format:**
```
/path/to/main        [main]
/path/to/worktree    [fix/fix-auth-null-pointer]
```

---

### Remove Worktree

```bash
WORKTREE_PATH="${WORKTREE_ROOT}/${TYPE}-${SLUG}"

# Safe remove (requires clean worktree)
git worktree remove "${WORKTREE_PATH}"

# Force remove (ignores uncommitted changes)
git worktree remove --force "${WORKTREE_PATH}"
```

---

### Prune Stale Worktrees

```bash
git worktree prune
```

Removes worktree administrative files for worktrees that have been deleted manually.

---

## Branch Operations

### Create Branch

```bash
BRANCH="<type>/[task-id]"
git branch "${BRANCH}"
```

---

### Delete Branch

```bash
BRANCH="<type>/[task-id]"

# Safe delete (only if fully merged)
git branch -d "${BRANCH}"

# Force delete (even if not merged)
git branch -D "${BRANCH}"
```

---

### Check if Branch Exists

```bash
BRANCH="<type>/[task-id]"
git show-ref --verify --quiet "refs/heads/${BRANCH}"
```

**Returns:**
- Exit 0: Branch exists
- Exit 1: Branch does not exist

---

## Commit Operations

### Stage All Changes

```bash
git add -A
```

Stages all changes (modified, deleted, new files).

---

### Create Commit with Heredoc Message

```bash
git commit -m "$(cat <<'EOF'
[TASK-ID]: Brief description

## Summary
- Accomplishment 1
- Accomplishment 2

## Details
More context here.

Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
EOF
)"
```

Fill `<executing model name>` with whichever model is actually running the session
(e.g. `Claude Sonnet 5`). Never hardcode one: this template outlives any single model
generation, and a stale name in a commit trailer is permanent once merged. Same rule as
the identity, which is read (`git config user.email`), never guessed.

**Why Heredoc?**
- Preserves multi-line formatting
- Handles special characters
- Ensures commit message consistency

---

### Get Commit SHA

```bash
# Full SHA
git rev-parse HEAD

# Short SHA (7 characters)
git rev-parse --short HEAD
```

---

## Merge Operations

### Merge Branch with No Fast-Forward

```bash
SOURCE_BRANCH="<type>/[task-id]"
git merge "${SOURCE_BRANCH}" --no-ff --no-edit
```

**Flags:**
- `--no-ff`: Always create a merge commit (preserves history)
- `--no-edit`: Use auto-generated merge message

---

### Check for Merge Conflicts

```bash
git merge "${BRANCH}"

# Check exit code
if [[ $? -eq 0 ]]; then
  echo "Merge successful"
else
  echo "Merge conflicts detected"
  git status --porcelain | grep '^UU'  # List conflicted files
fi
```

---

### Abort Merge

```bash
git merge --abort
```

Cancels merge and returns to pre-merge state.

---

### Resolve Conflicts (Automated Strategies)

**Accept Theirs (Main Branch):**
```bash
git checkout --theirs .
git add .
git commit
```

**Accept Ours (Feature Branch):**
```bash
git checkout --ours .
git add .
git commit
```

**Note:** Manual resolution is recommended for production code.

---

## Remote Operations

### Fetch from Remote

```bash
DEFAULT_BRANCH="main"
git fetch origin "${DEFAULT_BRANCH}"
```

---

### Check if Local Branch is Behind Remote

```bash
DEFAULT_BRANCH="main"
BEHIND_COUNT=$(git rev-list HEAD..origin/${DEFAULT_BRANCH} --count)

if [[ "$BEHIND_COUNT" -gt 0 ]]; then
  echo "Local branch is ${BEHIND_COUNT} commits behind remote"
fi
```

---

### Push to Remote

```bash
DEFAULT_BRANCH="main"
git push origin "${DEFAULT_BRANCH}"
```

**Error Handling:**
- Exit 0: Push successful
- Exit 1: Push rejected (usually due to remote changes)

---

### Push with Force-with-Lease (Safer Force Push)

```bash
DEFAULT_BRANCH="main"
git push origin "${DEFAULT_BRANCH}" --force-with-lease
```

**Note:** Only use when you're certain. Prevents overwriting others' work if remote has unexpected changes.

---

## PR Creation

Sparkle only supports GitHub — see CHANGELOG.md for the removal of GitLab/Bitbucket support,
dropped because it had never been exercised by a real run.

### GitHub (gh CLI)

```bash
TITLE="[TASK-ID]: Description"
BODY="Multi-line PR description"
LABEL="sparkle:feature"   # the category label for this PR (see context/pr-conventions.md)

# Ensure the label exists BEFORE attaching it — gh silently drops --label for a
# non-existent label, so the PR would open unlabeled and label routing would break.
gh label create "${LABEL}" --color 0e8a16 --description "Sparkle PR" 2>/dev/null || true

gh pr create \
  --title "${TITLE}" \
  --label "${LABEL}" \
  --body "$(cat <<'EOF'
${BODY}
EOF
)"
```

See `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § *Label provisioning* for the canonical label set, colors, and the `ensure_label` helper. Always provision before `gh pr create --label`.

**Capture PR URL:**
```bash
PR_URL=$(gh pr view --json url -q .url)
```

---

## Utility Functions

### Get Repository Root

```bash
git rev-parse --show-toplevel
```

Returns absolute path to repository root.

---

### Get Current Branch

```bash
git symbolic-ref --short HEAD
```

---

### Count Commits Between Branches

```bash
SOURCE="feat/task-id"
TARGET="main"

# Count commits in source not in target
git rev-list ${TARGET}..${SOURCE} --count
```

---

### List Commits Between Branches

```bash
SOURCE="feat/task-id"
TARGET="main"

# One-line format
git log ${TARGET}..${SOURCE} --oneline

# Full format
git log ${TARGET}..${SOURCE}
```

---

## Error Codes Reference

| Exit Code | Meaning |
|-----------|---------|
| 0 | Success |
| 1 | General error |
| 128 | Not a git repository |
| 128+ | Git-specific errors |

---

## Best Practices

1. **Always check if git repo exists** before running git commands
2. **Use `2>/dev/null`** to suppress errors when probing (e.g., checking remote)
3. **Use `--no-ff`** for merges to preserve history
4. **Use heredoc for multi-line commit messages** to ensure formatting
5. **Verify worktree exists** before operations
6. **Clean up worktrees** after merge to avoid clutter
7. **Use `--force-with-lease`** instead of `--force` for safer force pushes
8. **Check for conflicts** immediately after merge attempts
9. **Provide clear user guidance** when errors occur
10. Route Sparkle writes per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` — never a bare "update Sparkle files" step

---

## Common Patterns

### Pattern: Safe Git Operation with Fallback

```bash
# Try operation, fallback gracefully if fails
git fetch origin main 2>/dev/null || {
  echo "ℹ️  No remote or fetch failed, continuing with local state"
}
```

### Pattern: Check State Before Action

```bash
# Always verify preconditions
if [[ -n $(git status --porcelain) ]]; then
  echo "⚠️  Working tree is dirty"
  exit 1
fi

# Proceed with operation
git checkout main
```

### Pattern: Atomic Operations with Rollback

```bash
# Save state for rollback
CURRENT_BRANCH=$(git symbolic-ref --short HEAD)

# Try operation
git merge feat/branch || {
  # Rollback on failure
  git merge --abort
  git checkout "${CURRENT_BRANCH}"
  exit 1
}
```

---

## Troubleshooting

### Issue: Worktree Already Exists

**Symptom:**
```
fatal: 'path' already exists
```

**Solution:**
```bash
# Remove stale worktree
git worktree remove --force path
git worktree prune

# Recreate
git worktree add -b branch path
```

### Issue: Branch Already Exists

**Symptom:**
```
fatal: A branch named 'feat/x' already exists
```

**Solution:**
```bash
# Use existing branch
git worktree add path feat/x

# Or delete old branch first
git branch -D feat/x
git worktree add -b feat/x path
```

### Issue: Detached HEAD in Worktree

**Symptom:**
Worktree not on any branch.

**Solution:**
```bash
cd worktree-path
git checkout -b feat/branch-name
```

### Issue: Cannot Delete Worktree (in use)

**Symptom:**
```
fatal: 'path' is locked
```

**Solution:**
```bash
# Force remove
git worktree remove --force path
```

---

## Integration with Claude Code Workflow

### INIT Phase
- Detect git environment
- Record the keys in `sparkle-config.md` (`## Git & Branching (v2)`)

### BUILD Phase
- Check working tree clean
- Create worktree for task
- Work in isolated branch
- Create commit after reflection

### CLOSE Phase
- Push feature branch to remote
- Create PR targeting `pr_target` (per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, invariant 5)
- Worktree and branch are cleaned up at the first discovery after the PR merges

**Result:** Clean, automated git workflow with human oversight at merge points.