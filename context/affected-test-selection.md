# Affected-Test Selection (inner-loop convention)

In the build inner loop, run ONLY the tests a change impacts — do not re-run the
full suite on every iteration. Basis: P0-1 in `docs/performance-optimization-2.0.md`
([T1] arXiv:2509.10279 — 15% of tests catch >95% of failures, 5.9× test / 5.6× CI;
[T2] pytest-testmon).

## Detect the stack, pick the selector

| Stack | Affected-only command |
|-------|------------------------|
| Python (pytest) | `pytest --testmon` (pytest-testmon) |
| Jest | `jest --onlyChanged` (or `--findRelatedTests <files>`) |
| Vitest | `vitest related <files>` / `--changed` |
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
- **Phase boundary (before Step 7 passes / before `/sparkle:archive`):** run the
  FULL suite once to catch what selection missed.

Report which mode ran in the batch agent's return. It is per-step state inside `make.build`, so it is held in working context, not written to the task file.