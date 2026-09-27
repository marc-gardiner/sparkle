# Bug hunt 2026-09-27 — decisions for Marc

> **Settled 2026-09-27 (9.1.6).** Calls 1–6 confirmed as made. Questions 7, 8, 9 and 11
> were fixed; 10 needed no change; 12 was reconciled. Each item below ends with its
> outcome.

Written overnight for ROADMAP.md Phase 86, which fixed 27 defects and shipped 10
enhancements in one PR. These are the calls I made without you, and the questions I left
open because the answer is yours. Each one says what I did and what changes if you decide
otherwise. None of them blocks the merge.

## Calls I made — confirm or reverse

1. **Version bump to 9.1.5, and the pending field-guide entry moved into it.**
   CLAUDE.md asks any PR that changes shipped behaviour to bump `version`. The hook fixes
   change what a user's install does, so this is a patch bump. `[Unreleased]` already held
   the `docs/field-guide.html` entry from an earlier merge. Releasing 9.1.5 ships that
   too, so I moved it into the dated section. *If you would rather release the field guide
   separately:* move that one bullet back under `[Unreleased]`.
   *Outcome: confirmed.*

2. **`workflow-transition-guard.sh` watches `Agent` and still accepts `Task`.** The hooks
   reference lists `Agent` among PreToolUse's tools and has no `Task`, so BUG-64 was real.
   I kept `Task` as an alias in the script and in the `hooks/hooks.json` matcher, for any
   host still on the old name. *If you want only the documented name:* drop `Task` from the
   `case` and from the matcher.
   *Outcome: confirmed.*

3. **The new tests live beside the existing ones, not in `tests/bug-hunt/`.** Every defect
   was fixed in this PR, and `tests/README.md` says the bug-hunt folder is waiting to be
   removed. So the cases sit in `tests/hooks/`, `tests/scripts/` and `tests/tools/`, each
   under a heading that names this hunt. Only the mutation harness went into
   `tests/bug-hunt/`. *If you want each hunt kept together:* the headings make the cases
   easy to move.
   *Outcome: confirmed.*

4. **`investigation-guard.sh` accepts a third `*` in a bold label.** The old sed allowed at
   most two asterisks before and after a label. The new single-pass awk has to run on
   Debian/Ubuntu's default `mawk`, which gets `[*]?[*]?` wrong. So the pattern is `[*]*`,
   and `***Fix Applied***:` now parses. I judged that harmless.
   *Outcome: confirmed.*

5. **Splitting a compound command into its parts is approximate.**
   `hooks/lib/hook-common.sh` splits a command on `&&`, `||`, `;`, `|` and newlines. It
   does not parse the shell properly. A `;` inside a quoted argument only creates an extra
   part, which does no harm. There is also a fallback for a command that matched a git
   verb as a whole but not in any single part. Each hook then judges it the old way, as a
   commit in the payload's directory, so a quoting trick cannot get a commit past the
   hooks.
   *Outcome: confirmed.*

6. **`structure-scan.sh` runs its import and TODO patterns with `LC_ALL=C`.** They used to
   run through `grep` in the user's locale. The only possible difference: a non-ASCII
   whitespace character before an `import` keyword would no longer count. On this repo
   and on the 3,000-file test fixture the output is byte-identical.
   *Outcome: confirmed.*

## Open questions — not changed in this PR

7. **`git commit <pathspec>` is still not scanned for secrets.** The BUG-62 fix covers
   `-a`/`--all`. It does not cover a commit that names paths, such as
   `git commit app.env -m x`, which also takes those files' working-tree content at commit
   time. Scanning it means parsing pathspecs out of the command. Worth it?
   *Outcome: fixed.* `commits_paths` walks the arguments. When the commit names any
   path, the whole unstaged diff is scanned too — deliberately wider than the named
   files, so no pathspec matching is needed.

8. **The secrets hook's push scan skips merge commits.** `git log -p` shows no diff for a
   merge, so a secret added while resolving a merge conflict is not scanned on push.
   `--cc` or `-m` would change that, at some cost in time and false positives. I held off,
   because it changes what the hook blocks.
   *Outcome: fixed with `--cc`,* which shows only the hunks that match neither parent —
   the hand-resolved content — so false positives stay rare.

9. **`benchmark/compare.py`'s `main_loop_cost_share_pct` measures turns, not cost.** The
   name says cost, but the code divides main-loop turns by total turns. Fixing it properly
   needs cost for each bucket, which `metrics.py` does not record today. The alternative
   is renaming the key, which breaks existing consumers. Which do you want?
   *Outcome: renamed to `main_loop_turn_share_pct`.* The only consumers were one test
   and `skills/benchmark-compare/SKILL.md`, and no stored baseline carries the key.

10. **futures-ledger T2 fires on every archive while a large file exists.** T1 fires when
    the count changes. T2 fires whenever the condition holds, and each firing is meant to
    open a roadmap item. So one oversized file could open an item on every archive. Is
    that intended?
    *Outcome: intended, no change.* `commands/ship.md` has a crossing "create or update"
    the same `roadmap/<feat-slug>.md`, so a repeat updates one item rather than opening
    new ones, and it says a repeat "is information about priorities".

11. **`auto-approve-plugin-reads.sh` exits 1 when it has no decision.** The hooks docs
    treat other nonzero exits as a non-blocking error. Exit 0 with no output is the quiet
    "no decision". The existing tests pin exit 1, so I left it. *If you agree it should
    be quiet:* change both `exit 1` lines to `exit 0` and update
    `tests/hooks/auto-approve-plugin-reads.test.sh`.
    *Outcome: fixed.* The hooks docs confirm exit 1 without JSON shows a "hook error"
    notice in the transcript, so this was a user-visible bug, not a style question.

12. **Phase 85 left open items, and some of its checkboxes may be stale.** BUG-39, 40, 41,
    43, 44, 47 and 49–56 were out of scope and stay open. Some of them look fixed in code
    while their boxes are still unticked. Example: `pr-body-guard.sh` already carries the
    BUG-56 fix comment, and its test runs ungated. Reconciling Phase 85's checkboxes is a
    separate bookkeeping pass. Want it as a follow-up?
    *Outcome: reconciled.* Running the gated repros showed BUG-43, 44, 47, 49, 50 and
    56 fixed (PR #151, unrecorded until 9.1.6) and BUG-39, 40, 41, 51–55 still red.
    Phase 85 now lists only the open eight, plus BUG-42.
