# Licence compliance — dependency files and SBOM tools

**Read by** `scripts/licence-scan.sh` (through `scripts/lib/licence.sh`), `quality-topology-check.sh`
(its `allow-list` check), `build-verifier-agent` (the verifier's SBOM check) and `context/ignite/quality-topology.md`. It owns
the one table that says which files declare a project's dependencies, which ecosystem each belongs to,
and which tool builds that ecosystem's CycloneDX SBOM. Nothing else in Sparkle builds an SBOM.

### Pick the Ecosystem and SBOM Tool

Each ecosystem the repo holds maps to its own SBOM tool (whatever standard tool that ecosystem has):

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

| Manifest | Lockfiles | Ecosystem | Tool | Run |
|---|---|---|---|---|
| `package.json` | `package-lock.json` / `npm-shrinkwrap.json` / `yarn.lock` / `pnpm-lock.yaml` | Node (`node`) | `npm sbom` (npm ≥9, no install) — else `@cyclonedx/cyclonedx-npm` | `npm sbom --sbom-format cyclonedx --sbom-type application` |
| `pyproject.toml` / `requirements.txt` / `setup.py` | `poetry.lock` / `uv.lock` / `pdm.lock` | Python (`python`) | `cyclonedx-py` (`cyclonedx-bom` package) | `cyclonedx-py <mode matching the manifest found> -o sbom.cdx.json` |
| `go.mod` | `go.sum` | Go (`go`) | `cyclonedx-gomod` | `cyclonedx-gomod mod -json -output sbom.cdx.json` |
| `Cargo.toml` | `Cargo.lock` | Rust (`rust`) | `cargo-cyclonedx` | `cargo cyclonedx --format json`, then rename the emitted `<pkg>.cdx.json` |
| `pom.xml` | — | Java/Maven (`maven`) | `cyclonedx-maven-plugin` (Maven resolves it on the fly, no install step) | `mvn org.cyclonedx:cyclonedx-maven-plugin:makeAggregateBom`, then copy `target/bom.json` |
| `build.gradle` | `gradle.lockfile` | Java/Gradle (`gradle`) | `cyclonedx-gradle-plugin` | **Needs a one-time plugin declaration in `build.gradle` Sparkle will not make on its own** (an outward-facing build-file edit) — the verifier prints the plugin snippet and the doc link, and that ecosystem is not covered |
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
name; clear it with `except <member> — <reason>` (`docs/quality-programme-design.md § Bun is read`).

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
or lockfiles with no manifest anywhere (`docs/quality-programme-design.md § Every ecosystem in the repo is read`).

**npm workspaces.** A workspace root and each member folder get an SBOM each. npm's docs do not
say whether `npm sbom` at a workspace root lists its members' packages: the [`npm sbom`
page](https://docs.npmjs.com/cli/v11/commands/npm-sbom) says only that it lists "the
dependencies for the current project", and documents the `workspace` and `workspaces` configs.
Nothing here relies on either answer: a package that two SBOMs of one ecosystem both list is
counted once. Run in a member's folder, npm treats that member as the workspace in scope: "if
your current directory is in a workspace, the `workspace` configuration is implicitly set, and
`prefix` is set to the root workspace" ([npm workspaces
docs](https://docs.npmjs.com/cli/v11/using-npm/workspaces)).

**How the table is read.** `build-verifier-agent` builds licence-compliance's
SBOMs with the same Tool and Run columns, one per `build:` line `licence-scan.sh --needs-sbom`
prints, and `scripts/licence-scan.sh` reads the first four columns (through
`scripts/lib/licence.sh`): a change to any file named in the first two is a dependency change,
the first backticked word of the Ecosystem column is the ecosystem's id, and `not covered:` in
the Tool column is why that ecosystem cannot be read. Keep the backticks and the
`| Manifest | Lockfiles | Ecosystem | Tool |` header; the script refuses a table it cannot read
(`docs/quality-programme-design.md § Licence compliance, read from the SBOM` and `docs/quality-programme-design.md § A change is judged by the base's quality rules`).

**List the SBOMs** with `bash ${CLAUDE_PLUGIN_ROOT}/scripts/licence-scan.sh --sources .` from
the repo root. Every `build:` line is built; there is no primary to pick. Keep each
`cannot build:` line for the verifier's `sbom:` report.

