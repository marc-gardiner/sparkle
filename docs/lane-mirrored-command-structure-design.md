# Lane-Mirrored Command Structure

> **Superseded by ROADMAP.md Phase 97 (v11.0.0)** for the graph and lanes it describes:
> `graph/workflow-graph.yaml` and the lane-per-node model were removed. The command renames
> and merges it records still stand. Kept as history.

*Revised 2026-08-26 after a design review against the repo. The review corrected one
factual claim (the benchmark harness's command sequence), resolved one open question (where
the lane list is declared), added mechanics the reclassification of `spike` needs to be
legal, re-sliced the execution plan by risk, and surfaced three decisions that were being
made implicitly — D1–D3, **settled the same day** and recorded below.*

*Status: **complete.** **PR1 landed** 2026-08-26 as v5.0.0 (auto-build cut). **PR2 landed**
2026-08-26 as v5.1.0 (the two merges). **PR3 landed** 2026-08-26 as v6.0.0 (the jargon fixes
and the graph lane renames). The command table below still shows the full lane-prefix
scheme; D1 deferred the prefixes, so read those `spec-`/`ops-`/`learn-` names as the design's
original shape, not as what shipped — the only command files that changed name are
`creative.md` -> `design.md` and `spike.md` -> `research.md`. Node ids elsewhere in this
document are as-written at design time and are deliberately not swept forward;
`graph/workflow-graph.yaml` is the live truth.*

*Three things PR3 settled that this document left open. **`spec.research` took the
lifecycle-lane path, not the `ops.research` fallback** — with conditional provenance stated
per-invocation, an `entry_points` declaration, and `next: spec.intake` rather than a
`research_required` branch on `spec.complexity-fork` (that fork asks how big the work is;
whether it needs research first is a different question). **`map` was eliminated rather than
kept for `c4`/`rules-index`/`ux-ingest`** — the knowledge-vs-configuration split decided
nothing the graph acts on. **`.sparkle/creative/` keeps its name**, because it is one member
of a task-file schema cluster (`taxonomy://TASK_SECTIONS`, `taxonomy://CREATIVE_PHASE_TYPE`)
that `scripts/taxonomy-lint.sh` gates `/sparkle:plan` and `/sparkle:build` on; renaming the
directory alone splits one vocabulary across two names, and renaming the cluster invalidates
every task file ever written. Tracked as its own ROADMAP item under Phase 52, and since
2026-11-03 under Phase 65 (Vocabulary audit).*

## Context

Sparkle's workflow graph (`graph/workflow-graph.yaml`) already models the full command
surface as lanes (`entry`, `shape`, `make`, `prove`, `learn`, `land`, `map`, `ops`), each
node pointing at the slash command that performs it. But nothing about the *file system* or
the *command names themselves* reflects that structure — `commands/`, `agents/`, and
`context/` are flat, alphabetically-ordered listings, and command names (`build`, `verify`,
`creative`, `spike`...) don't declare which lane they belong to. Marc wants the physical
structure and the naming to mirror the graph directly, so the lane a command belongs to is
obvious from its name, not something you have to already know or go look up.

What started as a rename pass became a real taxonomy redesign once we looked at what each
command actually does: several were misnamed (`creative`, `spike` were jargon), several
existed as separate commands only because `/sparkle:ignite` never grew subcommands the way
`/sparkle:roadmap` did (`uat-init`, `ux-ingest`), `verify` and `uat` are both "prove it
works" checks that don't need to be two files, and `auto-build` turned out to have a real,
already-tracked conflict with this repo's own guiding principles.

Constraints and decisions established this session:

