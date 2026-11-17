### Update Sparkle's files (your action)

**Purpose**: You make these Sparkle file updates yourself; no agent is dispatched for them. All edits happen in the build's worktree (the permitted exception to the git-show rule) and are committed to the item's branch at the phase commit. There is no registry file and no narrative progress log — the task file (ticked phases + Trust Ledger) is the execution record and `git log` on the branch is the timeline.

**Perform in order:**

#### Update `.sparkle/tasks/<slug>.md`

Edit the task file in the worktree:

1. **Mark phase complete**: In the Implementation Roadmap section, change `- [ ] Phase N:` to `- [x] Phase N:`
2. **Add test results** (if not already present):
   ```markdown
   **Test Results**: [total] tests passing
   **Standards Check**: PASS
   ```
3. **Append this phase's `## Trust Ledger` block** (§ The Trust Ledger block, below).
   Append only — never edit a prior phase's block.
4. **Write its evidence lines with the script** (§ The evidence lines, below). Never by hand.
5. Mark the overall task status `COMPLETE` only once all implementation phases are done

**Example edit:**
```markdown
# Before
- [ ] Phase 6: Newsletter Agent

# After
- [x] Phase 6: Newsletter Agent ✓

**Status**: COMPLETED - 2026-01-21
**Test Results**: 258/258 tests passing
**Standards Check**: PASS
```

#### Update `.sparkle/profile.md` if the phase changed it

Do this only when the phase changed a command, the layout, a test pattern or the stack. Edit the
section yourself, in the worktree: § Commands, § Layout, § Testing or § Stack.
Only a section whose state in `## Sources` is `value` is edited here.
A `derived` section is a digest of one of the project's own docs, so never edit it: change that doc,
and the digest follows on the next ignite refresh. When the phase changed how the project is built
or run (a new command, a new setup step), update the project's README the same way. Sparkle runs no
separate pass for inline comments.

#### Validation checkpoint

**BEFORE proceeding to the phase commit, VERIFY:**

1. ✓ `tasks/<slug>.md`: Phase checkbox changed from `[ ]` to `[x]` in Implementation Roadmap
2. ✓ `tasks/<slug>.md`: this phase's `## Trust Ledger` block is present and its
     `adversarial:` / `verifier:` / `standards:` fields are filled from the workers' returns,
     and its `phase_gate` is `{verdict: pending}`
3. ✓ `tasks/<slug>.md`: the block has its `quality:` lines, written by
     `scripts/quality-evidence.sh` (it exited 0)

**If any validation fails:**
- Log: "⚠️ Sparkle validation failed: [which file]"
- Fix the missing update before proceeding
- Proceed to the phase commit (git operations) only after all validations above pass

#### The Trust Ledger block (one per phase)

The evidence a build phase produces — the verifier verdict, the standards result, the
adversarial verifier's mutation score / survivors / kept tests — lives only in those
workers' returns, and is gone by the time `/sparkle:close` runs. So this step appends one
block per phase to the task file's `## Trust Ledger` section, and the phase commit commits it with
the phase. `/sparkle:close` reads the completed ledger back to assemble the trust package.

```yaml
- phase: <N>
  verifier: {tests: <p>/<t>, build: pass|fail|n/a, lint: pass|fail|n/a, spec: pass|pass-with-warnings|n/a, preexisting_failures: <N>}
  runner_summary: "<the verifier's runner_summary line, verbatim>"   # the test runner's own last line; "n/a" when the verifier returned n/a
  standards: {rule_violations_fixed: <N>, deferred_upgrades: <N>, llm_surface: yes|no|n/a}   # no lens values: quality-evidence.sh reads them from the kept standards report (the standards check)
  adversarial:
    techniques_resolved: "<scripts/adversarial-techniques.sh's why: lines, joined with '; '>"
    techniques_run: [<the agent's techniques_run line>]
    mutation: "<killed>/<total> killed on phase diff"   # or "n/a — <reason>"
    characterization: "<the agent's characterization line>"   # only when it ran
    survivors: [<file:line> — <what no test asserts>]    # [] if none
    adversarial_tests_kept: <N>
    adversarial_tests_discarded: <N>
    defects_found: <N>
    guard: pass                   # scripts/adversarial-guard.sh's result at the adversarial check (n/a — <reason> if it did not run)
  deliberately_not_tested: [<the TDD agent's block for this phase, one line each>]
  doc_mismatch: [<the TDD agent's DOC MISMATCH: lines for this phase, one each>]   # omit when there are none; /sparkle:close keeps them in roadmap/doc-drift.md
  quality:   # dimension | mode | checker | measured | threshold | result   ← scripts/quality-evidence.sh writes these
    - <one line per dimension>
  quality_off_by_default: <N>
  quality_note: diff-coverage — not in the coverage report, so not counted: <paths>   # only when diff-coverage is on and left files out
  phase_gate: {verdict: pending}   # filled by commands/build.md § The phase gate once the human answers
```

**`phase_gate` starts `pending`.** The phase commit carries the block before the human is
asked; `commands/build.md` § The phase gate fills the field in place, in its own small commit, once
the human answers (why: the phase gate's opening note). That fills this phase's own still-open
field; it is not an edit of a prior phase's block.

`Trust Ledger` is a `taxonomy://TASK_SECTIONS` heading, so `taxonomy-lint.sh`'s `task-sections` check accepts
it. Every field traces to a process that ran — grounded evidence, not a self-report
(`docs/guiding-principles.md` § Compounding). `scripts/phase-approval-check.sh` reads it before the
next phase starts.

#### The evidence lines

Once the block is written, run the script; it inserts the `quality:` lines just above
`phase_gate`. Pass the `quality.md` the phase is judged by, which `judged-quality.sh` writes (the
metadata branch's; where that branch has none, the registry's defaults apply: fourteen dimensions
enforced and four advised). Exit 2 from it: stop and show its message.

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --quality "$Q" .sparkle/tasks/<slug>.md <N>
```

One line per dimension the project chose, `dimension | mode | checker | measured | threshold |
result`, then a count of the dimensions left off by default. What each line says depends on the
dimension's effective cadence (`scripts/quality-topology-check.sh --effective`, the project's
`quality.md` over the registry's default), and the script decides it, never you:

| Cadence | The line's result |
|---|---|
| `per-phase`, `per-pr`, `per-push` | measured now (nothing stores a per-pr or per-push reading anywhere else yet, and a skip would tell the profile the dimension did not apply): every value is read from a field above, through the script's fixed table (`docs/quality-programme-design.md` § Evidence lines), so the fields must be filled from the workers' returns first |
| `verify` | `pending`: `/sparkle:verify`'s capture fills it (`quality-evidence.sh --verify`) from the running app. Latency is one by default |
| `nightly`, `weekly`, `release` | `skipped — runs <cadence>, not per phase`: its reading comes from the scheduled run, on the `sparkle-readings` branch, not this phase |

A line still `pending` when the task closes is `not covered`, never met.
Exit 1 means a field is not a reading, or
`quality.md` fails its check: fix that, then run it again. It writes nothing on a failure.

`process-integrity` also starts `pending`: its gate, `scripts/commit-guard.sh`, runs at the phase commit,
after this block is written. The phase gate fills it from the guard's exit code
(`quality-evidence.sh --guard-exit 0 ...`), in the same commit as the phase gate.
