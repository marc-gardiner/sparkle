# Sparkle Refresh (Existing Repos)

**Purpose**: When Sparkle is already set up, check `.sparkle/profile.md` against the project as it is now. A profile that is current costs one script run and no agents.

**When to run**: `.sparkle/profile.md` exists on the metadata branch and ignite is run again. (A project that has `.sparkle/` but no `profile.md` has nothing to refresh: it runs the brownfield or greenfield flow, which writes one.)

#### Check, with scripts only

The probe has already run (Discovery); use its output. Then run the check from the project root:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh
```

It prints `FAIL <check>: ...` lines, then `STALE <question> <path>` lines, then a last line. A `STALE` line
means a doc or file the answer was read from has changed since (`## Sources` holds each one's git
blob id). Also read `## Sources` for three kinds of row:

- **Stale**: a `STALE` line names the question.
- **Open gaps**: rows in state `gap`.
- **Greenfield rows**: state `none` with Checked `greenfield`. The project had no code then. If the
  probe's `MATURITY ===` section now classes it as brownfield
  (`context/ignite/brownfield-exploration.md § Classification Criteria`), they are open again.

`FAIL` lines: show them and fix them with the human before anything else; a refresh does not build on
a profile that does not pass.

Nothing stale, no open gaps, no greenfield rows → say `profile current`, run nothing else, and go on to
the rest of ignite.

#### Re-dispatch only what needs it

Use the explorers and prompts of `context/ignite/brownfield-exploration.md § Two explorers, in parallel`.
Each keeps its own `model: "sonnet"` and `effort: "medium"`, so none inherits the session's model.

| What is stale or open | Dispatch |
|---|---|
| a `derived` question (purpose, principles, architecture, or a derived external-systems) | **the doc-digests explorer** for those questions only, with the DOCS lines of their sources. Description: `SM · Explore doc digests refresh` |
| `commands`, `layout`, `testing`, `stack` or a value `external-systems` (a `value` row) | **the code-facts explorer**, asked for the blocks of the stale questions only. Description: `SM · Explore code facts refresh` |
| an open `gap` or a greenfield row | the three-way question of `context/ignite/brownfield-exploration.md § Show the init report, then ask about the gaps`, then the doc-digests explorer or the code-facts explorer as the answer needs |

Dispatch the two in parallel when both are needed. Never touch an `owner` row or a `none` row that is
not a greenfield row: the human decided those. A `dismissed:` line under a bullet in
`.sparkle/roadmap/profile-gaps.md` turns that question into a `none` row, and the bullet goes.

A `value` row's section is regenerated from the code-facts explorer's new block; it may have been edited by hand, so show
the human the difference and keep their edit where it is not wrong. A `derived` section is replaced
whole, because it is never edited by hand.

#### Apply the changes

1. Rewrite each changed section and its `## Sources` row (new blob ids, today's date). A blob id for
   `CLAUDE.md` follows the rule of `context/ignite/brownfield-exploration.md § Write .sparkle/profile.md`:
   the Sparkle block is applied first, then the blob is `git hash-object CLAUDE.md`.
2. Update `.sparkle/roadmap/profile-gaps.md` to match the rows (a closed question loses its bullet;
   no bullets left → `git rm` the file).
3. When an explorer that ran reported a `DOC MISMATCH:`, update `.sparkle/roadmap/doc-drift.md` as
   `context/ignite/brownfield-exploration.md § Doc mismatches become one tracked item` says.
4. Run `scripts/profile-check.sh` again; it must pass.
5. Report what changed:
   ```
   <repo-name> · profile refresh done
   - profile.md: <questions refreshed> / current
   - gaps: <N open> / none
   ```
   the code-facts explorer's SURFACES block and the doc-digests explorer's QUALITY block, when either ran, are held for
   `context/ignite/quality-topology.md`, which runs later in the flow. When neither ran, the
   quality step works from what the profile and the probe say. That step also keeps
   `.sparkle/roadmap/quality-gaps.md` up to date (`context/ignite/quality-topology.md § Build the proposal`, the tracked-gaps step): a check that now has what
   it needed loses its bullet.

#### Go on to the rest of ignite

Proceed to `context/ignite/ignite-flow.md § Git Environment Detection`.
