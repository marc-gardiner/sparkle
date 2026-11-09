<!-- sparkle:begin -->
## Sparkle

This project uses Sparkle for structured development. Start with `/sparkle:go`: it reads git
and tells you where the work stands and which command to run next.

Three git rules apply before you run anything:

1. No commits to protected branches. Sparkle writes go on a routed branch and reach a protected branch by PR.
2. Read Sparkle files with `git show <metadata_branch>:<path>`, not from the working tree. `metadata_branch` is set in `.sparkle/sparkle-config.md`.
3. Sparkle stops if `git status --porcelain -- .sparkle/` shows uncommitted edits. Commit or stash them first.

Everything else is in the `/sparkle:*` commands, which document themselves, and in this project's `.sparkle/` files.
<!-- sparkle:end -->
