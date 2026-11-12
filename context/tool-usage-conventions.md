# Tool Usage Conventions

Rules every agent follows to avoid unnecessary permission prompts and keep the workflow
flowing without human interruption.

## File creation

- Do not use `cat << EOF`, `cat << 'EOF'`, or `echo >` heredocs in Bash to create or write
  files. Use the **Write** tool instead; a heredoc is a Bash command, and Bash commands can trigger a permission prompt.
- Do not use `sed`, `awk`, or stream editors to modify files. Use the **Edit** tool instead.
- Do not pipe file contents through Bash when a dedicated tool exists (Read instead of `cat`,
  Grep instead of `grep`).
- When you need to create a file and then run a command on it, use **two separate tool calls**:
  a Write call to create the file, then a Bash call to run the command.

## Bash commands — ONE command per Bash call

- **Do not chain independent commands with `&&`, `;`, or `||`** in a single Bash call. Each
  goes in its own Bash tool call. Independent commands in separate calls can also
  run in **parallel**, which is faster than chaining.
- **Do not prefix a command with `cd dir &&`**. Use absolute paths, `-chdir` flags, or a `-C`
  flag instead (e.g., `git -C /path/to/repo status`).

```
BAD (chained — triggers permission prompt, blocks execution):
  Bash: cd /project && terraform -chdir=modules/lambda test 2>&1 && terraform -chdir=modules/sns test 2>&1

GOOD (separate calls — each matches permission patterns, can run in parallel):
  Bash call 1: terraform -chdir=/project/modules/lambda test 2>&1
  Bash call 2: terraform -chdir=/project/modules/sns test 2>&1

BAD (cd && git — triggers "compound commands with cd and git require approval"):
  Bash: cd /path/to/repo && git status | grep -E "modified:|new file:"

GOOD (git -C flag — matches Bash(git -C *) permission pattern):
  Bash: git -C /path/to/repo status | grep -E "modified:|new file:"

BAD (cd && npm — doesn't match Bash(npm *)):
  Bash: cd /path/to/project && npm test 2>&1

GOOD (use absolute path or run from correct directory):
  Bash: npm test --prefix /path/to/project 2>&1
```

**Why this matters:** permission patterns like `Bash(terraform *)` only match commands that
**start with** `terraform`. A chained command like `cd dir && terraform test` starts with `cd`,
so it matches nothing and triggers a manual approval prompt. Single-purpose commands match the
pre-approved patterns in `.claude/settings.local.json`; heredocs and chained commands look like
arbitrary shell execution to the permission system.

## Preserve output from expensive commands — never discard and re-run

When running commands that are slow (>30s), expensive, or produce diagnostic output you may
need to analyze (test suites, builds, linters, infrastructure commands), **always `tee` the
full output to a log file** rather than piping through `tail`/`head`/`grep`, which discards
what you didn't print.

- Use `.claude-logs/` at the project root; create it if missing; add it to `.gitignore`.
- Name files descriptively: `.claude-logs/{command}-{timestamp}.log`.
- After the command completes, use Read or Grep on the log file for analysis — do not re-run
  the command to see output you already discarded.
- Clean up `.claude-logs/` at the end of each `/sparkle:build` or `/sparkle:close` cycle.

```
BAD (output lost — must re-run 8-minute test to see failures):
  Bash: terraform -chdir=/project test 2>&1 | tail -5

GOOD (full output preserved, summary still visible):
  Bash: mkdir -p .claude-logs
  Bash: terraform -chdir=/project test 2>&1 | tee .claude-logs/terraform-test-20260314-1423.log | tail -20
  # Later, to analyze failures:
  Grep: pattern="FAIL\|Error\|failed" path=".claude-logs/terraform-test-20260314-1423.log"

GOOD (background command with full capture):
  Bash (run_in_background): terraform -chdir=/project test 2>&1 | tee .claude-logs/terraform-test-20260314-1423.log
  # When notified of completion, read the log:
  Read: .claude-logs/terraform-test-20260314-1423.log
```

**Why this matters:** re-running a command just to see its output wastes wall-clock time and
burns tokens for zero new information. Captured logs enable parallel analysis — grep for
different failure patterns without waiting for another full run. This is especially critical
for infrastructure tests (Terraform, integration suites) where a single run can take
5-15+ minutes.
