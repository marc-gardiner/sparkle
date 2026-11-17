### The standards check: spawn the standards agent

The standards check. A Blocker verdict routes to the standards fix loop (fix → check
again; ceiling 2, counted by `scripts/investigation-guard.sh`'s `ceiling` check, escalates to a
human, with the hand-off naming the assumption the failed fixes shared, per
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue); a clean verdict goes on to the adversarial check.

> This step runs the **conformance
> and security half** — `build-standards-agent`. The *"are the tests any good?"* half
> is the adversarial check (`build-adversarial-verifier-agent`), which runs after this one.

**Purpose**: Check the phase diff against the project's rules, guiding principles,
architecture, security checklist, 12-factor/observability requirements, API-doc
requirements, glossary, and change-scope discipline.

**Task tool call** (wait for its completion notification — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-standards-agent"  # methodology = system prompt (cached)
- description: "SL · Standards check"
- prompt: [See Standards Agent Prompt below — variable task context only]
```

**Agent Prompt Template:**
```
You are the Standards Agent checking a finished build phase for conformance and security.

## Your Task
Check the implementation for: [PHASE NAME]

## Working Directory
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]
slug: <slug>
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files created/modified during this phase]

## Test Coverage
[List all test files and pass status]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-standards-agent`) —
already loaded; do NOT read it from disk. Your lenses are in the Lenses block below (your
lenses step); do NOT read lens files from disk. Your agent rules are in the Agent Rules block
below; do NOT open `.sparkle/agent-rules/` or its index. Batch the changed files, and the
`api-*-requirements.md` checklists a pasted lens names (api-security and documentation-accuracy
do), into one parallel turn (Rule 1) — never one-per-turn. Do NOT read
`profile.md`; use the SYSTEM PATTERNS block provided below (Rule 2).

[SYSTEM PATTERNS block here — you inject the profile.md excerpt (P3, from `profile-check.sh --print`); do NOT re-read the file]

## Lenses
[one `=== FILL LENSES` line, which the hook replaces with quality-lenses.sh --inject's whole output — see The Lenses block below]

## Agent Rules
[one `=== FILL RULES` line, which the hook replaces with agent-rules-select.sh --inject's whole output — see The Rules block below]

Your output includes these, because `standards-report-check.sh` reads them:
1. Standards findings, each opening with its heading line:
   `### <Blocker|Major|Minor> · <lens id, agent-rules or other> · <file>:<line> — <title>`
2. The `Lenses:` list (the load/skip lines at the top of the Lenses block)
3. The `Lens results:` line: one value per lens block you were given, none for a skipped lens
   (an advise lens gives the number of findings tagged with it)
4. When the code-security lens loaded: the Security Review section (code-level), the
   Dependency Security Audit, and the Upgrade Recommendations (IN-SPRINT vs DEDICATED-TASK)
```

**The Lenses block (yours, before every dispatch of this step, fix-loop re-runs included).**
Write the `quality.md` the phase is judged by, from the worktree, and note the path it prints:

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" && echo "$Q"
```

`judged-quality.sh` writes the copy the `lenses-delivered` check and the report check read too, never the worktree's own.
Exit 2: it could not read that copy; stop and show its message. Then put one line in the
prompt's `## Lenses` section, naming every file the phase changed, and nothing else there:

```
=== FILL LENSES dir=[WORKTREE_PATH] quality=<the path echoed above> task=.sparkle/tasks/<slug>.md <changed-file-1> [<changed-file-2> ...] ===
```

You do not type the lens text: before the agent starts, `hooks/dispatch-fill.sh` runs
`quality-lenses.sh --inject` in that `dir` with the line's words, and puts its whole output in
place of the line. It hands each word to the loader as its own argument, never through a shell,
so it refuses a line holding a quote, a space inside a path, `$`, `;` or any character other
than letters, digits, `.`, `_`, `/`, `\`, `:`, `@`, `+`, `-` and the `=` of a key, or a word
that starts with `-`. Paths are relative to `dir`, or absolute. A line it cannot fill stops the
dispatch, and the refusal says why: fix the line and dispatch again. A path it cannot take (one
with a space): run the same two steps yourself, from the worktree, and paste the loader's output
in place of the line, whole and unedited; a summary, an excerpt or "read context/lenses/x.md"
does not count:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-lenses.sh --inject --quality "$Q" --task .sparkle/tasks/<slug>.md <changed-file-1> [<changed-file-2> ...]
```

A refusal naming `quality-lenses.sh exited 1`: the
project's `quality.md` fails its own check, so nothing can say which lenses apply; stop and show
it. `hooks/dispatch-record.sh` re-hashes each `=== LENS` block in the prompt the agent was given,
filled or pasted, and `scripts/commit-guard.sh`'s `lenses-delivered` check refuses the phase commit unless the last
standards dispatch of the phase carried every `load` lens at its file's hash
(`docs/quality-programme-design.md` § The lenses are pasted).

**The Rules block (yours, before every dispatch of this step, fix-loop re-runs included).**
Put one line in the prompt's `## Agent Rules` section, with the same task file and files as the Lenses block:

```
=== FILL RULES dir=[WORKTREE_PATH] task=.sparkle/tasks/<slug>.md <changed-file-1> [<changed-file-2> ...] ===
```

The hook runs, in that `dir`, the selector:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/agent-rules-select.sh --inject --task .sparkle/tasks/<slug>.md <changed-file-1> [<changed-file-2> ...]
```

and puts its whole output in place of the line, unedited, `=== RULES 0 ===` included; the
agent opens no rule file itself. The line follows the Lenses block's rules, and a path it cannot
take is pasted by hand the same way. The hook's refusal names the selector's exit.
**A refusal is not skipped.** Exit 1: the index is missing or stale; rebuild it,
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle`, and dispatch once more. Exit 1
again: **do not dispatch**; stop the step and show the human what the selector printed. Exit 2:
the selection could not be made; stop and show its line. `hooks/dispatch-record.sh` logs the
rules the prompt carried as `rules=` (`docs/quality-programme-design.md` § Agent rules picked by a script and § Agent rules pasted into the dispatch).

