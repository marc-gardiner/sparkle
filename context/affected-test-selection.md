# Affected-Test Selection (inner-loop convention)

In the build inner loop, run ONLY the tests a change impacts — do not re-run the
full suite on every iteration. Basis: arXiv:2509.10279 — 15% of tests catch >95%
of failures, 5.9× test / 5.6× CI; pytest-testmon.

## Detect the stack, pick the selector

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

| Stack | Affected-only command |
|-------|------------------------|
| Python (pytest) | `pytest --testmon` (pytest-testmon) |
| Jest | `jest --onlyChanged` (or `--findRelatedTests <files>`) |
| Vitest (Vue 3 and Vite projects too) | `vitest related <files> --run` — only the tests that cover those source files; or `--changed`, the tests the changed files affect. Pass `--run` either way: Vitest watches by default ([docs](https://vitest.dev/guide/cli)) |
| Bun (`bun test`) | `bun test ./<path>...` with the changed test files and the test files named after the changed source files. Start each path with `./`, or Bun reads it as a name filter. Bun documents no changed-files selector, so this is by path only ([docs](https://bun.com/docs/test)) |
| .NET (`dotnet test`) | `dotnet test <test project>.csproj` for each test project that references a changed project ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-test-vstest)), narrowed with `--filter FullyQualifiedName~<Namespace.Class>` to the changed classes' test classes (xUnit, NUnit and MSTest; [docs](https://learn.microsoft.com/en-us/dotnet/core/testing/selective-unit-tests)). .NET has no changed-files selector, so this is by project and name. A filter that matches no test still exits 0, so check the run reports more than zero tests |
| Playwright (E2E) | `npx playwright test --only-changed` — the test files with uncommitted changes, or changed since the ref you pass; git only ([docs](https://playwright.dev/docs/test-cli)) |
| Bazel | `bazel test` with target selection from changed files |
| Gradle | Gradle test task with `--tests` for impacted classes |
| Go | `go test` on impacted packages (dirs of changed files) |
| Other | fall back to the project's documented test command |

If the stack is unknown or no selector is available, fall back to the full suite
and log `note: affected-test selection unavailable, running full suite`.

## Safety net (REQUIRED)

Affected-test selection is a fast-path optimizer, NOT a correctness guarantee
(known false-negative edge cases). Therefore:

- **Inner loop (per fix iteration):** affected tests only.
- **Phase boundary (before the verifier passes / before `/sparkle:close`):** run the
  FULL suite once to catch what selection missed.

Report which mode ran; in the build that is the `suite:` the verifier reports (its test run). It is per-step state inside one phase's build, so it is held in working context, not written to the task file.

**No hook runs tests.** A test run after each edit would show the TDD agent failing tests while it is meant to see them fail (RED), and would fire in every subagent; a hook only records the runs that happen, for `scripts/commit-guard.sh`'s `tests-proven` check; you need not read it.
