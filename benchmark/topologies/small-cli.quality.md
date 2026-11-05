# Quality

The quality topology for the Hello World fixture read as what it is: a small command-line tool,
one Python file and its tests, no network surface and no model calls. `benchmark/harness.py`
copies this file into the staged fixture as `.sparkle/quality.md` when a run's config sets
`quality_topology` to it (`benchmark/README.md`). The default fixture run has no `quality.md`
and gets the registry's defaults.

Every entry carries its reason in the comment above it. Dimensions not listed keep the
registry's default (`context/quality-registry.yaml`).

## Topology

```yaml
dimensions:
  # Raised from advise: a one-file tool is only worth keeping if it stays easy to read.
  - id: readability-complexity
    mode: enforce

  # Raised from off: it has a checker, and a CLI's flag parsing is where edge cases hide.
  - id: technique-breadth
    mode: advise

  # Lowered from enforce: a CLI prints to stdout; there are no service logs, metrics or traces.
  - id: observability
    mode: advise

  # Lowered from enforce: there is no API to document, only the README's usage lines.
  - id: documentation-accuracy
    mode: advise

  # Does not apply: the tool has no HTTP or GraphQL surface.
  - id: api-security
    mode: "n/a — a command-line tool with no HTTP or GraphQL surface"

  # Does not apply: the tool makes no model calls.
  - id: llm-security
    mode: "n/a — the tool makes no model calls"

  # Named off, so the trust package says so: it runs wherever Python 3 runs, and no platform
  # matrix is kept. Nothing checks it yet.
  - id: platform-support
    mode: off
```
