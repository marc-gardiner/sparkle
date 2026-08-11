# Development Tool Permission Discovery

**Purpose**: After tech stack discovery, automatically add permission patterns for detected development tools to `.claude/settings.local.json`. This prevents sub-agents from stalling on permission prompts when running routine test, lint, build, and type-check commands.

## Ecosystem Detection → Permission Mapping

For each detected ecosystem/tool, add ALL matching permission patterns. Multiple ecosystems may apply (e.g., a project using both Node and Python).

### Node.js / JavaScript / TypeScript

**Detected when**: `package.json` exists

```json
[
  "Bash(npx *)",
  "Bash(npm test *)",
  "Bash(npm run *)",
  "Bash(npm install *)",
  "Bash(npm ci *)",
  "Bash(npm exec *)",
  "Bash(npm ls *)",
  "Bash(npm outdated *)",
  "Bash(npm info *)",
  "Bash(npm pack *)",
  "Bash(node *)",
  "Bash(node -e *)",
  "Bash(node --check *)"
]
```

**If `pnpm-lock.yaml` or `pnpm-workspace.yaml` exists**, also add:
```json
[
  "Bash(pnpm *)",
  "Bash(pnpm run *)",
  "Bash(pnpm test *)",
  "Bash(pnpm exec *)",
  "Bash(pnpm install *)",
  "Bash(pnpm -r *)",
  "Bash(pnpm --filter *)"
]
```

**If `yarn.lock` exists**, also add:
```json
[
  "Bash(yarn *)",
  "Bash(yarn run *)",
  "Bash(yarn test *)",
  "Bash(yarn exec *)",
  "Bash(yarn install *)",
  "Bash(yarn workspace *)",
  "Bash(yarn workspaces *)"
]
```

**If `bun.lockb` or `bunfig.toml` exists**, also add:
```json
[
  "Bash(bun *)",
  "Bash(bun run *)",
  "Bash(bun test *)",
  "Bash(bun install *)",
  "Bash(bunx *)"
]
```

### Python

**Detected when**: `pyproject.toml`, `requirements.txt`, `setup.py`, `Pipfile`, or `*.py` source files exist

```json
[
  "Bash(python *)",
  "Bash(python3 *)",
  "Bash(python -m *)",
  "Bash(python3 -m *)",
  "Bash(pytest *)",
  "Bash(pip install *)",
  "Bash(pip list *)",
  "Bash(pip show *)",
  "Bash(uv *)",
  "Bash(ruff *)",
  "Bash(mypy *)",
  "Bash(black *)",
  "Bash(isort *)",
  "Bash(pylint *)",
  "Bash(flake8 *)"
]
```

**If `poetry.lock` exists**, also add:
```json
[
  "Bash(poetry *)",
  "Bash(poetry run *)"
]
```

**If `Pipfile` exists**, also add:
```json
[
  "Bash(pipenv *)",
  "Bash(pipenv run *)"
]
```

### Go

**Detected when**: `go.mod` exists

```json
[
  "Bash(go test *)",
  "Bash(go build *)",
  "Bash(go run *)",
  "Bash(go vet *)",
  "Bash(go fmt *)",
  "Bash(go mod *)",
  "Bash(go generate *)",
  "Bash(go install *)",
  "Bash(golangci-lint *)"
]
```

### Rust

**Detected when**: `Cargo.toml` exists

```json
[
  "Bash(cargo test *)",
  "Bash(cargo build *)",
  "Bash(cargo run *)",
  "Bash(cargo check *)",
  "Bash(cargo clippy *)",
  "Bash(cargo fmt *)",
  "Bash(cargo doc *)",
  "Bash(cargo bench *)"
]
```

### Java / Kotlin

**Detected when**: `pom.xml`, `build.gradle`, `build.gradle.kts`, or `settings.gradle` exist

**Maven** (`pom.xml`):
```json
[
  "Bash(mvn *)",
  "Bash(mvn test *)",
  "Bash(mvn compile *)",
  "Bash(mvn package *)",
  "Bash(./mvnw *)"
]
```

**Gradle** (`build.gradle`, `build.gradle.kts`):
```json
[
  "Bash(gradle *)",
  "Bash(./gradlew *)",
  "Bash(gradle test *)",
  "Bash(gradle build *)"
]
```

### Ruby

**Detected when**: `Gemfile` exists

```json
[
  "Bash(bundle *)",
  "Bash(bundle exec *)",
  "Bash(rake *)",
  "Bash(rspec *)",
  "Bash(rails *)",
  "Bash(ruby *)"
]
```

### PHP

**Detected when**: `composer.json` exists

