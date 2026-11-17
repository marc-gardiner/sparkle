# Brownfield Detection & Sparkle Bootstrap

**Purpose**: Detect if this is an existing codebase ("brownfield") vs a new/starter project ("greenfield"), and if brownfield, list the project's own docs, send two explorers, show what was found, ask about the gaps, and write `.sparkle/profile.md`.

#### Assess Codebase Maturity

Run the following checks to determine if this is a meaningful existing codebase:

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

```bash
# Count source files (excluding node_modules, vendor, build output, etc.)
find . -type f \( -name "*.ts" -o -name "*.tsx" -o -name "*.js" -o -name "*.jsx" -o -name "*.vue" -o -name "*.cs" -o -name "*.py" -o -name "*.go" -o -name "*.rs" -o -name "*.java" -o -name "*.rb" -o -name "*.php" -o -name "*.swift" -o -name "*.kt" \) \
  -not -path "*/node_modules/*" -not -path "*/.git/*" -not -path "*/vendor/*" -not -path "*/dist/*" -not -path "*/build/*" -not -path "*/__pycache__/*" -not -path "*/.venv/*" -not -path "*/bin/*" -not -path "*/obj/*" \
  2>/dev/null | wc -l

# Check for package manifests
ls package.json bun.lock pyproject.toml requirements.txt Cargo.toml go.mod pom.xml build.gradle Gemfile composer.json Package.swift 2>/dev/null
# .NET keeps its solution and project files in subfolders: look up to four folders down,
# skipping build output (bin/, obj/) and installed packages, as templates/sparkle-probe.sh does
find . -maxdepth 4 \( -name bin -o -name obj -o -name .git -o -name node_modules \) -prune -o -type f \
  \( -name "*.sln" -o -name "*.slnx" -o -name "*.csproj" -o -name Directory.Packages.props -o -name global.json \) -print 2>/dev/null

# Check git history depth (if git repo)
git rev-list --count HEAD 2>/dev/null

# Check for configuration files indicating mature project
ls .env.example docker-compose.yml Dockerfile Makefile tsconfig.json .eslintrc* eslint.config.* .prettierrc* jest.config.* vitest.config.* vite.config.* playwright.config.* .editorconfig 2>/dev/null
```

