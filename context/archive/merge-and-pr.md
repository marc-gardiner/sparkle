### Step 5.1: Determine Archive Strategy

Read `archive_strategy`, `pr_target`, `protected_branches`, and `metadata_branch` from `git show <metadata_branch>:.sparkle/sparkle-config.md` (Git & Branching section).

**Protected-branch override (invariant 5 — checked FIRST):**

```
IF the target branch (pr_target) is in protected_branches:
    → Strategy is push-and-pr, regardless of what archive_strategy says.
    → NEVER merge locally into a protected branch.
    → NEVER auto-merge the PR under any condition.
```

**IF archive_strategy is set** (either `push-and-pr` or `local-merge`):
- Use the configured strategy (subject to the protected-branch override above). Continue to Step 5.2.

**IF archive_strategy is NOT set** (key missing or empty) AND the target branch is not protected:
- Ask the user:

```
📦 ARCHIVE STRATEGY NOT CONFIGURED

How would you like to handle completed tasks?

  1. Push & PR (Recommended for teams; mandatory for protected branches)
     Push the feature branch to remote and open a pull request to pr_target.
     The branch is NOT merged locally - the PR review process handles merging.

  2. Local Merge (solo projects with a non-protected target only)
     Merge the feature branch into the target branch locally.
     No push to remote, no PR creation.

How would you like to proceed? [1/2]:
```

- Record the user's choice as `archive_strategy: push-and-pr` (or `local-merge`) in `.sparkle/sparkle-config.md` **edited in the active feature-branch checkout**, so the setting rides this archive's PR (never commit it directly to a protected branch).

- Use the chosen strategy. Continue to Step 5.2.

---

### Step 5.2: Identify Target Branch

```bash
TARGET_BRANCH=[pr_target from sparkle-config.md, e.g., "main" or "dev"]
BRANCH="[the active feature/<slug> branch (task/<slug> for Level 1) from the task file header]"
```

---

## Strategy A: Push & PR (`push-and-pr`)

**IF Archive Strategy = `push-and-pr`** (including when forced by the protected-branch override): Follow Steps 5A.1 through 5A.6. This is the auto-branching sequence steps 5–8 from `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`.

**DO NOT merge locally. DO NOT push the target branch. DO NOT auto-merge the PR.**

#### 5A.1: Push Feature Branch to Remote

```bash
git push origin "${BRANCH}"
```

**If push rejected:**
```
⚠️  PUSH REJECTED

Remote has changes on ${BRANCH} you don't have locally.

Options:
1. Pull and rebase:
   git pull --rebase origin ${BRANCH}
   git push origin ${BRANCH}

2. Force push (DANGEROUS - only if you're sure):
   git push origin ${BRANCH} --force-with-lease

Run /sparkle:archive again after resolving.
```
**STOP** - Do not proceed.

#### 5A.2: Check PR CLI Availability

Detect the provider CLI (`${CLAUDE_PLUGIN_ROOT}/context/git-operations.md`):
- GitHub: `gh` CLI
- GitLab: `glab` CLI
- Bitbucket: `bb` CLI (if exists)

