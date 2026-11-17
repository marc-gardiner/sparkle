### Determine Close Strategy

Read `close_strategy`, `pr_target`, `protected_branches`, and `metadata_branch` from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md` (Git & Branching section).

**Protected-branch override (the protected-branch rule — checked FIRST):**

```
IF the target branch (pr_target) is in protected_branches:
    → Strategy is push-and-pr, regardless of what close_strategy says.
    → Do not merge locally into a protected branch: the merge belongs to the human, on the PR.
    → Do not auto-merge the PR under any condition, for the same reason.
```

**IF close_strategy is set** (either `push-and-pr` or `local-merge`):
- Use the configured strategy (subject to the protected-branch override above). Continue to Identify Target Branch.

**IF close_strategy is NOT set** (key missing or empty) AND the target branch is not protected:
- Ask the user:

```
📦 CLOSE STRATEGY NOT CONFIGURED

How would you like to handle completed tasks?

  1. Push & PR (Recommended for teams; mandatory for protected branches)
     Push the task branch to remote and open a pull request to pr_target.
     The branch is NOT merged locally - the PR review process handles merging.

  2. Local Merge (solo projects with a non-protected target only)
     Merge the task branch into the target branch locally.
     No push to remote, no PR creation.

How would you like to proceed? [1/2]:
```

- Record the user's choice as `close_strategy: push-and-pr` (or `local-merge`) in `.sparkle/sparkle-config.md` **edited in the active task-branch checkout**, so the setting rides this close-out's PR (the protected-branch rule).

- Use the chosen strategy. Continue to Identify Target Branch.

---

### Identify Target Branch

```bash
TARGET_BRANCH=[pr_target from sparkle-config.md, e.g., "main" or "dev"]
BRANCH="[the active <type>/<slug> branch from the task file header]"
```

---

## Push and PR (`push-and-pr`)

**IF Close Strategy = `push-and-pr`** (including when forced by the protected-branch override): Follow the sections below, from Push Task Branch to Remote to Finish the push-and-pr route. They are the commit, push, PR and PR-URL steps of `context/branch-routing.md § Auto-Branching Sequence`.

**DO NOT merge locally. DO NOT push the target branch. DO NOT auto-merge the PR.**

#### Push Task Branch to Remote

```bash
git push -u origin "${BRANCH}"
```

`-u` makes the branch track its own origin copy. A task branch is cut with `--no-track`, so until
this push it tracks nothing, and a later plain `git push` (CI repair does one) goes to
`origin/${BRANCH}`.

**If push rejected:**
```
The remote has commits on ${BRANCH} that you do not have locally, so the push was rejected. [PUSH REJECTED]
Fix: run `git pull --rebase origin ${BRANCH}`, then /sparkle:close again.
```
**STOP** - Do not proceed.

#### Check PR CLI Availability

Detect the provider CLI (`${CLAUDE_PLUGIN_ROOT}/context/git-operations.md`):
- GitHub: `gh` CLI

**If the CLI is missing or unauthenticated: HALT before PR creation.** The branch stays pushed — there is **no silent fallback to a direct commit** on the target branch. Display and STOP (do not continue to the PR description, the body check, the PR open or the URL capture; the preserved-worktree note of `context/close/worktree-cleanup.md` still applies):

```
The PR tool (gh) is missing or not signed in, so no PR was opened. Your work is safe: branch ${BRANCH} is pushed. [PR CLI NOT AVAILABLE]
Base: ${TARGET_BRANCH}

Suggested title:  [title per pr-conventions.md § Titles]
Suggested body:   [Generated PR description from Generate PR Description]

