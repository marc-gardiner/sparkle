# Docs Review: The Decision Loop

Loaded by `/sparkle:docs-review` after the opening report is printed. The agent finds; the session asks and applies. Each fix is a decision put to the human, so nothing is edited before a yes.

## One decision per turn

Turn the findings into decisions: one fact in three places is one decision. Order them by payoff, highest first: wrong claims of severity Blocker first, then the rest by bytes saved, times how often the file is loaded (a file loaded every session counts most), divided by the effort.

Present **one** decision per turn. Never batch questions. Each decision carries:

- a **size tag**: ⚡ 2 min · ☕ 10 min · 🔨 needs a session
- a plain-language **analogy**, one line
- the **options**, with a recommendation first

Do not front-load grounding: the evidence stays in the report file. Follow any cadence the project's own instructions set for questions (some projects require a shape).

Wait for the answer. On a no, or "skip", record the decision in the report as `skipped` and move to the next. Do not raise it again in this run.

## Apply a yes

Work in the docs-review worktree on `sparkle/docs-review-<date>`, never on a protected branch.

1. Make the edit. Route, never just delete: the fact moves to its home first (`${CLAUDE_PLUGIN_ROOT}/context/docs-review/classes-and-homes.md`), and what stays behind is a pointer and at most one line. Keep every decision, date and rationale; remove only the repetition and the attribution.
2. When the project keeps a changelog, add its line the way the project's own instructions say.
3. When the decision fixes a carried-in `doc-drift.md` entry, mark the entry (below).
4. Commit with the Bash tool, one commit per decision, `docs: <what the decision did>`. Never skip commit hooks. A commit a hook blocked was not made: read the message, fix what it names, commit again.
5. Run the scan again, with the same arguments as the first run. Compare it with the one before: a fix must not add an `unresolved:` line or raise a class count. When it does, fix the cause in a new commit before the next decision.
6. Write the decision into the report's `## Decisions` as `### D<n>`, with the commit it landed in (`git rev-parse --short HEAD`).

### Marking a carried-in entry

An entry is fixed when its decision lands. Under that bullet in `doc-drift.md`, add one line, and leave the bullet's own text word for word:

```
dismissed: fixed by /sparkle:docs-review <YYYY-MM-DD>
```

It is the existing `dismissed:` mark, so `scripts/doc-drift-check.sh` still reads the entry as kept, and a later `/sparkle:ignite` re-run drops a bullet its scan no longer reports and keeps a marked one. Where the mark is written follows `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Routing Table:

- **Collapsed** (`pr_target` is `metadata_branch`): the edit is on `sparkle/docs-review-<date>`, in the same commit as the fix.
- **Split**: the marks go on `sparkle/admin`, as other Core State bookkeeping does (§ Sparkle's Own Branches and Worktrees and § Rolling `sparkle/admin` PR in that file). Collect them and write them once, in one commit, after the last decision, so the docs-review branch holds only doc edits.

An entry the check found already gone is marked the same way when the session has opened the deciding file and seen it. The report's Carried in section then shows it as `fixed`.

## A decision too big for a turn

A 🔨 decision (a restructure of several docs, a new doc, a change that needs a session of its own) is not applied here. Print it as a request for `/sparkle:build`, and record it in the report as `handed to build`:

```
/sparkle:build "Docs: <what to change>, in <the docs>. Each fact goes to <its home>. Done when the docs-review scan prints no <scan key> line for these docs"
```

Name the docs and the home of each fact in the request, so Scout can size it.

A `Code suspect:` finding is handled the same way: it is not a doc edit, so print it as a `/sparkle:build` request, or leave it in the report for a person to rule on.

## Make it stay fixed

When the findings are mostly one shape (the same fact in several places, status marks in a forward doc), propose a standing rule, and print it. Do not impose it. Offer to add it to the project's `CLAUDE.md`, and add it only on a yes:

1. **One home per fact.** A ruling is written once; everywhere else is a pointer and at most one line.
2. **Entries graduate.** When something is built and enforced, keep only the "why" the code cannot express, and move the story to the history doc.
3. **A mechanical check** for the two cheapest signals: status marks outside record docs, and router entries over the length budget. A rule that relies on memory decays; a check in the project's own CI does not.

The review prints the rule and the human adds it. A learned rule through the learning PR is not part of this command.

## Finish

When no decision is left, or the human says stop:

1. **No decision applied.** There is nothing to open: print `No decision was applied, so no PR was opened.` with the report's path and `Fix: remove the worktree with git worktree remove <worktree path>`, and stop.
2. Run the scan once more and write its `scan:` line as the after line in the report. Rerun the coverage check; it must still print `coverage: PASS`.
3. Close with what got smaller: bytes removed, docs removed, and the per-session cost saved (the `loaded-total:` line before and after; a token is about 2.5 bytes).
4. **Push and open the PR**, per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Auto-Branching Sequence (push with `git push -u origin sparkle/docs-review-<date>`; if `gh` is missing or not signed in, stop as that section says and leave the branch pushed):
   - **Title:** `docs: docs review <date> (<n> decision(s) applied)`, with the project's scope as `context/pr-conventions.md` § Titles says.
   - **Label:** provision `sparkle:docs-review` first (`context/pr-conventions.md` § Label provisioning (idempotent)), then `--label` it.
   - **Body:** `context/pr-conventions.md` § The PR body: Intent, Story, Verification. Verification carries the before and after `scan:` lines. Say plainly that the claim checks are read, not measured. List what was not checked and the decisions skipped or handed to build.
   - Write the body to a file and check it with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/pr-body-guard.sh" <body file>`. Publish with `--body-file` so the text published is the text checked. Exit 1 means fix the body; exit 2 means the check could not run, so do not publish.
   - The PR base is the branch the worktree was cut from (`pr_target`, or the branch `origin/HEAD` points at).
5. Print the PR URL, then the last line:

```
Next likely: merge the docs-review PR
```