```json
[
  "Bash(composer *)",
  "Bash(php *)",
  "Bash(phpunit *)",
  "Bash(./vendor/bin/*)"
]
```

### Swift

**Detected when**: `Package.swift` exists

```json
[
  "Bash(swift test *)",
  "Bash(swift build *)",
  "Bash(swift run *)",
  "Bash(swift package *)"
]
```

### Build Tools (cross-ecosystem)

**If `Makefile` exists**:
```json
[
  "Bash(make *)",
  "Bash(make)"
]
```

**If `Dockerfile` or `docker-compose.yml` exists**:
```json
[
  "Bash(docker build *)",
  "Bash(docker run *)",
  "Bash(docker compose *)",
  "Bash(docker-compose *)"
]
```

**If `Taskfile.yml` exists**:
```json
[
  "Bash(task *)"
]
```

**If `justfile` exists**:
```json
[
  "Bash(just *)"
]
```

### Mono-repo Tools

**If `nx.json` exists**:
```json
[
  "Bash(npx nx *)",
  "Bash(nx *)"
]
```

**If `turbo.json` exists**:
```json
[
  "Bash(npx turbo *)",
  "Bash(turbo *)"
]
```

**If `lerna.json` exists**:
```json
[
  "Bash(npx lerna *)",
  "Bash(lerna *)"
]
```

### Infrastructure Tools

**If `*.tf` files exist**:
```json
[
  "Bash(terraform *)"
]
```

**If `pulumi.yaml` or `Pulumi.yaml` exists**:
```json
[
  "Bash(pulumi *)"
]
```

## Source File Edit Permissions

**Purpose**: Allow agents to edit source and test files without prompts. Detect the project's source directories and add Edit permissions.

**Detection logic:**

1. Read `memory-bank/architecture.md` Component Structure section for documented paths
2. Fall back to common directory detection:
   ```
   Check for: src/, lib/, app/, apps/, packages/, services/, modules/,
              tests/, test/, __tests__/, spec/, e2e/
   ```
3. For each detected source/test directory, add:
   ```json
   "Edit(src/**)",
   "Edit(tests/**)"
   ```
   (using the actual directory names found)

4. Also always add common config file patterns:
   ```json
   "Edit(*.config.*)",
   "Edit(*.json)",
   "Edit(*.yaml)",
   "Edit(*.yml)",
   "Edit(*.toml)"
   ```

## Pipe-Aware Permission Matching

**CRITICAL**: Claude Code may match permissions against individual pipe segments, not the full command string. A command like:
```
npm test --prefix /path 2>&1 | tee /log/file.log | tail -60
```
may be checked as three separate segments: `npm test ...`, `tee ...`, `tail ...`. **ALL segments must match a permission pattern** or the command will prompt.

The Sparkle workflow **mandates** piping through `tee` for output preservation (Tool Usage Rules). The base permissions in `permissions-setup.md` include `Bash(tee *)` and `Bash(tail *)` to cover this. If those are missing from an existing project's `settings.local.json`, add them.

Common pipe utilities that should be in base permissions (verify present):
- `Bash(tee *)` — mandatory for output logging
- `Bash(tail *)` — used for truncated output display
- `Bash(head *)` — used for truncated output display
- `Bash(sort *)` — used for output processing
- `Bash(wc *)` — used for counting

## `cd &&` Prefix Handling

**IMPORTANT**: Sub-agents frequently use `cd /path && command` to run commands from a specific directory (especially in worktrees). The `Bash(cd *)` pattern in the base permissions handles this, but **only if it's present**. Verify it exists in the base permissions — if not, add it.

## Application Logic

This is called during `/sparkle:init` Step 3.3 (Configure `.claude/settings.local.json`).

```
1. READ memory-bank/technology.md (already populated by this point)
2. For each ecosystem detection rule above:
   a. Check if the trigger file/pattern exists using Glob
   b. If yes: collect all permission patterns for that ecosystem
3. READ memory-bank/architecture.md Component Structure for source directories
4. Generate Edit() patterns for each source/test directory
5. MERGE collected patterns into the existing settings.local.json allow list
   - Do NOT duplicate patterns already present
   - Do NOT remove user-added patterns
6. DISPLAY summary of added permissions
```

**Display after applying:**
```
DEVELOPMENT TOOL PERMISSIONS CONFIGURED

Ecosystems detected:
  - Node.js (npm, npx)
  - TypeScript (tsc)
  - [etc.]

Permissions added: [N] new patterns
  - Test runners: npx jest, npm test, etc.
  - Build tools: npm run build, npx tsc, etc.
  - Linters: npm run lint, etc.
  - Source edits: Edit(src/**), Edit(tests/**), etc.

To add more: Edit .claude/settings.local.json → permissions.allow
```