Where the supported stacks' names come from: .NET writes build output to `bin/` and `obj/`
([BaseOutputPath, BaseIntermediateOutputPath](https://learn.microsoft.com/en-us/visualstudio/msbuild/common-msbuild-project-properties)),
builds from a `.sln`, `.slnx` or project file ([dotnet build](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-build)),
reads `.editorconfig` for `dotnet format` ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format)),
and picks its test runner in `global.json` ([dotnet test](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-test));
`bun.lock` is Bun's lockfile ([docs](https://bun.com/docs/install/lockfile));
`eslint.config.*` is ESLint's config ([docs](https://eslint.org/docs/latest/use/configure/configuration-files)),
`vite.config.*` Vite's ([docs](https://vite.dev/config/)), and `playwright.config.*` Playwright's
([docs](https://playwright.dev/docs/test-configuration)).

#### Repository Structure Detection (Mono-repo vs Poly-repo)

**Purpose**: Determine if this is a mono-repo (multiple services/apps in one repository) or a poly-repo (single service/app per repository).

**Detection Checks:**

```bash
# Check for workspace configuration files
ls pnpm-workspace.yaml lerna.json nx.json turbo.json rush.json 2>/dev/null

# Check package.json for workspaces field
grep -l '"workspaces"' package.json 2>/dev/null

# Check for Cargo workspace
grep -l '\[workspace\]' Cargo.toml 2>/dev/null

# Check for Go workspace
ls go.work 2>/dev/null

# Count package manifests in subdirectories
find . -name "package.json" -not -path "*/node_modules/*" -not -path "*/.git/*" 2>/dev/null | wc -l

# Check for common mono-repo directory patterns
ls -d apps packages services libs modules projects 2>/dev/null
```

**Classification Criteria:**

**MONO-REPO** indicators (if ANY of these are true):
- Workspace config exists (pnpm-workspace.yaml, lerna.json, nx.json, turbo.json, rush.json)
- `package.json` contains `"workspaces"` field
- `Cargo.toml` contains `[workspace]` section
- `go.work` file exists (Go workspaces)
- Multiple `package.json` files in subdirectories (3+)
- Standard mono-repo directories exist (`apps/`, `packages/`, `services/`, `libs/`)

**POLY-REPO** indicators (default if none of the above):
- Single package manifest at root only
- No workspace configuration
- Single app/service structure

**Mono-repo Sub-classification:**

| Pattern | Tool/Convention | Characteristics |
|---------|-----------------|-----------------|
| `nx.json` | Nx | Task orchestration, affected commands, caching |
| `turbo.json` | Turborepo | Pipeline-based builds, remote caching |
| `lerna.json` | Lerna | Package publishing, versioning |
| `pnpm-workspace.yaml` | pnpm workspaces | Native pnpm workspace support |
| `rush.json` | Rush | Enterprise mono-repo management |
| `go.work` | Go workspaces | Multi-module Go development |
| `[workspace]` in Cargo.toml | Cargo workspaces | Rust multi-crate projects |
| Directory convention only | Custom | Manual workspace management |

**Hold the result, do not write it down.** The type, workspace tool, apps and shared packages go into the code-facts explorer's prompt (`§ Two explorers, in parallel`) and the summary's `Repository:` line. No file records them: the code-facts explorer turns them into Layout rows and workspace commands in `.sparkle/profile.md`.

#### Classification Criteria

**GREENFIELD** (simple starter repo) - skip to `context/ignite/ignite-flow.md § Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)`:
- Less than 10 source files, OR
- Less than 5 git commits, OR
- Only contains boilerplate/scaffold files (README, single config, etc.)

**BROWNFIELD** (meaningful existing codebase) - proceed to `§ Find the project's own docs`:
- 10+ source files, AND
- Multiple directories with source code, AND
- Evidence of established patterns (tests, configs, multiple modules)

#### Find the project's own docs (the probe, no model)

The probe's `DOCS ===` section, read at Discovery, already lists them. Do not run it again and do
not search for docs by hand. Each line is `doc: <path> | <line count> | blob <12 hex> | <first H1, or ->`,
or `doc: (none)`. Only tracked files are listed, so a gitignored folder of scratch files is never a
doc. What the list holds is one list shared with `scripts/profile-check.sh --provenance`
(`scripts/lib/profile.sh`, `profile_docs`): README, CONTRIBUTING and ARCHITECTURE files, `AGENTS.md`,
`CLAUDE.md`, `.editorconfig`, `docs/` (two levels, the first 40), ADR folders, and CI workflow files.

#### Two explorers, in parallel

Use the Task tool with the `Explore` agent type. Each dispatch below names its own `model` and `effort`:
an `Explore` dispatch that names none runs on the session's model (Opus, in the run that showed it).
The first two letters of its description say what it runs at (`SM` is sonnet, medium). The Agent tool
takes both per call ([Sub-agents](https://code.claude.com/docs/en/sub-agents#choose-an-effort-level)).
Paste the probe's whole output into each prompt.

**Both explorers also report mismatches.** If a document already in the project (README, the project's
`CLAUDE.md`, `docs/`, a CONTRIBUTING file) says something the code disagrees with, such as a wrong count
("all 94 fixtures must pass" when there are 133) or a command that no longer exists, the explorer adds a
`DOC MISMATCH:` line to its output: the file, what it says, and what the code shows. Do not fix it and do
not leave it out. Ignite lists each one as a `🔍 **Found**` beat in the init PR's body (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`, the PR body step), and keeps them in `.sparkle/roadmap/doc-drift.md` (`§ Doc mismatches become one tracked item`), so they outlive the PR.

**The code-facts explorer**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore code facts"`
~~~
Prompt: "Read this codebase and report the facts it holds. Use only the code, the manifests and
the CI files; leave prose docs to someone else. Return one labelled block per item below, each
ready to paste into a file as it stands, and for each block a SOURCES line naming the tracked
files it came from (comma-separated paths, no line numbers). A line that says what a file
holds or sets needs that file in its block's SOURCES, because you read it. When a claim would
cover files you did not read (each test project's runner settings, when you opened only some),
state it for the ones you read, or leave it out; never extend it to the rest.

1. COMMANDS. The project's commands as Markdown, in exactly this shape, one subsection
   per command you found, in this order: Install, Test, Full Suite, Build, Lint, Type Check,
   Coverage, Evals, Latency, Run.
     ### <Name>
     ```bash
     <one command per line>
     ```
   Test takes the file list as a placeholder, then a line `One test: <command for one test>`.
   Coverage takes a `Report: <path of the report>` line under its block. Evals and Latency take
   exactly one command line and only when the project already declares one. When you checked
   and the project has none (no linter configured, no build step), write `None: <reason, naming
   what you checked>` instead of a block. Leave out a command you did not look for. Never invent
   a command: take each from package.json scripts, a Makefile, pyproject.toml, *.sln, CI
   workflow files or a test config, and say which. Write each command as it runs: no
   `<placeholder>` outside Test's file list. A command that needs a credential (a password, a
   token, a connection string holding one) names where it lives, an environment variable or the
   file, and never copies its value, even from a comment. In a mono-repo, also the workspace-aware
   commands (nx run, turbo run, pnpm -r, dotnet build of the solution).
2. LAYOUT. A Markdown table `| Path | Role | New files | Tests |` with one row per meaningful
   source directory. 'New files' is the DOMINANT extension there: run `git ls-files <dir>` and
   take the most common extension; a legacy exception goes in 'Role'. 'Tests' is where its
   tests go (co-located, or tests/, __tests__/ and the naming pattern). In a mono-repo, one row
   per app, service or shared package. Say whether .js/.jsx are permitted for new files when
   the source language is typed, and whether type-checking runs in CI.
3. TESTING. One line each, only for what you found: framework and assertion style, file naming,
   grouping (by behavior or by function), how mocks and fixtures are shared, scope (unit,
   integration, end-to-end first), the E2E framework if any, what the project deliberately
   does not test, and a `Mutation config: <path>` line when a mutation tool's config file exists.
4. STACK. One line each: language and version, framework and version, database or storage,
   build tool, infrastructure tool.
5. EXTERNAL. One line each: an outside system the code calls or serves (an API, a queue, a
   database server, an auth provider), with the file that shows it. Nothing else.
6. SURFACES. One line each, with the file that shows it, for: a rendered UI, an API it serves,
   a model or agent call, a data store it owns. This block is not pasted anywhere; it goes to
   the quality step.

Mono-repo context, when the main session found one: <type, workspace tool, apps, shared packages>.
Say nothing about purpose, principles, personas or architecture."
~~~

**The doc-digests explorer**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore doc digests"`
~~~
Prompt: "Digest this project's own docs for six questions: purpose, personas, principles,
architecture, testing and external-systems. The list of docs is below; read only those and
what they link to inside the repository. Never digest code.

For each question, return one block:
  QUESTION: <id>
  DOCS: <the one to three docs you chose, comma-separated paths, and one line saying why>
  <at most 15 lines, each a short statement taken only from those docs, each ending with the
   heading it came from in parentheses, for example (Principles > Layers). No line numbers.>
or, when no doc answers it:
  QUESTION: <id>
  NOT FOUND — looked in <the paths you read>

Rules. Keep the doc's own meaning: do not add, merge or soften. A question answered by a
source other than a doc (a code comment, a commit) is NOT FOUND. For personas, a doc must
name the roles; do not infer them from code.

Then a block QUALITY: any quality target a doc states (a response-time budget, an uptime
target, a WCAG level, a privacy rule), one line each with the doc it came from. This block is
not pasted anywhere; it goes to the quality step.

Docs found by the probe:
<paste the DOCS === lines>"
~~~

If the human named a document at the init report (`§ Show the init report, then ask about the gaps`, "Change one" or "Point me at it"), dispatch
the doc-digests explorer again for that question alone, with that path as the only doc.

**The main session pastes what the explorers returned, without rewording it.** The only edits it makes
are the ones the profile's format needs: a section heading, the marker line (the doc-digests explorer's `DOCS:` paths fill it
and the `## Sources` row), and the code-facts explorer's blocks placed under the profile's headings. The doc-digests explorer's `QUESTION:` and
`DOCS:` lines and the code-facts explorer's `SOURCES` lines are not pasted. Where the code-facts and doc-digests explorers both answer `testing` or `external-systems`, the code-facts explorer's
(read from the code) is used and the doc-digests explorer's is dropped; the doc-digests explorer's is used only when the code-facts explorer returned nothing for it. A
disagreement between them is a `DOC MISMATCH:`.

#### Show the init report, then ask about the gaps

Sort the six doc questions and the code-facts explorer's answers into what was found and what was not, and show this before
asking anything:

```
Sparkle profile - found
  purpose        README.md, docs/VISION.md          point + digest
  principles     docs/PRINCIPLES.md, CLAUDE.md      point + digest
  architecture   docs/ARCHITECTURE.md               point + digest
  layout, testing, stack, commands                  read from the code (pyproject.toml, tests/, validate.yml)
Not found - looked in README*, docs/ (2 levels), CONTRIBUTING*, ARCHITECTURE*, ADR folders, AGENTS.md, CLAUDE.md
  personas, external systems
Doc mismatches: 15 (they go in the PR as Found beats, and into .sparkle/roadmap/doc-drift.md)
```

Then ask once, as one batched block: use `AskUserQuestion` with several questions in one call, and
when the questions do not fit one call, send the next call straight after. A question asked with that
dialog stays inside this turn (`context/model-selection-strategy.md`).

1. **Use these sources?** `Yes`, or `Change one` (the human names the question and a path in the
   repository; run the doc-digests explorer for that question only).
2. **For each gap** (a question the doc-digests explorer or the code-facts explorer returned nothing for), three options:
   - `Point me at it`: a path inside the repository. Run the doc-digests explorer for that question on that path; the row
     becomes `derived`.
   - `Give it now`: the human types it. The row becomes `owner`, and the section holds what they
     typed, at most 15 lines, with the marker line `> Owner-given <YYYY-MM-DD> — ...`. Material
     outside the repository (a wiki, a slide deck) goes in this way: an agent cannot read it later,
     so a pointer to it would be dead.
   - `It does not exist`: the row becomes `none` and the section is left out.

   `Point me at it` and `Give it now` each need a path or some text: ask for those in one plain
   message after the batch. A skipped question, or any other answer, leaves the gap open.

**Nobody to ask** (a non-interactive run): accept the sources as found, leave every not-found question
a gap, and say in the summary that the gap prompt was skipped and where the gaps are tracked
(`§ Gaps become one tracked item`).

#### Gaps become one tracked item

Every question still open is a `gap` row in the profile's `## Sources`, with
`.sparkle/roadmap/profile-gaps.md` as its Source. Write that file, in the shape
`context/close/structural-observations.md` uses for a promoted item: no `tasks:` graph, because
Scout splits an item only when a human schedules it.

```markdown
---
version: next
status: proposed
priority: low
created: <today>
---

# Fill in the project profile

## Why it matters
- `<question id>` — <what goes without it, named by who reads it>
```

One bullet per open question, naming the readers that go without. `/sparkle:roadmap view` already
shows a `proposed` item as unassessed.

| Question | Read by |
|---|---|
| `purpose` | the spec writer and the design and research agents |
| `personas` | the spec writer, journey design and `/sparkle:verify`'s browser setup |
| `principles` | the build agents' rules block and the standards check |
| `architecture` | the spec writer, design, research and Scout |
| `layout` | the TDD agent (where a new file goes) and the spec's test plan |
| `testing` | the build agents' rules block and the adversarial verifier |
| `stack` | research and the C4 agents |
| `external-systems` | the spec writer and the C4 agents |
| `commands` | build's verifier, `/sparkle:verify` and the generated CI |

The item closes when a re-run of ignite answers its last bullet (it then removes the file with
`git rm`), or when a human writes a line `dismissed: <reason>` under a bullet: the next ignite turns
a dismissed bullet into a `none` row and drops the bullet. `scripts/profile-check.sh` (its `gaps` check) keeps the
file and the `gap` rows in step.

#### Doc mismatches become one tracked item

The `DOC MISMATCH:` lines of the explorers would end with the init PR, so they are kept in one more item, `.sparkle/roadmap/doc-drift.md`.
It is written only when there is at least one mismatch, in the same shape as the gaps item (`§ Gaps become one tracked item`):
`status: proposed`, no `tasks:` graph. It is a note for a human, and no profile row depends on it.

```markdown
---
version: next
status: proposed
priority: low
created: <today>
---

# Fix where the docs disagree with the code

## Why it matters
- `<doc path>` § <section> — says <what the doc says>; the code shows <what the code shows>
```

One bullet per mismatch: the doc and the section it is in, what it says, and what the code shows
(the explorer's own words). Ignite edits none of those documents. A human closes a bullet by writing a
line `dismissed: <reason>` under it. On a re-run, a bullet whose mismatch is no longer reported goes,
a dismissed bullet whose mismatch is still reported stays and is not added again, and the file goes
(`git rm`) when no bullet is left. `/sparkle:roadmap view` already shows a `proposed` item as unassessed.

#### Write `.sparkle/profile.md`

Copy `${CLAUDE_PLUGIN_ROOT}/templates/profile-template.md` as the shape (Read and Write tools, not
`cp`: the plugin root is an env-var path, which would trigger a permission prompt as a bash command),
and write only the sections whose question ended `value`, `derived` or `owner`. A `gap` or `none`
question has a row in `## Sources` and no section. Never write a placeholder, `To be determined` or
`N/A`.

**`CLAUDE.md` first, when it is a source.** The init commit holds `CLAUDE.md` with the Sparkle block
in it (`context/ignite/ignite-flow.md § CLAUDE.md Setup`), so a blob id taken before
the block is in is stale on the first commit. When `CLAUDE.md` is among any row's Source paths,
apply the block now (`context/ignite/ignite-flow.md § Apply the Sparkle block`), before any Checked
cell is written, and take `CLAUDE.md`'s blob from
`git hash-object CLAUDE.md` (its first 12 hex digits), not from the probe's `DOCS ===` line, which
was read before the block. The step does not change the file a second time when it runs again later in
the flow. Until the commit, `scripts/profile-check.sh` reads `HEAD` and prints a `STALE` line for
`CLAUDE.md` whose Checked blob is the one `git hash-object` gave: expected, not a moved source.

| Question | Section text | State and Sources row |
|---|---|---|
| purpose, principles, architecture | the doc-digests explorer's block, under the template's `> Derived from <paths> — ...` line | `derived`; Source the doc paths; Checked one `blob <12 hex>` per path, in the same order |
| personas | the human's text | `owner`; Checked the date |
| layout | the code-facts explorer's table | `value`; Source `git ls-files`; Checked the date |
| testing, stack | the code-facts explorer's lines | `value`; Source the code-facts explorer's SOURCES paths; Checked their blobs |
| external-systems | the code-facts explorer's lines, else the doc-digests explorer's | `value` (the code-facts explorer) or `derived` (the doc-digests explorer), sourced the same way |
| commands | the code-facts explorer's COMMANDS block | `value`; Source the code-facts explorer's SOURCES paths; Checked their blobs |
| known-failures | none yet | `none`; `context/ignite/ignite-flow.md § Known Failures (Greenfield + Brownfield)` sets the row and the section |

Blob ids for a path the probe listed come from its `DOCS ===` line (`CLAUDE.md` excepted, above). For any other path, take the
first 12 hex digits of `git rev-parse HEAD:<path>`. A source must be a tracked file.

Then:

1. Write the gaps file before the profile, because the profile check's `gaps` check reads it, and the doc-drift file with it.
2. Run the check on the draft before showing anything:
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh
   ```
   Exit 1: fix each `FAIL` line, from the explorer's block or the format, and run it again. A
   `STALE` line on a fresh draft means a source moved while ignite ran: refresh that Checked cell
   (the `CLAUDE.md` line above excepted).
   Never go on with a profile that fails.
3. The profile, the gaps file and the doc-drift file join the init commit (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`), and the
   PR body says what to check (that step).

Hold the code-facts explorer's SURFACES block and the doc-digests explorer's QUALITY block for `context/ignite/quality-topology.md`, which
proposes `.sparkle/quality.md` from them. They go in no file but that one.