**The report check (yours, every time the agent returns, before you read its verdict).**
`hooks/dispatch-record.sh` keeps the agent's report on disk; a script checks that it agrees
with itself (each lens's `Lens results:` value against the findings tagged with it, by the
lens's mode; no finding under a lens the prompt did not carry; a key for every lens it did;
strict finding headings; naming-glossary against `glossary-lint.sh`'s RENAMEs):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/standards-report-check.sh [WORKTREE_PATH] <slug>
```

Exit 0: go on to the loop logic. Exit 1: dispatch the standards agent once more (the same
prompt, a fresh Lenses block and Rules block), with the check's failure lines pasted under a
`## Your last report did not agree with itself` heading, then run the check again. Exit 1 a
second time: **stop**. Tell the human "The standards report still disagrees with itself. [REPORT DISAGREES]", show the failure lines and the report, and end with "Fix: tell me to re-run the standards agent, or fix those lines yourself"; do not act on its verdict. This re-dispatch is not a fix iteration. Exit 2: fix the invocation.
`scripts/commit-guard.sh`'s `report-agrees` check runs the same check on the phase's last standards report
(`docs/quality-programme-design.md` § The standards report check).

**LOOP LOGIC:**
- If Blocker issues → Spawn TDD Agent with fixes (at the task's `model` and `effort`, and with a fresh Rules block, as the tests-first step) → Re-run the affected tests → Integration verify → re-run this step
- If no Blocker issues → handle security recommendations (below), then proceed to the adversarial check
- Maximum 2 fix iterations per phase, shared with the adversarial check's (`investigation-guard.sh`'s `ceiling` check counts the `tdd-<PHASE_SLUG>` logs whose `Trigger:` begins with review finding), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

**A blocking finding that describes a defect is debugging** — the TDD Agent's
re-dispatch runs under `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md` and its records are
gated by the fix-loop investigation gate in
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/integration-verification.md`; run it
here on return, unchanged. A finding that names something *unimplemented* is not
debugging — build it, and expect no investigation record.

**SECURITY RECOMMENDATION HANDLING (yours, not the agent's):**

After the Standards Agent completes, parse the Security Section from its output:

1. **IN-SPRINT Upgrades:**
   - If any IN-SPRINT upgrades recommended, spawn TDD Agent to apply them (at the task's `model` and `effort`, and with a fresh Rules block, as the tests-first step)
   - Re-run the affected tests to verify upgrade doesn't break functionality
   - Re-run the Standards Agent to verify fixes

2. **DEDICATED-TASK Upgrades:**
   - For each DEDICATED-TASK recommendation, add it to the one roadmap item `.sparkle/roadmap/security-debt.md` (`status: proposed`) — **Core State** (branch-routing.md § Sparkle File Taxonomy), routed as any `roadmap/**` write is. When collapsed (`pr_target == metadata_branch`), write it in the task-branch checkout; it rides the task branch to `metadata_branch` via the close-out PR. When split, route this write to `metadata_branch` (via `sparkle/admin`) so it does not land on `pr_target`/dev where roadmap truth is not read. If the file exists (read it with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/security-debt.md`), append one `###` block under `## Why it matters` and do not restate a dependency already listed; otherwise create it (slug per `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`) and write no `tasks:` graph, because Scout splits the item when a human schedules it (`/sparkle:roadmap feature scout`):
     ```markdown
     ---
     version: next
     status: proposed
     priority: medium
     created: <today>
     ---

     # Security debt: dependency upgrades

     ## Why it matters
     Upgrades the Standards Agent recommended that a phase could not take in its own scope.

     ### Dependency Upgrade: [dependency name]
     - **Current Version**: [version]
     - **Target Version**: [version]
     - **Security Issue**: [CVE or description]
     - **Scope**: [N files affected]
     - **Breaking Changes**: [details]
     - **Recommended Priority**: [HIGH/MEDIUM/LOW based on risk level]
     - **Generated From**: Task <slug>, Phase [N], Date [timestamp]
     ```
   - Log to user: "⚠️ Security upgrade deferred: [dependency] - added to the security-debt roadmap item for a future task"

3. **No Security Issues:**
   - Log: "✅ Security review passed - no upgrades required"

**Record for the trust ledger.** After this step settles, note for the phase's
`## Trust Ledger` block (when you update Sparkle's files): `standards: {rule_violations_fixed: N, deferred_upgrades: N, llm_surface: yes|no|n/a}`. `llm_surface` is `scripts/llm-surface.sh`'s answer as the agent's `LLM surface:` line quotes it, `n/a` when the project turns llm-security off. Copy no lens value from the `Lens results:` line: `scripts/quality-evidence.sh` reads each lens dimension's value from the report the hook kept for the phase's last standards dispatch, the one the report check above passed, and from nowhere else (`docs/quality-programme-design.md` § Lens values are read from the kept report). With no kept report, or one the check fails, those lines read `not covered`. Whether a lens applies is the loader's answer, not the agent's: `quality-evidence.sh` runs `quality-lenses.sh` itself and writes `skipped — <its reason>` for a lens it skipped (§ Lenses decide their own n/a). naming-glossary, readability-complexity and documentation-accuracy are scripts it runs (`glossary-lint.sh`, § Naming-glossary is read from the script; `structure-scan.sh --per-file`, § Structure readings per phase; `doc-accuracy.sh`, § Documentation accuracy, read from the docs).
