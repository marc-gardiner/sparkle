# Brownfield Detection & Sparkle Bootstrap

**Purpose**: Detect if this is an existing codebase ("brownfield") vs a new/starter project ("greenfield"), and if brownfield, launch explorer subagents to properly populate Sparkle's files.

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

**Record in `.sparkle/product.md`:**

```markdown
## Repository Structure
- **Type**: Mono-repo / Poly-repo
- **Workspace Tool**: [Nx/Turborepo/Lerna/pnpm/Rush/Cargo/Go/Custom/None]
- **Workspace Root**: [path or N/A]
- **Apps/Services**: [list of app directories if mono-repo]
- **Shared Packages**: [list of shared package directories if mono-repo]
```

#### Classification Criteria

**GREENFIELD** (simple starter repo) - skip to `context/ignite/ignite-flow.md § Create Minimal Sparkle Setup (Greenfield) + v2 Directory Structure (Both Paths)`:
- Less than 10 source files, OR
- Less than 5 git commits, OR
- Only contains boilerplate/scaffold files (README, single config, etc.)

**BROWNFIELD** (meaningful existing codebase) - proceed to `§ Launch Explorer Subagents (Brownfield Only)`:
- 10+ source files, AND
- Multiple directories with source code, AND
- Evidence of established patterns (tests, configs, multiple modules)

#### Launch Explorer Subagents (Brownfield Only)

If brownfield detected, launch **parallel explorer subagents** to discover the codebase. Use the Task tool with the `Explore` agent type. Each agent below names its own `model` and `effort`: an `Explore` dispatch that names none runs on the session's model (Opus, in the run that showed it). The first two letters of its description say what it runs at (`SM` is sonnet, medium). The Agent tool takes both per call ([Sub-agents](https://code.claude.com/docs/en/sub-agents#choose-an-effort-level)).