**If the CLI is missing or unauthenticated: HALT before PR creation.** The branch stays pushed — there is **no silent fallback to a direct commit** on the target branch. Display and STOP (do not continue to 5A.3–5A.5; Step 7's preserved-worktree note still applies):

```
⚠️  PR CLI NOT AVAILABLE (or not authenticated)

Your work is safe: branch ${BRANCH} is pushed to the remote.

Open the PR manually:
   [branch URL, e.g., https://github.com/<org>/<repo>/pull/new/${BRANCH}]
   Base: ${TARGET_BRANCH}

Suggested title:  [sparkle:feature] <slug>: [task description]
Suggested body:   [Generated PR description from Step 5A.3]

Install/auth the CLI for automated PR creation:
- GitHub: https://cli.github.com/  (gh auth login)
- GitLab: https://docs.gitlab.com/ee/editor_extensions/gitlab_cli/
```

#### 5A.3: Generate PR Description

Read the reflection and archive documents (branch tip) to create the PR body per the PR conventions (spec §9). Per `context/pr-conventions.md`, lead with **"What this changes"** — release-note framing, not a mechanical restatement of Summary:

```markdown
## What this changes

[1-3 sentences, plain language: what is different about how the product/system
behaves or what it's now capable of, and why that matters — pitched at a reader
who wasn't in the room. Derive this from the task's Specification / acceptance
criteria and the reflection's summary, not from the file list. If the task was
purely internal (a refactor, a dependency bump, no behavior change), say so
plainly: "No product-level change — internal refactor of X for Y reason."]

## Summary

[Extract 3-5 key accomplishments from reflection summary]

## Implementation Phases

- Phase 1: [Name] - [Status]
- Phase 2: [Name] - [Status]
- Phase N: [Name] - [Status]

## Scope

[Paths touched — from git diff --name-only origin/<pr_target>...HEAD (the feature's base ref — branch-routing.md § Base Ref by Bucket; collapsed, == origin/<metadata_branch>), summarized by directory]

## Risk Class

[additive | mutating]
[IF learning consolidation merged/retired/expired/pruned rules, add:]
REVIEW: mutating change — learning consolidation modified/retired existing _learned/ rules.

## Related Slugs

- Task: <slug>
- Feature: <feat-slug or none>

## Test Results

- Total Tests: [count] passing
- Code Review: [status from reflection]
- CI: _pending_ (placeholder — populated by CI)

## Documentation

- Reflection: `.sparkle/reflection/<slug>-reflection.md`
- Archive: `.sparkle/archive/<slug>-archive.md`

## Technical Decisions

[Extract 2-3 key technical decisions from creative docs or reflection]

---

🤖 Generated by [Claude Code](https://claude.com/claude-code)
```

#### 5A.4: Open or Extend the PR

**First check whether the branch already has an open PR** (e.g., `gh pr list --head "${BRANCH}" --state open`).

**If an open PR exists**: the push in 5A.1 already extended it. Update the PR body with the Step 5A.3 description (e.g., `gh pr edit`), ensure labels are present, and skip to 5A.5.

**If no open PR exists**, create one:

**GitHub (gh):**
```bash
# The task description is free text and must never be interpolated into a
# double-quoted assignment (backticks/$() in it would execute during the
# assignment). Route it through the same quoted heredoc the body uses below —
# command substitution captures heredoc output literally, no re-evaluation.
PR_TITLE=$(cat <<'EOF'
[sparkle:feature] <slug>: [task description from tasks/<slug>.md]
EOF
)

# Provision the label before attaching — gh silently drops --label for a
# non-existent label (see context/pr-conventions.md § Label provisioning).
gh label create "sparkle:feature" --color 0e8a16 --description "Sparkle: feature/task work" 2>/dev/null || true

gh pr create \
  --base "${TARGET_BRANCH}" \
  --head "${BRANCH}" \
  --title "${PR_TITLE}" \
  --label "sparkle:feature" \
  --body "$(cat <<'EOF'
[Generated PR description from Step 5A.3]
EOF
)"
```

If learning consolidation changed `_learned/` files, also provision and attach the learning label:
```bash
gh label create "sparkle:learning-consolidation" --color 5319e7 --description "Sparkle: learned-rule consolidation" 2>/dev/null || true
# add: --label "sparkle:learning-consolidation"
```
(If the CLI genuinely can't manage labels, proceed without — the title prefix still conveys the category.)

**GitLab (glab):**
```bash
# Same shell-injection guard as the GitHub block above: route through a
# quoted heredoc rather than a double-quoted assignment.
MR_TITLE=$(cat <<'EOF'
[sparkle:feature] <slug>: [task description from tasks/<slug>.md]
EOF
)

glab mr create \
  --target-branch "${TARGET_BRANCH}" \
  --source-branch "${BRANCH}" \
  --title "${MR_TITLE}" \
  --description "$(cat <<'EOF'
[Generated PR description from Step 5A.3]
EOF
)"
```

**Bitbucket (bb):**
```bash
# Same shell-injection guard as the GitHub block above: route through a
# quoted heredoc rather than a double-quoted assignment.
PR_TITLE=$(cat <<'EOF'
[sparkle:feature] <slug>: [task description from tasks/<slug>.md]
EOF
)

bb pr create \
  --title "${PR_TITLE}" \
  --description "$(cat <<'EOF'
[Generated PR description from Step 5A.3]
EOF
)"
```

CODEOWNERS routing happens automatically if `.github/CODEOWNERS` declares owners for `.sparkle/` paths.

#### 5A.5: Capture PR URL

Store the PR URL returned by the CLI command.

Update `tasks/<slug>.md` header **in the feature-branch checkout** (commit and push so the PR carries it):
```markdown
**PR Created**: YES
**PR URL**: [url]
```

#### 5A.6: Done

Continue to **Step 7**. Note: in push-and-pr mode, the worktree and feature branch are preserved for the PR — they are auto-removed at the first discovery after the PR merges (spec §10).

---

## Strategy B: Local Merge (`local-merge`) — NON-PROTECTED TARGETS ONLY

**IF Archive Strategy = `local-merge`**: first re-verify the gate —

```
IF TARGET_BRANCH is in protected_branches:
    → STOP. Local merge into a protected branch is forbidden (invariant 5).
    → Switch to Strategy A (push-and-pr).
```

Local merge remains valid only for non-protected targets (typically solo projects with no branch protection). Follow Steps 5B.1 through 5B.5.

**DO NOT push to remote. DO NOT create a PR.**

#### 5B.1: Checkout Target Branch

```bash
git checkout "${TARGET_BRANCH}"
```

#### 5B.2: Fetch Latest Changes (if remote exists)

```bash
git fetch origin "${TARGET_BRANCH}" 2>/dev/null || true
```

Check if local branch is behind remote:
```bash
git rev-list HEAD..origin/${TARGET_BRANCH} --count
```

**If behind remote (count > 0):**
```
⚠️  LOCAL BRANCH BEHIND REMOTE

Your local ${TARGET_BRANCH} is [N] commits behind origin/${TARGET_BRANCH}.

Please update:
  git pull origin ${TARGET_BRANCH}

Then run /sparkle:archive again.
```
**STOP** - Do not proceed.

#### 5B.3: Merge Feature Branch

```bash
git merge "${BRANCH}" --no-ff --no-edit
```

**If merge succeeds:**
- Continue to Step 5B.4

**If merge conflicts:**
Display conflict resolution guidance and STOP:
```
⚠️  MERGE CONFLICT

Conflicts in files:
[list conflicted files from git status]

Resolution options:

1. Manual Resolution (Recommended):
   - Edit conflicted files
   - Resolve conflicts
   - git add .
   - git commit
   - Run /sparkle:archive again

2. Accept Target Branch (Discard Feature Changes):
   - git checkout --theirs .
   - git add .
   - git commit
   - Run /sparkle:archive again

3. Accept Feature (Override Target):
   - git checkout --ours .
   - git add .
   - git commit
   - Run /sparkle:archive again

4. Abort Merge:
   - git merge --abort
   - Reconsider merge strategy

Please resolve conflicts and run /sparkle:archive again.
```
**STOP** - Do not proceed.

#### 5B.4: Optional Squash Prompt

**Ask user:**
```
The feature branch has [N] commits. Would you like to squash them into a single commit?

Current commits:
[list commits from git log ${TARGET_BRANCH}..${BRANCH} --oneline]

Squash commits? (y/N):
```

**If user says yes:**
```bash
git reset --soft origin/${TARGET_BRANCH}  # or the local target branch if no remote
git commit  # Use existing commit message or allow user to edit
```

**If user says no or skips:**
- Continue with merge as-is

#### 5B.5: Record Merge in the Task File

Update `tasks/<slug>.md` header (now merged into the target branch):
```markdown
**Merge Status**: merged
**Merge Commit**: [new merge commit SHA]
```

Continue to **Step 7** (Worktree Cleanup). Note: in local-merge mode, Step 7 deletes the feature branch since it has been merged.