Fix: open the PR yourself at [branch URL, e.g., https://github.com/<org>/<repo>/pull/new/${BRANCH}], or install gh (https://cli.github.com/), run `gh auth login` and run /sparkle:close again.
```

#### Generate PR Description

Read the reflection and close-out documents (branch tip) to compose the body in the shape
`context/pr-conventions.md § The PR body` specifies, plus the
`Where it deviated` beat (`context/pr-conventions.md § Where it deviated`) that Sparkle's artifacts make derivable. **Write it to a file** —
the body check below checks that file and the PR open publishes from it, so the body is never
retyped between being checked and being published:

```bash
BODY_FILE="$(mktemp -t sparkle-pr-body.XXXXXX)"   # write the composed body here
```

**Print the deviation facts first.** `Where it deviated` opens with lines the task file settles, not
lines you write. Run, on the task file as it is on the task branch (the same copy the trust package
reads):

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-task.XXXXXX")
TASK_FILE="$TASKDIR/<slug>.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md > "$TASK_FILE" || { rm -f "$TASK_FILE"; exit 1; }
bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" --deviations "$TASK_FILE"
```

Paste what it printed at the top of `## Where it deviated`, word for word, one list item per line.
Nothing is summarised, reworded or reordered. Your own sentences go after them. Exit 2 means the
task file could not be read: fix that, do not write the lines by hand.

The three sections are mandatory and their order is fixed — Intent first, Verification
last. `Story` is the main content: do not compress a real narrative into three bullets.

```markdown
## Intent

[2-4 sentences, plain language: what this change is trying to do and why it
matters, pitched at a reader who wasn't in the room. Derive it from the task's
Specification / acceptance criteria and the reflection's summary — not from the
file list. If the task was purely internal, say so plainly: "No product-level
change — internal refactor of X for Y reason." If this is a breaking change,
say so here in one sentence carrying the consequence and the migration, opening
with the word Breaking in bold — see `context/pr-conventions.md § The PR body` for the exact form. Write that
sentence only when the change really is breaking: `breaking-bump` keys off the bolded token
and will then require a version bump to appear in the diff.]

## Where it deviated

[First, the lines `phase-approval-check.sh --deviations` printed, word for word.
Then, in your own words: where the work departed from the approved plan, and why. Source:
the plan vs. execution state in `tasks/<slug>.md`.
Always present, including when nothing deviated: then it says so ("No deviations —
all N phases built as planned"), so a reviewer can tell "none" from "forgot".]

## Story

[Chronological, oldest first — the order the work actually happened. One bullet
per beat that mattered, each opening with a glyph from `context/pr-conventions.md § The beat vocabulary` paired with its
word. Skip beats that didn't happen. A 💡 Decided beat that came from a design
phase links its decision document (pr-conventions.md § Beats that gain a link or citation).]

- 🎯 **Goal** — [what kicked this off — the task's Specification]
- 🔍 **Found** — [a constraint or conflict hit during build, from the reflection]
- 🔀 **Pivot** — [direction changed once new information came in, and why]
- 💡 **Decided** — [a choice with a real alternative; link `design/<slug>-*.md` where one exists]
- 📌 **Deferred** — [something explicitly punted, and where it's tracked]
- 🚀 **Impact** — [what this means now that it's done]

## Verification

[`See Trust package below.` The evidence is stated once, in the trust package, so
this section does not re-describe test counts, phase-gate verdicts, `commit-guard.sh` results
or E2E status (`context/pr-conventions.md § Beats that gain a link or citation`). Add a ✅ bullet only for something a person checked by hand, and the
reference-document line `context/pr-conventions.md § Section rules` asks for when the branch adds `.sparkle/profile.md`. If
something was NOT verified, say that plainly instead of omitting it.]

See Trust package below.

## Trust package

[Generated — assemble it per ${CLAUDE_PLUGIN_ROOT}/context/close/trust-package.md from the
task file's ## Trust Ledger blocks, the E2E report, and the reflection. One screen: one
line per evidence class (mutation and adversarial tests with the runner's own summary line,
the Quality lines, E2E, Human gates), then a `### Not covered` list. Transcribe and cite — compute nothing. `context/pr-conventions.md § The trust package`.
`pr-body-guard.sh --require-trust-package` (`trust-package`, below) fails the body if this section or its
`### Not covered` subsection is empty.]

### Not covered

- [each mutation survivor, each deliberately-not-tested path, each deferred reflection debt
  item, each still-open E2E finding — one bullet, each citing its source. An empty
  list is itself suspect: re-check the sources before shipping a green-only package.]

Related: `roadmap/<feat-slug>.md` (task: `<slug>`)

🤖 Generated by Claude Code
```

**No learned rules here.** The task PR carries no `_learned/` change: the learning step puts
rules on the rolling learning PR (`${CLAUDE_PLUGIN_ROOT}/context/learning.md`), whose body carries
the `REVIEW: learned rules` line `learned-review` asks for.

**No session URL.** `context/pr-conventions.md § No session link` — a `claude.ai/code/session_...` link is account-gated, so it is
dead for every reviewer but the author. `no-session-link` blocks it.

#### Check the Body Before Publishing It

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/pr-body-guard.sh" --require-trust-package --task "$TASK_FILE" "$BODY_FILE" "origin/${TARGET_BRANCH}"
```

**`--require-trust-package` adds the `trust-package` check** (the trust package and its `### Not covered`
subsection are present and non-empty). **`--task` adds the `deviations` check** (`## Where it deviated`
carries the deviation lines, word for word, from the same task file). Both are **mode selection,
not overrides** — `/sparkle:close` always passes them; a hand-written PR does not. Neither
removes a check. `$TASK_FILE` is the copy fetched above; fetch it again if the shell lost it.

**Obey the exit code — this command does not decide.** Exit 0 proceeds (warnings may have
printed and never block). Exit 1 means a blocking check failed: fix the body and re-run.
Exit 2 is a usage or environment error — HALT with "The PR body check could not run: <the script's line>. [PR BODY CHECK ERROR]" and "Fix: <what that line names>, then run /sparkle:close again", rather than publishing unchecked.