**Every agent below also reports mismatches.** If a document already in the project (README, the project's `CLAUDE.md`, `docs/`, a CONTRIBUTING file) says something the code disagrees with, such as a wrong count ("all 94 fixtures must pass" when there are 133) or a command that no longer exists, the agent adds a `DOC MISMATCH:` line to its output: the file, what it says, and what the code shows. Do not fix it and do not leave it out. Ignite lists each one as a `🔍 **Found**` beat in the init PR's body (`ignite-flow.md`, the PR step).

**Launch these agents IN PARALLEL:**

**Agent 1: Tech Stack Discovery**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore tech stack"`
```
Prompt: "Analyze this codebase to identify the complete technology stack. Find:
1. Primary programming language(s) and versions
2. Frameworks (web, API, testing, etc.)
3. Key dependencies/libraries and their purposes
4. Build tools and package managers
5. Database/storage technologies
6. Infrastructure tools (Docker, K8s, etc.)
7. CI/CD configuration

Look at: package.json, bun.lock, *.sln / *.slnx, *.csproj, Directory.Packages.props, global.json,
pyproject.toml, requirements.txt, Cargo.toml, go.mod, config files,
Dockerfiles, CI configs (.github/workflows, .gitlab-ci.yml, etc.)

Output a structured summary suitable for .sparkle/technology.md"
```

**Agent 2: Project Structure & Architecture**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore structure and architecture"`
```
Prompt: "Analyze the project structure and architecture patterns. Discover:
1. Directory structure and organization pattern (feature-based, layer-based, etc.)
2. Entry points (main files, index files, app bootstrap)
3. Core modules/components and their responsibilities
4. API structure (routes, controllers, handlers)
5. Data layer (models, repositories, schemas)
6. Shared utilities and helpers
6b. Code Organization Patterns - Document SOURCE-file conventions so new files
   never need a build-time guess:
   a. Primary source language and its default extensions (e.g., TypeScript → `.ts`
      for logic, `.tsx` for React components)
   b. Whether `.js`/`.jsx` are permitted for new files, and whether type-checking
      is enforced in CI (untyped files fail the gate)
   c. **Extension by directory/role** — for each meaningful source directory, the
      DOMINANT extension (compute it: `git ls-files <dir>` then take the modal
      extension; note any legacy deviations but record the dominant as binding).
      Pay special attention to non-component dirs (hooks, lib, utils, schemas).
   d. New-feature module shape (flat file vs module dir with service.ts/types.ts)
   Output these as a 'Code Organization Patterns' section with a directory→extension table.
7. Testing Patterns - Analyze existing tests to document:
   a. Test location: co-located with source vs separate directory (tests/, __tests__/)
   b. File mapping: one test file per module/component vs per source file vs feature-based
   c. Naming convention: *.test.ts, *.spec.ts, *Tests.cs, test_*.py, *_test.go, etc.
   d. Within-file grouping: by behavior/scenario vs by method/function
   e. Describe/context nesting depth: shallow (1 level) vs deep
   f. Setup sharing: shared fixtures, per-test setup, factory functions
   g. Framework and assertion style
   h. Mocking approach: jest.mock, dependency injection, test doubles, etc.
   i. Test scope emphasis: unit-heavy vs integration-heavy vs E2E-first
   j. Typical test-to-source ratio (count test files vs source files in a representative module)
   k. What is NOT tested: identify patterns the project deliberately skips
   Output these as a 'Testing Patterns' section with the subsections above filled in.
8. Guiding Principles - Identify foundational architectural constraints from:
   - README, CLAUDE.md, or other project docs mentioning compliance, standards, patterns
   - Existing code patterns that reveal architectural decisions (e.g., all traffic through a gateway,
     all data encrypted, specific naming conventions enforced by linters)
   - Common industry principles relevant to the project type
   Output these as a 'Guiding Principles' table with Principle name and Description.

Map the high-level architecture. Output two labelled blocks: one suitable for
.sparkle/standards.md (a Guiding Principles section, a Code Organization Patterns
section with the directory→extension table, and a Testing Patterns section) and one
suitable for .sparkle/architecture.md (component structure, system architecture,
and design/integration patterns)"
```

**Agent 3: Development Workflow Discovery** (if sufficient config files exist)
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore dev workflow"`
```
Prompt: "Discover the development workflow and conventions. Find:
1. Available npm/bun/dotnet/make/cargo scripts and commands
2. Testing commands and frameworks
3. Linting and formatting setup
4. Environment configuration approach
5. Local development setup requirements
6. Coding conventions (from config files)

Output development commands and setup suitable for .sparkle/technology.md"
```

**Agent 4: Mono-repo Workspace Discovery** (ONLY if mono-repo detected in `§ Repository Structure Detection (Mono-repo vs Poly-repo)`)
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore workspace"`
```
Prompt: "This is a mono-repo. Analyze the workspace structure in detail:
1. List all apps/services with their purposes (check apps/, services/, projects/)
2. List all shared packages/libraries (check packages/, libs/, modules/)
3. Map dependencies between packages (which apps use which shared packages)
4. Identify the workspace tool and its configuration (nx.json, turbo.json, etc.)
5. Document workspace-specific commands (nx run, turbo run, pnpm -r, etc.)
6. Find any workspace-level scripts or orchestration
7. Identify build order or dependency graph if defined
8. Check for shared configurations (tsconfig.base.json, shared eslint, etc.)

Output:
- Complete list of workspace members with descriptions
- Dependency graph between packages
- Workspace-aware commands for building, testing, and running
- Any shared configuration patterns

This output will be used to populate the Repository Structure section of product.md
and workspace-specific commands in technology.md"
```

**Agent 5: Product Brief Discovery**
Dispatch: `subagent_type: "Explore"`, `model: "sonnet"`, `effort: "medium"`, `description: "SM · Explore product brief"`
```
Prompt: "Analyze this codebase to understand the product from a business perspective.

First, read the template at ${CLAUDE_PLUGIN_ROOT}/templates/product-template.md to understand
the structure expected for the output.

Then discover:
1. Product Overview - Name, value proposition, product type, stage
2. Key Functionality - Core capabilities and features
3. Markets Serviced - Industries, verticals, geographic focus
4. Competitive Landscape - Competitors, differentiators (if discoverable)
5. Key Personas - Primary users, secondary users, administrators
   - Look at: user roles in code, permission systems, UI flows, documentation
6. User Flows - Primary flows, onboarding, key workflows
7. Success Metrics - Any KPIs or metrics tracked in code
8. Quality targets and surfaces (these go to .sparkle/quality.md, not product.md — report
   them in a separate QUALITY block at the end, one line each, with the file that shows it):
   - Surfaces: a rendered UI, an API it serves, a model or agent call, a data store it owns
   - Performance (response times, throughput, concurrency)
   - Scalability (user counts, data volumes, growth expectations)
   - Security (authentication, authorization, compliance requirements)
   - Availability (uptime targets, DR, RTO/RPO)
   - Data & Privacy (residency, retention, PII handling)
   - Accessibility (WCAG compliance, a11y patterns)
   - Internationalization (languages, localization)
9. Integration Points - External systems, APIs consumed/provided
10. Constraints & Assumptions - Technical/business constraints
11. Risks - Any documented risks

Look at: README files, documentation, marketing copy, user-facing strings,
configuration options, test scenarios, API documentation, error messages,
permission/role systems, compliance-related code, performance tests,
monitoring/alerting configs, i18n files, accessibility tests.

Output a structured summary following the product-template.md format."
```

#### Synthesize Explorer Results

After all explorer agents complete:

1. **Create `.sparkle/product.md`**: copy the template from
   `${CLAUDE_PLUGIN_ROOT}/templates/product-template.md`, then populate it with Agent 5's
   discovery — project name and description, core purpose and goals, key stakeholders (if
   discoverable), high-level scope — plus the **Repository Structure section** (from
   `§ Repository Structure Detection (Mono-repo vs Poly-repo)`). Mark any section Agent 5
   could not determine as `[To be determined]`. Agent 5's QUALITY block does not go here:
   hold it for `context/ignite/quality-topology.md`, which proposes `.sparkle/quality.md` from it.

2. **Create `.sparkle/technology.md`** with:
   - Technology stack summary
   - External services and API/communication details
   - Development commands (lint, type-check, build)
   - Environment setup
   - **Workspace Commands section** (if mono-repo)

3. **Create `.sparkle/standards.md`** with:
   - **Guiding Principles** section at the top (from Agent 2 discovery)
   - **Code Organization Patterns** section (from Agent 2 discovery — source language, default extensions, the directory→extension table, and new-module shape)
   - **Testing Patterns** section (from Agent 2 discovery — test organization, grouping, framework, scope preferences)
   - **Test Execution Strategy** section — the test commands, running strategy, discovery, isolation, and test env vars

3b. **Create `.sparkle/architecture.md`** with:
   - **Component Structure** — per-component path, language, source extensions, test directory and framework
   - Architecture overview and directory structure explanation
   - Key design and integration patterns, component relationships
   - **Mono-repo Architecture section** (if applicable)
