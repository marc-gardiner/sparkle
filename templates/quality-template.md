# Quality

Which quality dimensions this project holds itself to, and against what standard. One entry per
dimension the project has a view on. The dimensions themselves (53 of them, what each asks, what
checks it, and its default) are Sparkle's registry, `context/quality-registry.yaml` in the
plugin; this file only records where the project differs from it.

**A dimension this file does not list keeps the registry's default.** With no entries, or no
file at all, a project gets what Sparkle's build already checks. Fourteen dimensions are
enforced: `functional-correctness`, `regression-safety`, `observability`, `code-security`,
`api-security` and `llm-security` (each only when the change has that surface),
`test-effectiveness`, `process-integrity`, and the standards agent's
`functional-completeness`, `resource-use`, `fault-tolerance`, `operability`, `structure-drift`
and `documentation-accuracy`. Three are advised (reported, never blocking):
`readability-complexity`, `code-smells` and `naming-glossary`. Every other dimension is `off`.

| Mode | What it means |
|---|---|
| `enforce` | Checked, and a failure blocks. Needs a dimension that has a checker |
| `advise` | Checked and reported. Never blocks |
| `off` | Not checked. Shown as not covered |
| `n/a — <reason>` | Does not apply to this project. The reason is required, and the reviewer sees it |

Each entry may also set `standard` (a named standard with its version pinned, or
`none — <reason>`), `threshold` (in the registry's unit, replacing its default) and `cadence`.
Check this file with `bash scripts/quality-topology-check.sh .sparkle/quality.md` (from the
plugin root); `/sparkle:ignite` runs it before it writes the file, and `/sparkle:doctor` reports it.

## Topology

```yaml
dimensions:
  # Add an entry per dimension, two spaces in, as in the examples below. Quote a value that
  # holds a colon or a dash.
  #
  #  - id: accessibility
  #    mode: enforce
  #    standard: "WCAG 2.2 AA (W3C Recommendation, 12 December 2024)"
  #
  #  - id: availability-slo
  #    mode: off
  #    threshold: "0.999"
  #
  #  - id: llm-security
  #    mode: "n/a — the product makes no model calls"
  #
  #  - id: licence-compliance
  #    mode: enforce
  #    standard: "allow-list: MIT, Apache-2.0; except left-pad@1.3.0 — vendored, MIT text in the repo"
```

## Notes

<!--
  Free text, one `### <dimension-id>` heading each. Not machine-read. /sparkle:ignite copies any
  Non-Functional Requirements group a project filled in under product.md here, word for word,
  so nothing written there is lost. The Spec Writer reads it as background.
-->