There is **no `--skip-body-check`**, and no path where a failing body is published anyway.
Same no-override rule as `commit-guard.sh`: a gate the caller can self-waive is not a gate.
If the guard cannot run at all (script missing), HALT — leave the branch pushed and say "The PR body check is missing, so no PR was opened. [PR BODY CHECK MISSING]" and "Fix: reinstall or update the Sparkle plugin, then run /sparkle:close again", exactly as the missing-`gh` path does. Do not fall back to publishing unchecked.

#### Open or Extend the PR

**First check whether the branch already has an open PR** (e.g., `gh pr list --head "${BRANCH}" --state open`).

**If an open PR exists**: the push above already extended it. Update the PR body from the
checked file — `gh pr edit --body-file "$BODY_FILE"` — ensure labels are present, and skip to
Capture PR URL. An extended PR gets its body re-checked by the body check like any other; a body is never
published unchecked because the PR already existed.

**If no open PR exists**, create one (GitHub only — see CHANGELOG.md for the removal of
GitLab/Bitbucket support):

```bash
# The task description is free text and must never be interpolated into a
# double-quoted assignment (backticks/$() in it would execute during the
# assignment). Route it through the same quoted heredoc the body uses below —
# command substitution captures heredoc output literally, no re-evaluation.
PR_TITLE=$(cat <<'EOF'
[title per pr-conventions.md § Titles, from tasks/<slug>.md's description]
EOF
)

# Provision the label before attaching — gh silently drops --label for a
# non-existent label (see context/pr-conventions.md § Label provisioning).
gh label create "sparkle:feature" --color 0e8a16 --description "Sparkle: feature/task work" 2>/dev/null || true

# --body-file, not --body: publish the exact bytes the body check checked. Re-inlining
# the body here would mean the published text and the checked text are two
# artifacts that can differ — which is the failure the guard was built for (a
# body published from the wrong file, "verified" by a character count).
gh pr create \
  --base "${TARGET_BRANCH}" \
  --head "${BRANCH}" \
  --title "${PR_TITLE}" \
  --label "sparkle:feature" \
  --body-file "$BODY_FILE"
```

(If the CLI genuinely can't manage labels, proceed without and say so in the PR body.)

CODEOWNERS routing happens automatically if `.github/CODEOWNERS` declares owners for `.sparkle/` paths.

#### Capture PR URL

Store the PR URL returned by the CLI command.

Update `tasks/<slug>.md` header **in the task-branch checkout** (commit and push so the PR carries it):
```markdown
**PR Created**: YES
**PR URL**: [url]
```

#### Finish the push-and-pr route

Continue to Worktree Cleanup (`context/close/worktree-cleanup.md`). Note: in push-and-pr mode, the worktree and task branch are preserved for the PR — they are auto-removed at the first discovery after the PR merges.

---

## Local merge (`local-merge`) — non-protected targets only

**IF Close Strategy = `local-merge`**: first re-verify the gate —

```
IF TARGET_BRANCH is in protected_branches:
    → STOP. Local merge into a protected branch is forbidden (the protected-branch rule).
    → Switch to the push-and-pr route.
```

Local merge remains valid only for non-protected targets (typically solo projects with no branch protection). Follow the sections below, from Checkout Target Branch to Record Merge in the Task File.

**DO NOT push to remote. DO NOT create a PR.**

#### Checkout Target Branch

```bash
git checkout "${TARGET_BRANCH}"
```

#### Fetch Latest Changes (if remote exists)

```bash
git fetch origin "${TARGET_BRANCH}" 2>/dev/null || true
```

Check if local branch is behind remote:
```bash
git rev-list HEAD..origin/${TARGET_BRANCH} --count
```

**If behind remote (count > 0):**
```
Your local ${TARGET_BRANCH} is [N] commits behind origin/${TARGET_BRANCH}. [LOCAL BRANCH BEHIND REMOTE]
Fix: run `git pull origin ${TARGET_BRANCH}`, then /sparkle:close again.
```
**STOP** - Do not proceed.

#### Merge Task Branch

```bash
git merge "${BRANCH}" --no-ff --no-edit
```

**If merge succeeds:**
- Continue to Optional Squash Prompt

**If merge conflicts:**
Display conflict resolution guidance and STOP:
```
Merging ${BRANCH} into ${TARGET_BRANCH} hit conflicts. [MERGE CONFLICT]
Conflicts in files:
[list conflicted files from git status]
Fix: edit the conflicted files, then `git add .` and `git commit`, then run /sparkle:close again (or `git merge --abort` to back out).
```
**STOP** - Do not proceed.

#### Optional Squash Prompt

**Ask user:**
```
The task branch has [N] commits. Would you like to squash them into a single commit?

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

#### Record Merge in the Task File

Update `tasks/<slug>.md` header (now merged into the target branch):
```markdown
**Merge Status**: merged
**Merge Commit**: [new merge commit SHA]
```

Continue to Worktree Cleanup (`context/close/worktree-cleanup.md`). Note: in local-merge mode, it deletes the task branch since it has been merged.