- **A command's slash-name is one flat token — the lane can only be a filename prefix, not
  a folder.** For the `commands/*.md` layout Sparkle uses today, the name comes from the
  filename stem and `name:` frontmatter is ignored. Note the narrower scope of that claim:
  custom commands have since been merged into skills, and a plugin skill at
  `skills/<dir>/SKILL.md` **does** honour a frontmatter `name`, namespaced by the plugin
  ([slash-commands docs, "How a skill gets its command name"](https://code.claude.com/docs/en/slash-commands)).
  What that layout does *not* give is a nested command name — `/sparkle:spec:plan` is not a
  thing; nested namespacing appears only for project-level `.claude/skills/` path clashes
  (`/apps/web:deploy`). So filename-prefix naming survives either way. What the skills
  layout *does* give is **one directory per command, able to bundle its own supporting
  files** — which is a different answer to Phase 3 than lane folders, and is why the
  layout question is a decision gate below rather than a footnote.
- **Agents are more flexible** — dispatch name comes from a `name:` frontmatter field, not
  path, so agent files *can* physically move into lane subfolders. Recursive discovery is
  undocumented and untested in this repo — needs a live test before relying on it. That
  test must also run `scripts/agent-registry-guard.sh`: it globs `agents/*.md`
  **non-recursively** and its A1 check enforces `name:` matching the *filename*. Moved
  agents would not fail the guard — they would silently stop being checked by it, which is
  the worse outcome. The guard is part of Phase 2's diff, not an afterthought.
- **This deliberately reverses ROADMAP Phase 24's decision** to name commands for human
  intent over lane (`/sparkle:ship` kept its name over a lane-derived alternative). Record
  the reversal in `docs/workflow-graph-design.md` so it doesn't read as a contradiction.
- **`auto-build` is cut, not renamed.** `docs/guiding-principles.md` Lens 2 Principle 6
  ("unproven capability defaults to a reduced-autonomy or opt-in path until it has
  evidence") and Principle 7 ("human-in-the-loop cadence matches run length and blast
  radius — is there a circuit breaker for anomalous blast radius mid-run?") both describe a
  gap auto-build actually has: ROADMAP Phase 27 itself calls its subagent tier
  "unbenchmarked," and the blast-radius circuit breaker scoped for its "no-human-until-the-
  end mode" was deliberately deprioritized, never built. The principles argue for hardening
  (a circuit breaker + benchmarking) rather than prohibition, but Marc's call is to cut it
  now and track a compliant rebuild later rather than carry the gap forward under a new
  name.

## Decisions D1–D3 — settled 2026-08-26

A design review surfaced three questions that change what gets built, not just how. Marc
settled all three before PR1 opened. Recorded here with the reasoning, so a later reader sees a
decision rather than an omission.

**D1. Do the lane prefixes ship at all? — No.** Only the cut, the merges and the jargon fixes
ship. `/sparkle:go` is already documented as *the* entrypoint that infers the next action, which
makes per-command name discoverability a second-order problem; prefixes would trade a one-time
discoverability gain for permanently longer names on every invocation, paid for with a major
version break. The cut (auto-build), the merges (19 → 15 files becomes 19 → 15 without the
renames) and the jargon fixes (`creative`→`design`, `spike`→`research`) carry nearly all the
value and none of that cost. **Consequence:** PR3 does not disappear — it shrinks to the two
jargon renames plus the graph lane renames those need (`shape`→`spec`, `make`→`build`,
`prove`→`verify`, `map` eliminated). The command table below still describes the full scheme;
read the `spec-`/`ops-`/`learn-` prefixes in it as *deferred*, not adopted. The prefixes become
a separate, later decision, judged on whether the slash menu is actually the surface people use.

**D2. If prefixes ship, is the scheme total or partial? — Declared-partial, stated plainly.**
The scheme as tabled is partial: `build`, `verify`, `ship` and `go` carry no lane. That is
defensible — the prefix is a **grouping affordance for the crowded lanes (`spec`, `ops`), not a
total function** — but it was never said out loud, which is what made `learn-reflect` taking a
prefix while `ship` does not read as an oversight rather than a rule. It is now said out loud.
Going total (`land-ship`, `verify-run`, `build-phase`) was rejected: it renames the commands
nobody was confused about and makes `ship`, the clearest name in the set, worse. Node-id stutter
(`build.build`, `verify.verify-gate`) is accepted as a known cost. This decision is dormant
while D1 holds; it applies whenever prefixes are revisited.

**D3. Lane folders, or one directory per command? — Neither yet; test first.** Phase 3 assumes
`context/<lane>/`, but if Sparkle migrates to the plugin `skills/` layout each command becomes a
directory that bundles its own supporting files, and per-command co-location may beat lane
grouping — files would sit next to their single consumer instead of being classified by grep.
PR1–PR3 do not depend on the answer; Phase 3 entirely does. **Consequence:** a time-boxed
one-hour `skills/`-layout test is a blocking prerequisite on Phase 3 and is tracked as its own
ROADMAP item. Phase 3 is not scheduled until it returns an answer.

## The approved design

**Lane renames:** `shape`→**spec**, `make`→**build**, `prove`→**verify**. **`map` is
eliminated** — `c4`, `rules-index` and `ux-ingest` fold into `ops`, and `spike` moves to
`spec` (with the mechanics below). `entry`, `learn`, `land` unchanged.

**Command table** (19 files → 15; four removed via one cut and three merges):

| Old command | New command | Lane | Note |
|---|---|---|---|
| `task` | `spec-task` | spec | |
| `plan` | `spec-plan` | spec | |
| `creative` | `spec-design` | spec | renamed — "creative" was jargon for design exploration |
| `brainstorm` | `spec-brainstorm` | spec | |
| `spike` | `spec-research` | spec | renamed (jargon) **and** reclassified — it never touches code, it feeds `/sparkle:plan` directly. The reclassification has real mechanics attached; see "Research is two modes, not one" below |
| `build` | `build` | build (was make) | unprefixed — lane renamed to match the command |
| `auto-build` | *(cut)* | — | see above; agents deleted too (`auto-build-orchestrator-agent`, `auto-build-phase-reviewer-agent`, `auto-build-final-reviewer-agent`) |
| `verify` | `verify` | verify (was prove) | unprefixed; gains a subcommand, absorbing `uat` |
| `uat` | *merged into* `verify` | verify | becomes `verify uat`; keeps its own node (`verify.uat-gate`) |
| `reflect` | `learn-reflect` | learn | |
| `ship` | `ship` | land | unprefixed — kept; it archives the task, promotes learned rules, and opens/extends the PR, which is genuinely "ship this work" in plain language, not jargon |
| `go` | `go` | — | unprefixed — universal router, not a lane member |
| `c4` | `ops-c4` | ops (was map) | map eliminated |
| `rules-index` | `ops-rules-index` | ops (was map) | map eliminated |
| `ux-ingest` | *merged into* `ops-init` | ops | becomes `ops-init ux`; keeps its own node (`ops.ux-ingest`) |
| `init` | `ops-init` | ops | gains `uat` / `ux` subcommands, mirroring `/sparkle:roadmap`'s existing subcommand pattern |
| `doctor` | `ops-doctor` | ops | |
| `roadmap` | `ops-roadmap` | ops | |
| `uat-init` | *merged into* `ops-init` | ops | becomes `ops-init uat`; keeps its own node (`ops.uat-init`) |

Final 15: `spec-task`, `spec-plan`, `spec-design`, `spec-brainstorm`, `spec-research`,
`build`, `verify`, `learn-reflect`, `ship`, `go`, `ops-init`, `ops-doctor`, `ops-roadmap`,
`ops-c4`, `ops-rules-index`.

### A merge is a dispatcher, not a concatenation

Both merges have to be built as subcommand dispatch into a context file, not as pasted
prose, or they break the thing Sparkle is built on. `init.md` is already the largest
command in the plugin at 986 lines; adding `uat-init.md` (340) and `ux-ingest.md` (206)
inline makes ~1,500 lines that load on **every** invocation, including
`/sparkle:ops-init ux`. `verify.md` (344) plus `uat.md` (481) is 825 on the same terms.
That is progressive context loading run in reverse.

The pattern to follow already exists: `context/ignite/` holds init's sub-flows today.
`ops-init.md` stays thin and each subcommand branch loads
`context/ignite/ux-ingest.md` or `context/ignite/uat-init.md`; `verify.md` stays thin and
`verify uat` loads `context/verify/uat.md`. The merged command files should end up
*shorter* than `init.md` is now, not longer.

### Research is two modes, not one

`/sparkle:spike` supports `--topic`, and in that mode there is explicitly no work file
(`commands/spike.md:87`). That is exactly why it sits in `map` today: the graph's own file
header says map/ops nodes carry no provenance because they are task-independent — no slug,
so no ledger to append to. Moving it into `spec` without saying more would make it a
lifecycle node whose ledger entry has nowhere to go on half its invocations.

The reclassification still holds, but it needs three things spelled out in the graph:

1. **Provenance is conditional on mode, not on lane.** The header's rule is already
   per-invocation, not per-lane — it generalises the carve-out to "no work item to record
   against," the condition each command's own `skip_when: invocation_names_no_work_item`
   guard tests. Work-slug mode records an entry; `--topic` mode records none, and the node
   says so. That extends an existing rule rather than inventing an exception, but it *is*
   the first time a lifecycle-lane node carries it, so the file header needs updating too.
2. **`spec.research` joins `entry_points`.** Research-before-task is the main reason to run
   it pre-plan, and a ledger whose first lifecycle node is `spec.research` fails the
   completeness check unless it is a declared entry point.
3. **It needs a real edge.** Today the path is `spec.intake → spec.complexity-fork →
   spec.plan` with no branch point available. Either `spec.complexity-fork` gains a
   `research_required` branch, or `spec.research` sits ahead of `spec.intake` with
   `next: spec.intake`. Pick one; an unreachable node fails the validator.

*Simpler fallback if conditional provenance is judged too subtle:* leave it
task-independent as `ops-research`/`ops.research`, taking the jargon fix without the
reclassification. Cheaper, and it keeps the "lifecycle lanes are always ledgered" rule
clean.

### The dispatch fork's branch keys stop being command names

`entry.dispatch-fork` keys its branches on the command, and its comment says each branch
names the first lifecycle node *that command* enters. Both merges break that one-to-one
assumption: a single `verify` key cannot route to `verify.verify-gate` or `verify.uat-gate`
depending on a subcommand argument, and the same holds for `init` / `init ux` /
`init uat`. The keys become **invocation names** — `verify`, `verify_uat`, `init`,
`init_ux`, `init_uat` — and the fork's comment has to be rewritten to say so. This is the
consistent reading of the N-nodes-to-1-command pattern the design already invokes for
`ship`: the merges change how a command is *typed*, not how many distinct things the graph
knows it can do.

**Agent renames that follow from the jargon fixes:**
- `spike-*-agent.md` (11 files) → `research-*-agent.md`, `name:` field updated to match
- `creative-*-agent.md` (4 files) → `design-*-agent.md`, `name:` field updated to match

**Agents deleted** (auto-build cut): `auto-build-orchestrator-agent.md`,
`auto-build-phase-reviewer-agent.md`, `auto-build-final-reviewer-agent.md`.

**Graph node changes** (`graph/workflow-graph.yaml`):
- `shape.*` → `spec.*`, `make.*` → `build.*`, `prove.*` → `verify.*` (mechanical prefix
  swap across every node id, edge, and `next:`/`on_fail:` reference)
- `shape.creative` / `shape.creative-fork` → `spec.design` / `spec.design-fork`
- `map.spike` removed; new `spec.research` node added (command `sparkle:spec-research`),
  positioned as an optional pre-`spec.plan` step — with the entry-point declaration, the
  edge, and the conditional-provenance note from "Research is two modes, not one" above.
  The file header's map/ops no-provenance paragraph needs amending in the same edit
- `map.ux-ingest` → `ops.ux-ingest` and `ops.uat-init` both **stay as distinct nodes**, now
  both dispatched from `ops-init` — the same N-nodes-to-1-command pattern used for
  `verify`/`verify uat`, and for the same reason: the graph is the canonical map of the
  whole command surface, and three behaviours collapsed into one node is three GPS
  positions lost. Merging the *commands* is a typing decision; it is not a claim that the
  three do the same thing
- `map.c4` → `ops.c4`, `map.rules-index` → `ops.rules-index`; `map` lane and `map.done-end`
  removed entirely (`ops.done-end` absorbs the terminal)
- `prove.uat-gate` stays a distinct node (`verify.uat-gate`) but now maps to the same
  command file as `verify.verify-gate` — the same N-nodes-to-1-command pattern `ship`
  already proves works
- `entry.dispatch-fork`: drop the `auto_build` branch; rekey the merged commands to
  invocation names per "The dispatch fork's branch keys stop being command names" above;
  rewrite the branch comment that asserts one key per command
- **The lane list is not a separate closed set** — `scripts/lib/graph-validate.awk:88`
  reads it from the graph's own `lanes:` line, so editing `lanes:` in the YAML is the whole
  change. (Resolved during review; the earlier "confirm exact location during execution"
  caveat is dead.)
- `make.phase-each` (→ `build.phase-each`) stays — it's the general phase-loop structure
  `/sparkle:build` already drives one phase at a time; only the *unattended, all-phases*
  automation on top of it is what's being cut
- Node-id stutter is a known cost of the lane renames: `make.build` → `build.build`,
  `prove.verify-gate` → `verify.verify-gate`. Ugly, not wrong. Flagged so it isn't
  discovered mid-edit and "fixed" into an inconsistent naming scheme (see D2)

**Physical directory moves** (context/, templates/, and agents/ pending the live test):
group into `<dir>/spec/`, `<dir>/build/`, `<dir>/verify/`, `<dir>/learn/`, `<dir>/land/`,
`<dir>/ops/`, plus a `<dir>/shared/` bucket for cross-cutting infra used by more than one
lane (e.g. `entry-lane.md`, `branch-routing.md`, `workflow-graph.md`,
`cacheable-prompt-layout.md`, `canonical-taxonomy.md`) and `context/archive/` staying
exactly where it is (already explicitly "not loaded by any command"). Classify each file by
grepping who currently loads it (`grep -rl "<filename>" commands/ agents/ context/`) — a
file loaded by exactly one lane's commands moves into that lane's folder; a file loaded
across lanes goes to `shared/`. `scripts/` stays flat — it's predominantly Tier-0 gates used
by every lane, so nesting it adds risk for no alignment gain. **All of this is contingent on
D3** — if Sparkle moves to the plugin `skills/` layout, per-command directories may be the
better home and the lane-folder classification never happens.

**Versioning:** unambiguous SemVer **major** bump (every command renamed, several removed).
`CHANGELOG.md` gets a new dated section with the full rename table above as the migration
note (no backward-compat aliases — per standing no-compat-shim preference, and Sparkle has
no known external installs yet).

**Downstream references to fix that aren't in commands/agents/context directly:**

- **The benchmark harness is already stale, in two ways this effort has to clean up.** The
  earlier claim here — that `scripts/hello-world-check.sh` and `benchmark/smoke.py` drive
  `/sparkle:task → /sparkle:auto-build → /sparkle:ship` — was read off their header
  comments and is wrong. The real sequence is `benchmark/harness.py:151-156`:
  `task → reflect → archive`. Auto-build was deliberately removed from it, with a comment
  explaining why ("It was in the sequence originally by a mistaken assumption"). And
  `archive` is a command that stopped existing at Phase 24. So the harness's default run
  cannot work today, before this effort touches it. Fix the stale header comments in
  `hello-world-check.sh:3` and `smoke.py:5`, and fix the sequence itself to real command
  names.
- **What actually couples to auto-build is `harness.py`, not the sequence:** `:66-67`
  parses auto-build's own status enum (`AUTO_BUILD_COMPLETE`) into `STATUS_MARKERS`, and
  `:431` implements a re-dispatch path "per commands/auto-build.md Step 4". Both come out
  with the command. That is the real removal work, and it is easy to miss because it does
  not read as a command reference.
- `skills/benchmark-compare/SKILL.md:24,38` names `/sparkle:auto-build` and the
  `task → auto-build → archive` sequence — same two corrections.
- CLAUDE.md's Commands table, Complexity Levels table, Subagents section (drop the
  Auto-Build Agents subsection entirely), and the Plugin Structure file tree all need the
  new names.
- **`.sparkle/creative/` is a `.sparkle/` directory rename hiding inside the `creative`→`design`
  jargon fix** — 68 references across `commands/`, `context/`, `agents/`, `templates/`.
  Either rename the directory (and accept that it is a migration for any initialized
  project) or keep `.sparkle/creative/` and accept the command/directory mismatch. Decide
  deliberately; do not let a rename sweep decide it by accident.

## Execution plan (phased — this is too large for one sitting)

Stage it the way this repo already staged the graph work itself (Phases 6/7/20/24): add a
new ROADMAP phase for the whole effort, land it as a sequence of PRs, not one.

The original slice put three real logic merges, fifteen renames, the graph rewrite, the
reference sweep and the version bump in a single PR — which contradicted this section's own
heading. **Re-sliced by risk, so a failure in the risky part doesn't block the mechanical
part.** Each of PR1–PR3 is independently revertable and independently green.

**Step 0 (before any PR):** save this plan into the repo as this file, alongside
`docs/workflow-graph-design.md`, so it survives as the design record. *(Done — this file.)*
Settle D1–D3. *(Done — see § Decisions D1–D3 above. D1 said the prefixes wait, so PR3 is
rescoped to the jargon fixes and the graph lane renames rather than deferred outright.)*

**PR1 — cut auto-build.** *(Landed 2026-08-26 as v5.0.0.)* Self-contained, breaking, and
verifiable without touching anything else. Two things the plan below did not anticipate came out
with it: `build-orchestrator-agent.md`'s **Remediation Mode**, dead once its only dispatcher was
deleted, and `Halt Record` in `taxonomy://TASK_SECTIONS`, which auto-build was the only command
to write. `scripts/reference-guard.sh` also turned out to be red on a clean `main` — it walked
the gitignored `.untracked/` folder despite its own header claiming tracked files only — and was
scoped to match its contract.
1. Delete `commands/auto-build.md` and the three dedicated agents
   (`auto-build-orchestrator-agent`, `auto-build-phase-reviewer-agent`,
   `auto-build-final-reviewer-agent`).
2. Drop the `auto_build` branch from `entry.dispatch-fork`; run
   `bash scripts/graph-validator.sh`.
3. Clean up the harness coupling: `harness.py:66-67` (`AUTO_BUILD_COMPLETE` marker),
   `harness.py:431` (Step 4 re-dispatch), `smoke.py:5` and `hello-world-check.sh:3` header
   comments, `skills/benchmark-compare/SKILL.md:24,38`. Fix the already-broken
   `archive` → `ship` sequence in `harness.py:151-156` while in there.
4. CLAUDE.md: drop the Auto-Build Agents subsection, the command-table row, and the
   Plugin Structure entries.
5. Version bump (major) + CHANGELOG entry calling the removal a breaking change.
6. ROADMAP: the tracking phase for this whole effort, plus the explicit open item for
   auto-build's compliant rebuild (blast-radius circuit breaker + benchmarking per Lens 2
   P6/P7, before it is reintroduced in any form).
7. `bash scripts/agent-registry-guard.sh`, `bash scripts/reference-guard.sh`, `tests/run.sh`.

**PR2 — the merges.** *(Landed 2026-08-26 as v5.1.0.)* Behavioural, needs live testing, and the
highest-risk work in the effort. Built as dispatchers per "A merge is a dispatcher, not a
concatenation" above.
1. `uat.md` → a `verify uat` subcommand of `verify.md`, its body moved to
   `context/verify/uat.md`.
2. `uat-init.md` and `ux-ingest.md` → `init uat` / `init ux` subcommands of `init.md`,
   bodies moved to `context/ignite/`.
3. Graph: rekey `entry.dispatch-fork` to invocation names; keep `ops.ux-ingest` and
   `ops.uat-init` as distinct nodes; rewrite the branch comment.
4. Live-test the merged commands' argument parsing in a scratch project *before* the
   renames land on top of them — a parsing bug is much easier to see when the command is
   still called `/sparkle:ignite`.
5. Guards + `tests/run.sh`.

*Two things the plan above did not anticipate came out with it.* **The default flows had to
move out too**, not just the merged-in ones: leaving `init.md`'s own 950-line bootstrap inline
would have made `/sparkle:ignite ux` load ~1,150 lines to do 200 lines of work — the exact
failure this section names, arriving through the door it was not watching. So
`context/ignite/ignite-flow.md` and `context/verify/code-verification.md` exist alongside the two
merged sub-flows, and the dispatchers are 115 and 137 lines. **And G13 needed relaxing**: a
node's `command` had to become the whole invocation (`sparkle:verify uat`), because
`/sparkle:go` reads that field to tell a user what to run, and a bare `sparkle:verify` at
`prove.uat-gate` routes them into code verification instead of the browser walk.

**PR3 — jargon fixes and the graph lane renames.** A huge diff, but a mechanical one the
scripts can actually verify. **Rescoped by D1: no lane prefixes.** What remains is
`creative`→`design`, `spike`→`research`, and `shape`/`make`/`prove`/`map` →
`spec`/`build`/`verify`/(eliminated) in the graph. The command files keep their current names
apart from those two.
1. Rename `commands/creative.md` → `design.md` and `commands/spike.md` → `research.md`, with
   the prose rewrites inside them, the `creative-*`/`spike-*` agent renames and their `name:`
   frontmatter, and the `.sparkle/creative/` decision. Every other command file keeps its name.
2. Rewrite `graph/workflow-graph.yaml` per the node-change list; run
   `bash scripts/graph-validator.sh`.
3. **Two sweeps, not one.** The command sweep (`sparkle:<old-name>` across `commands/`,
   `agents/`, `context/`, `templates/`, `docs/`, `README.md`, `CLAUDE.md`, `ROADMAP.md`,
   `CHANGELOG.md`, `tests/`, `scripts/`, `skills/benchmark-compare/`, `benchmark/`) misses
   every lane and node id, because those never contain the string `sparkle:`. Add a second
   sweep for `\b(shape|make|prove|map)\.` — it hits `tests/` (61 references to `shape.*`
   alone, across five test files) and, critically, the hardcoded node ids in
   `scripts/lib/ledger-parse.awk:16-24` (`shape.intake`, `shape.plan`,
   `shape.complexity-fork`, `make.phase-each`) and
   `scripts/lib/provenance-validate.awk:44` (`land.archive`).
4. Version bump + CHANGELOG rename table.
5. Guards + `tests/run.sh` in full.

Each PR: branch `refactor/lane-mirrored-command-structure-<n>`, body per this repo's own
convention (`context/pr-conventions.md` § 1 — Intent → Story → Verification), with
`bash scripts/pr-body-guard.sh` run on the body before publishing.

**Follow-up sessions — Phase 2:** live-test agent subdirectory discovery first — move one
low-traffic agent file into a lane subfolder, dispatch it by its `name:` frontmatter value,
confirm it resolves, **and confirm `scripts/agent-registry-guard.sh` still checks it**
(it globs `agents/*.md` non-recursively today, so making it recursive is part of this
phase's diff, not a follow-up). Then move + rename the `spike-*`/`creative-*` agent files
and the rest, or flat-rename if the test says nesting doesn't work, and update their path
references.

**Follow-up sessions — Phase 3:** blocked on D3's one-hour `skills/`-layout test, which is
now a tracked ROADMAP item rather than an assumption. *(Dropped 2026-11-03 with the test:
Phase 97 removed the lanes this reorg would sort by. See ROADMAP.md § Dropped.)* If lane folders win, classify and move the
100+ `context/` and `templates/` files per the grep-classification rule above; if
per-command directories win, the reorg is a different shape entirely. Either way, update
the remaining `${CLAUDE_PLUGIN_ROOT}` references and sweep
`docs/*.md`/`README.md`/`CLAUDE.md` for stale command names and structure descriptions.

## Verification

Run on every PR:

- `bash scripts/graph-validator.sh` — graph structurally valid after each edit to it
- `bash scripts/agent-registry-guard.sh` — every agent file's `name:` still matches its
  filename and every dispatch site still resolves. Non-negotiable on PR1 (agents deleted)
  and Phase 2 (agents moved); the failure it catches is silent at runtime
- `bash scripts/reference-guard.sh` — no stale `${CLAUDE_PLUGIN_ROOT}` paths
- `tests/run.sh` — full suite green, including the provenance-validator tests

Per-PR, beyond the guards:

- **PR1:** confirm `/sparkle:auto-build` and its three agents are fully gone — no dangling
  references, no orphaned graph node, no `AUTO_BUILD_COMPLETE` left in `STATUS_MARKERS`.
  Run `benchmark/smoke.py` — it has not been runnable since Phase 24 renamed `archive`, so
  a green run is a real repair, not a regression check
- **PR2:** invoke `/sparkle:ignite`, `/sparkle:ignite ux`, `/sparkle:ignite uat`,
  `/sparkle:verify` and `/sparkle:verify uat` in a scratch project — subcommand parsing
  branches correctly, and each subcommand loads only its own context file (check the
  loaded-file list, not just the outcome: a merge that works by pasting everything inline
  passes a behavioural test and fails the point of the merge)
- **PR3:** invoke a renamed command (`/sparkle:design`) in a scratch project to confirm
  Claude Code registers the new flat filenames. Grep for surviving `shape.`/`make.`/
  `prove.`/`map.` node ids outside `context/archive/` — the second sweep either found
  everything or it did not
- **Phase 2 gate:** the agent-subdirectory live test, with the registry guard made
  recursive, is its own gate before the bulk agent move is scheduled
