# Init — Learner Loop setup (SBOM, toolchain, skill map)

**Loaded by** `context/ignite/ignite-flow.md § Optional Learner Loop Setup (Greenfield + Brownfield)`,
inline, the same way `context/ignite/ignite-flow.md § Optional E2E Setup (Greenfield + Brownfield)`
loads `e2e-init.md`. Not a
standalone `/sparkle:ignite` subcommand — there is no `/sparkle:ignite learn` token; this file only
ever runs as part of the default init flow, on first run when the user opts in.

**What this builds**: the Learner Loop's backbone, per `docs/learner-loop-design.md` § 3-5 —
a generated SBOM, a hand-kept toolchain manifest, and the first skill map derived from the two.
It does not build the rest of the Learner Loop (ROADMAP.md Phase 71 Steps 1-4 — the close-time
log entry, the plan-time preview, `/sparkle:learn`, measurement); those read `skill-map.yaml`
once it exists but are not part of this step.

**Default location**: `.sparkle/.local/learning/` (§ 6) — gitignored by `.sparkle/.local/`'s
existing `.gitignore` entry (`context/ignite/ignite-flow.md § Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)`),
so nothing this step writes needs a commit. This is the design's candidate default, not yet
confirmed against real multi-project usage; a project can move it by hand-editing the paths
below after the fact.

---

## When It Runs

- Offered inline by `context/ignite/ignite-flow.md § Optional Learner Loop Setup (Greenfield + Brownfield)`, after
  the optional C4 recommendation (`context/ignite/ignite-flow.md § Optional C4 Architecture Documentation (Brownfield Only)`),
  on **both** greenfield and brownfield first runs — only when the user opts in.
- On every re-run once `skill-map.yaml` already exists, this file is **not** re-entered — the
  refresh instead runs through `context/ignite/refresh.md`'s SBOM diff sub-step, which
  updates the same files without repeating the interview.

## Sparkle Integration

**Reads:**
- The Discovery probe's `ECOSYSTEM ===` section (`manifest:` lines) — whether any package
  manifest exists at all.
- `scripts/licence-scan.sh --sources` — the SBOMs to build, one per folder that holds an
  ecosystem's manifest.
- `.sparkle/product.md` and `.sparkle/architecture.md` — not required, but scanned for an
  existing roadmap item that names a not-yet-adopted dependency (feeds `future_arms`, § 3.5).

**Creates:**
- `.sparkle/.local/learning/sbom/` — one SBOM per folder of each ecosystem (and per .NET
  project), generated, never hand-edited.
- `.sparkle/.local/learning/toolchain.yaml` — from `templates/toolchain-template.yaml`.
- `.sparkle/.local/learning/skill-map.yaml` — from `templates/skill-map-template.yaml`.
- `.sparkle/.local/learning/log/` and `.sparkle/.local/learning/digest/` — created empty
  (`.local/` is gitignored wholesale, so no `.gitkeep` is needed).

**Does not touch:** any tracked Sparkle file. Everything this step writes lives under the
gitignored `.local/` tree — there is nothing to route through `chore/sparkle-init`.

---

## Workflow

### Skip Conditions

Skip this entire file **silently** (no prompt, no message) when any of:
- `.sparkle/.local/learning/skill-map.yaml` already exists (re-run territory — handled by
  Sparkle Refresh instead).
- No ecosystem manifest was detected in Discovery's `ECOSYSTEM ===` section (nothing to build
  an SBOM from).

### Opt-In Prompt

```
─────────────────────────────────────────────────────────────────────────────
OPTIONAL: Learner Loop Setup (skill map for the human running Sparkle)
─────────────────────────────────────────────────────────────────────────────

Sparkle's agent-rules loop already learns from every task for the next agent.
The Learner Loop is the same idea for the human: a skill map — generated from
what this project is actually built from (an SBOM), not a hand-written list —
that /sparkle:spec, /sparkle:build, and /sparkle:reflect can use later to spot
which arms a task touches and suggest a hands-on phase.

This step is entirely local: it writes generated SBOMs (one per project folder), a
short hand-kept toolchain file, and the first skill map to
.sparkle/.local/learning/ — gitignored, never shared, never read by an agent.

Set up the Learner Loop now? [y/N]:
```

