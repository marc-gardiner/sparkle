# Git Operations Reference

The git steps that commands and agents point here for: provider and default-branch detection,
worktrees, commits, and the PR call. Everything else (status, branch, fetch, push, merge) is plain
git and needs no recipe.

## Git Environment Detection

### Detect Git Provider

Sparkle targets GitHub only. Check the CLI, then the remote, as separate Bash calls:

```bash
which gh
```

```bash
git remote get-url origin 2>/dev/null
```

A zero exit from `which gh` means the CLI is there. A remote URL containing `github.com` means
GitHub; anything else, or no remote, is unknown or local-only.

### Detect Default Branch

Try each method in order until one succeeds. Run each as a separate Bash call (no `&&` or `||`
chaining):

```bash
git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@'
```

```bash
git symbolic-ref --short HEAD
```

```bash
git show-ref --verify --quiet refs/heads/main
```

```bash
git show-ref --verify --quiet refs/heads/master
```

Use the first that returns a result. If the `main` check exits 0, use `main`; if the `master`
check does, use `master`; otherwise `develop`.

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
~/sparkle-wt/myrepo/fix-fix-auth/         <- fix/fix-auth
~/sparkle-wt/myrepo/docs-update-readme/   <- docs/update-readme
```

Worktrees are reserved for task branches, `<type>/<slug>` (`scripts/worktree-setup.sh` refuses any other); the two admin branches use stash-around-checkout instead (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).

### Create Worktree

Use `scripts/worktree-setup.sh` rather than building `mkdir -p`/`git worktree add` by hand. It resolves local, remote and new branches itself and rejects any base ref not prefixed `origin/` (never off local main). `commands/build.md § Create the worktree` gives the calling convention and what each exit code means.

```bash
SLUG="[slug]"
TYPE="[the task's type in Scout's graph: feat, fix, refactor, ...]"
BRANCH="${TYPE}/${SLUG}"
WORKTREE_ROOT="$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-root.sh" "$(pwd)" "${METADATA_BRANCH}")"

git fetch origin
# branch-routing.md § Base Ref by Bucket: task branch -> origin/<pr_target>;
# the admin branches -> origin/<metadata_branch>.
bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "$(pwd)" "${WORKTREE_ROOT}" "${BRANCH}" "origin/${PR_TARGET}"
```

Leave out the fourth argument (base ref) when `${BRANCH}` already exists locally or on `origin`; the script needs it only to cut a new branch. Exit 0 prints `WORKTREE_PATH=` and `BRANCH=` on stdout; exit 1 is a `git worktree add` failure (for example a stale worktree path: run `git worktree prune`, then retry); exit 2 is a usage error.

### List, Remove and Prune

```bash
git worktree list
git worktree remove "${WORKTREE_ROOT}/${TYPE}-${SLUG}"           # needs a clean worktree
git worktree remove --force "${WORKTREE_ROOT}/${TYPE}-${SLUG}"   # drops uncommitted changes
git worktree prune                                                # forget worktrees deleted by hand
```

## Commit Operations

Stage with `git add -A`, then commit with a heredoc so multi-line text and special characters
survive:

```bash
git commit -m "$(cat <<'EOF'
[TASK-ID]: Brief description

## Summary
- Accomplishment 1
- Accomplishment 2

Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
EOF
)"
```

Fill `<executing model name>` with the model actually running the session (for example
`Claude Sonnet 5`) and take the identity from `git config user.email`. A stale name in a commit
trailer is permanent once merged.

## PR Creation

Sparkle supports GitHub only. Create the label first: `gh` drops `--label` silently when the label
does not exist, and the PR would open unlabeled.

```bash
LABEL="sparkle:feature"   # the category label for this PR
gh label create "${LABEL}" --color 0e8a16 --description "Sparkle PR" 2>/dev/null || true
gh pr create --title "<title>" --label "${LABEL}" --body-file <the body file>
PR_URL=$(gh pr view --json url -q .url)
```

`${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § *Label provisioning* has the label set, colors
and the `ensure_label` helper.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Worktree already exists | `git worktree list`; reuse it, or `git worktree remove --force <path>` then recreate |
| Branch already exists | Use it (`git checkout <branch>`), or `git branch -D <branch>` and recreate |
| Detached HEAD in a worktree | `git checkout <branch>` (or `git switch -c <new-branch>` to keep the commits) |
| Cannot remove a worktree (in use) | Leave that directory, then `git worktree remove --force <path>` |