If **N**: continue to `context/ignite/ignite-flow.md § CODEOWNERS Offer (optional)` (this file
contributes nothing further). Print no further output — same "skipped silently if declined"
discipline as E2E (`context/ignite/ignite-flow.md § Optional E2E Setup (Greenfield + Brownfield)`) and C4
(`context/ignite/ignite-flow.md § Optional C4 Architecture Documentation (Brownfield Only)`).

If **Y**: continue.

### Pick the Ecosystem and SBOM Tool

Each ecosystem the repo holds maps to its own SBOM tool (§ 3.2 — "whatever standard tool that
ecosystem has"):

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

| Manifest | Lockfiles | Ecosystem | Tool | Run |
|---|---|---|---|---|
| `package.json` | `package-lock.json` / `npm-shrinkwrap.json` / `yarn.lock` / `pnpm-lock.yaml` | Node (`node`) | `npm sbom` (npm ≥9, no install) — else `@cyclonedx/cyclonedx-npm` | `npm sbom --sbom-format cyclonedx --sbom-type application` |
| `pyproject.toml` / `requirements.txt` / `setup.py` | `poetry.lock` / `uv.lock` / `pdm.lock` | Python (`python`) | `cyclonedx-py` (`cyclonedx-bom` package) | `cyclonedx-py <mode matching the manifest found> -o sbom.cdx.json` |
| `go.mod` | `go.sum` | Go (`go`) | `cyclonedx-gomod` | `cyclonedx-gomod mod -json -output sbom.cdx.json` |
| `Cargo.toml` | `Cargo.lock` | Rust (`rust`) | `cargo-cyclonedx` | `cargo cyclonedx --format json`, then rename the emitted `<pkg>.cdx.json` |
| `pom.xml` | — | Java/Maven (`maven`) | `cyclonedx-maven-plugin` (Maven resolves it on the fly, no install step) | `mvn org.cyclonedx:cyclonedx-maven-plugin:makeAggregateBom`, then copy `target/bom.json` |
| `build.gradle` | `gradle.lockfile` | Java/Gradle (`gradle`) | `cyclonedx-gradle-plugin` | **Needs a one-time plugin declaration in `build.gradle` this step will not make on its own** (an outward-facing build-file edit is beyond init's remit here) — print the plugin snippet and the doc link, then skip this ecosystem's SBOM for now |
| `Gemfile` | `Gemfile.lock` | Ruby (`ruby`) | `cyclonedx-ruby` | `cyclonedx-ruby -p . -o sbom.cdx.json` |
| `composer.json` | `composer.lock` | PHP (`php`) | `cyclonedx-php-composer` | `composer CycloneDX:make-sbom --output-format=JSON --output-file=sbom.cdx.json` |
| `*.sln` / `*.slnx` / `*.csproj` / `*.fsproj` / `*.vbproj` / `Directory.Packages.props` / `Directory.Build.props` / `Directory.Build.targets` / `packages.config` | `packages.lock.json` / `packages.*.lock.json` | .NET (NuGet) (`dotnet`) | CycloneDX's .NET tool (`dotnet tool install --global CycloneDX`; runs on .NET 8, 9 and 10) | `dotnet-CycloneDX <file> -o <folder> -F Json -fn <name>`, once per project file (`*.csproj` / `*.fsproj` / `*.vbproj`) and per `packages.config`: `<file>` is the one the `build:` line names, and `<folder>` and `<name>` split the path it names. Solutions are not built from, so several at the root need no choice |
| `bun.lock` | — | Bun (`bun`) | `@cyclonedx/cdxgen` 12.9.1 through `npx` (Node 20 or newer; reads `bun.lock` itself, no install) | `FETCH_LICENSE=true npx --yes @cyclonedx/cdxgen@12.9.1 -t bun --spec-version 1.6 -o sbom.cdx.json .` |
| — | `bun.lockb` | Bun, binary lockfile (`bun-lockb`) | **None** — not covered: cdxgen does not parse Bun's binary lockfile | — |

**Bun is read from `bun.lock` by cdxgen.** `bun.lock` is the text lockfile since Bun v1.2, and
`bun.lockb` the binary one before it ([Bun's lockfile docs](https://bun.com/docs/install/lockfile)).
cdxgen's `-t bun` reads the text one and "the legacy binary lockfile (`bun.lockb`) is not parsed"
([cdxgen README](https://github.com/cdxgen/cdxgen#npm-and-javascript-package-managers)), so
`bun.lock` is the Bun row's manifest and `bun.lockb` has its own row with no Tool: a repo that holds
only a `bun.lockb` reads `not covered` in licence-compliance. cdxgen reads the lockfile itself, with
no install and no `node_modules`; it asks a registry for each licence only when
`FETCH_LICENSE=true` is set ([README](https://github.com/cdxgen/cdxgen#resolving-licenses)), so the
Run column sets it, and an SBOM built without it carries no licence at all (every component is then
a violation). The version is pinned at 12.9.1, the last `@cyclonedx/cdxgen` release, which runs on
Node 20 to 26 (the 13.x line, `@cdxgen/cdxgen`, needs Node 24). A folder at or below a `bun.lock`
gets this SBOM and no Node one: `npm sbom` reads `node_modules`, and stops with an error when there
are none. A workspace member cdxgen lists as a component may carry a licence looked up under its
name; clear it with `except <member> — <reason>` (`docs/quality-programme-design.md` § 66).

**The .NET names are patterns.** A `*` stands for any run of characters in a file's own name
(`*.csproj` is every C# project file, `packages.*.lock.json` every per-project lockfile),
anywhere in the repo; every other name is a literal file name.

**One SBOM per folder, and .NET's per project.** `scripts/licence-scan.sh --sources <repo>`
lists the SBOMs a repo needs, from this table and the files the repo holds (tracked, or
untracked and not ignored): one `build: <ecosystem> <folder> — <name>` line per folder that holds
a manifest of that ecosystem, the tool run in that folder (`.` is the repo root), and for .NET
one `build: dotnet <file> — <name>` line per project file and `packages.config`, since its tool
reads one file ([CycloneDX .NET README](https://github.com/CycloneDX/cyclonedx-dotnet): "The
path to a .sln, .slnf, .slnx, .csproj, .fsproj, .vbproj, .xsproj, or packages.config file").
The name mirrors the folder, so no two folders write the same file:

| Manifest | SBOM name |
|---|---|
| `package.json` (repo root) | `node.cdx.json` |
| `e2e/package.json` | `node/e2e.cdx.json` |
| `docs/requirements.txt` | `python/docs.cdx.json` |
| `src/Api/Api.csproj` | `dotnet/src/Api/Api.csproj.cdx.json` |

A lockfile adds no folder: one in a folder with no manifest of its ecosystem gets no SBOM of its
own (its change is still a dependency change). A manifest in an ignored or deleted folder gets
none either. `cannot build: <ecosystem>: <why>` is printed for an ecosystem it cannot list: `bun-lockb`,
or lockfiles with no manifest anywhere (`docs/quality-programme-design.md` § 43).

**npm workspaces.** A workspace root and each member folder get an SBOM each. npm's docs do not
say whether `npm sbom` at a workspace root lists its members' packages: the [`npm sbom`
page](https://docs.npmjs.com/cli/v11/commands/npm-sbom) says only that it lists "the
dependencies for the current project", and documents the `workspace` and `workspaces` configs.
Nothing here relies on either answer: a package that two SBOMs of one ecosystem both list is
counted once. Run in a member's folder, npm treats that member as the workspace in scope: "if
your current directory is in a workspace, the `workspace` configuration is implicitly set, and
`prefix` is set to the root workspace" ([npm workspaces
docs](https://docs.npmjs.com/cli/v11/using-npm/workspaces)).

**This table is read by more than this step.** `build-verifier-agent` builds licence-compliance's
SBOMs with the same Tool and Run columns, one per `build:` line `licence-scan.sh --needs-sbom`
prints, and `scripts/licence-scan.sh` reads the first four columns (through
`scripts/lib/licence.sh`): a change to any file named in the first two is a dependency change,
the first backticked word of the Ecosystem column is the ecosystem's id, and `not covered:` in
the Tool column is why that ecosystem cannot be read. Keep the backticks and the
`| Manifest | Lockfiles | Ecosystem | Tool |` header; the script refuses a table it cannot read
(`docs/quality-programme-design.md` §§ 31 and 42).

**List the SBOMs** with `bash ${CLAUDE_PLUGIN_ROOT}/scripts/licence-scan.sh --sources .` from
the repo root. Every `build:` line is built; there is no primary to pick. Keep each
`cannot build:` line for the summary.

**Check tool availability** for each ecosystem with a `build:` line (`command -v <tool>` or the
ecosystem-native equivalent). If missing and the ecosystem has an install command (all rows
except Gradle and `bun-lockb`), prompt:

```
<tool> is not installed. Install it now with `<install command>`? [y/N]:
```

If **N** or install fails: print the manual install command and leave that ecosystem out. When
no ecosystem is left, skip the rest of this file (no SBOM, no `skill-map.yaml` — nothing
partial is written). This is not a hard failure of init; it's an unmet dependency for an
optional step.

### Generate the SBOMs

For each `build:` line, run the tool's command from the table above, in the folder the line
names (for .NET, on the file it names). Write (or move) the result to
`.sparkle/.local/learning/sbom/<name>`, `<name>` being the one the line gives (`node/e2e.cdx.json`
for an `e2e/` folder), creating the directory tree first.

If a command errors, print the error and leave that folder out, as for a missing tool.

### Toolchain Interview (a handful of entries)

Short, per § 3.2 — "small, changes rarely, and is the one part of this that stays hand-
maintained on purpose." Four questions, prefilled where Discovery already knows the answer:

```
Q1/4: IDE or editor you build this project in? [detected: none — ask]:
Q2/4: CI system? [detected from Discovery's git/PRCLI signals, e.g. "GitHub Actions" if
      .github/workflows/ exists — else ask]:
Q3/4: Local pre-commit or session hooks actually in use, if any (comma-separated, or blank)?
      [detected: .agent-logs/*.sh if Sparkle's own session logging is configured]:
Q4/4: (auto-filled, not asked) Claude Code + Sparkle vSPARKLE_VERSION — from
      .claude-plugin/plugin.json
```

Read `templates/toolchain-template.yaml`, substitute the answers, write to
`.sparkle/.local/learning/toolchain.yaml`.

### Derive the Skill Map (§ 3.3 — the SBOM-to-skill-area mapping)

1. From each SBOM under `.sparkle/.local/learning/sbom/`, take the **direct** components — the
   root component's `dependsOn` list (CycloneDX's own graph, not a heuristic) — and pool them. Everything else in the SBOM is transitive
   and will inherit its arm from whichever direct package pulled it in; it is not listed
   per-component in `skill-map.yaml` (§ 3.3 — arms hold on the order of a dozen, not hundreds).

2. Group the direct components into skill areas using your own judgment about what they're
   for (a web framework, a test runner, an ORM, an observability SDK, a CLI toolkit, …) —
   this is the "one-time, mechanical-ish pass" § 3.3 describes, done once per project rather
   than something Sparkle infers generically. Aim for roughly a dozen arms; merge anything
   that would produce a single-component arm into a neighboring one unless the package is
   significant enough to stand alone (a database engine, the primary framework).

3. **Echo the proposed grouping before writing anything** (§ 2 principle 3 — propose, don't
   silently assert):

   ```
   Proposed skill map (from N direct components across <ecosystems>):

     <arm-id>       <display name>
       components: <pkg>, <pkg>, ...

     <arm-id>       <display name>
       components: <pkg>, ...

   Write this to .sparkle/.local/learning/skill-map.yaml? [Y/n/edit]:
   ```

   - **Y**: continue to write.
   - **edit**: ask which arm to rename, merge, split, or reassign a component to; re-render
     and re-confirm.
   - **n**: discard — skip the rest of this file without writing `skill-map.yaml`.

4. **Scores are placeholders, not an assessment.** Every arm starts at `steer: 3, hands: 1,
   confidence: L` with one evidence line saying so (see `templates/skill-map-template.yaml`).
   This step does not run a calibration interview — that is project-specific content
   (`docs/learner-loop-design.md`'s intro note: a personal skill assessment stays out of a
   tracked repo) and is explicitly out of scope here. The human recalibrates by hand, or
   through a future close-time proposal (Phase 71 Step 1, not built yet).

5. **`future_arms` (§ 3.5, optional)**: if `product.md` or `architecture.md` names an
   approved-but-unbuilt dependency (a roadmap item, an "eventually we'll add X" note), add it
   as a `future_arms` entry with `arrives_with` citing that source. Leave `future_arms: {}`
   if nothing qualifies — do not invent one.

6. Read `templates/skill-map-template.yaml`, substitute the confirmed grouping, write to
   `.sparkle/.local/learning/skill-map.yaml`.

### Create the Log/Digest Directories

```bash
mkdir -p .sparkle/.local/learning/log .sparkle/.local/learning/digest
```

Both start empty — Phase 71 Step 1 (`/sparkle:close` writing a log entry) and Step 3
(`/sparkle:learn` writing a digest) are what populate them; neither is built yet.

### Summary

```
✓ Learner Loop set up:
  .sparkle/.local/learning/sbom/             — <ecosystems>: <N> direct, <M> transitive components
  not built                                  — <each cannot build: line, a declined tool or a failed command, or none>
  .sparkle/.local/learning/toolchain.yaml    — <N> entries
  .sparkle/.local/learning/skill-map.yaml    — <N> arms

This is gitignored and local to this machine. Nothing reads it yet (Phase 71 Steps 1-4 are
not built) — it's ready for when they are.
```

Add one line to `context/ignite/ignite-flow.md § Final Summary and Next Steps` noting the Learner Loop was
configured, same pattern as the E2E and C4 notes.

---

## Usage

There is no direct invocation — this file only runs inline from
`context/ignite/ignite-flow.md § Optional Learner Loop Setup (Greenfield + Brownfield)`. To redo the setup
after declining it, re-run `/sparkle:ignite` (that section re-offers it as long as
`skill-map.yaml` doesn't exist yet).

---

## Error Handling

| Situation | Behavior |
|---|---|
| SBOM tool not installed, user declines install | Leave that ecosystem out; with none left, skip the rest of this file and write nothing |
| SBOM generation command errors | Print the error and leave that ecosystem out, as above |
| Gradle project (`build.gradle`) | Print the one-time plugin snippet and skip; no auto-edit of `build.gradle` |
| Several ecosystems, or one ecosystem in several folders | One SBOM per folder (one per project for .NET), as `licence-scan.sh --sources` lists; the skill map pools their direct components |
| An ecosystem with no SBOM (`cannot build:`, a declined tool, a failed command) | Left out, and named in the summary; the rest still build |
| User declines the skill-map proposal (`n`) | Discard; `skill-map.yaml` is not written, so `/sparkle:ignite`'s next re-run offers this step again |
| `product.md`/`architecture.md` missing or has no roadmap hints | `future_arms: {}` — never fabricated |

---

## Notes

- This step is **idempotent by absence**: once `skill-map.yaml` exists,
  `context/ignite/ignite-flow.md § Optional Learner Loop Setup (Greenfield + Brownfield)` never re-offers it —
  `context/ignite/refresh.md`'s SBOM diff sub-step takes over from here on every re-run.
- Nothing this file writes is read by an agent (`docs/learner-loop-design.md` § 2 principle 1)
  — it is written for a human, and for Phase 71's later steps once they're built.
