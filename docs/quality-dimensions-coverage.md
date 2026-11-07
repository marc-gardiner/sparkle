# Software quality dimensions: where Sparkle stands

**Status**: Assessment plus design sketch, dated. Every count and rating below describes Sparkle 9.3.0. Since then, ROADMAP.md Phase 87 built most of "Target design" (Sparkle 18.7.0 to 19.3.0): a registry of 53 dimensions (`context/quality-registry.yaml`), a project's own `.sparkle/quality.md`, one lens per dimension for the standards agent, per-phase evidence lines, a generated CI workflow and the sparkle profile. `product.md`'s `Assessed` groups were removed in 18.9.0.
**Date**: 2026-09-30, against Sparkle 9.3.0 (`release/9.3.0`)
**Roadmap**: `ROADMAP.md` Phase 87 (a quality-dimension registry). Phase 64 (`docs/nfr-quality-dimensions-design.md`) becomes the registry's first five entries; Phase 63 supplies checkers.
**Rendered copy**: [`quality-dimensions-coverage.html`](quality-dimensions-coverage.html) has the same content with filters and coverage bars. This markdown file is the source of truth; if the two disagree, this one wins, and the HTML should be regenerated or corrected.

## Bottom line

Sparkle hard-checks **7 of 52** quality dimensions today. 22 are checked partially, 6 have a place to write the requirement that nothing reads, and 17 have nothing. The topology you want, where users choose which dimensions apply to their project, does not exist yet: the dimensions are fixed sections inside one agent, and the per-project declarations are not read by anything.

## How to read this

| Mark | Meaning |
|---|---|
| ● Enforced | checked by a gate or agent on every build |
| ◐ Partial | judgment-based, some cases only, or on demand |
| ○ Declared only | a place to write the requirement, but nothing reads it |
| ✕ Nothing | nothing found |

Family names follow [ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html) loosely; families 8 and 9 are additions the standard does not cover. **The ratings are my reading of the repo, not test results.** The last column says where the roadmap already plans to close the gap.

## Coverage at a glance

| Family | ● | ◐ | ○ | ✕ | Total |
|---|---|---|---|---|---|
| 1. Behaves correctly | 2 | 2 | 0 | 1 | 5 |
| 2. Performs and scales | 0 | 2 | 1 | 1 | 4 |
| 3. Stays up and can be run | 1 | 2 | 1 | 1 | 5 |
| 4. Protects people and data | 1 | 2 | 2 | 3 | 8 |
| 5. Usable by people | 0 | 4 | 1 | 1 | 6 |
| 6. Fits its surroundings | 0 | 2 | 1 | 1 | 4 |
| 7. Easy to change | 1 | 6 | 0 | 1 | 8 |
| 8. Quality of the evidence itself | 2 | 2 | 0 | 4 | 8 |
| 9. AI-specific | 0 | 0 | 0 | 4 | 4 |
| **All** | **7** | **22** | **6** | **17** | **52** |

16 of the 23 dimensions rated ○ or ✕ have no roadmap home at all.

## The map

### 1. Behaves correctly

*Does it do the right thing, and keep doing it?*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Functional correctness | ● | TDD red→green, Step 7 full suite, Step 8b mutation and edge tests | shipped |
| Functional completeness | ◐ | Acceptance criteria and a journey check. The whole-spec check (Story Complete) is opt-in | Phase 18b |
| Solves the real problem | ◐ | Brainstorm, research and design run before build. Nothing checks after ship | — |
| Regression safety | ● | Full suite plus affected tests. No characterization tests | Phase 63 |
| Data integrity and migrations | ✕ | No data-change or migration-safety check found | — |

### 2. Performs and scales

*Fast enough, small enough, cheap enough, big enough.*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Latency | ◐ | Standards agent looks for “obvious N+1” by reading code. Nothing is measured | Phase 64 |
| Resource use (CPU, memory, size, energy) | ◐ | “Memory leak risks”, judged by reading | — |
| Capacity and scalability | ○ | `product.md` has a Scalability group. No agent reads it | — |
| Cost efficiency of the built product | ✕ | Sparkle tracks its own token cost, not the project's | — |

### 3. Stays up and can be run

*Keeps working when things fail; people can operate it.*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Availability and SLOs | ○ | `product.md` group only | Phase 64 |
| Fault tolerance | ◐ | Error-handling review by reading. Fault injection unbuilt | Phase 63 |
| Recoverability (rollback, backup) | ✕ | Nothing for the built product | — |
| Observability | ● | Logs, trace and metrics checklist for service code | shipped |
| Operability (deploy, config, runbooks) | ◐ | 12-factor config check only | — |

### 4. Protects people and data

*Security, privacy, legal, safety.*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Code-level security | ● | Blocking checklist in the standards agent, plus `secrets-scan-guard`. Not pinned to OWASP ASVS | Phase 64 |
| API security | ◐ | REST and GraphQL checklists load for API diffs. OWASP API Top 10 not added | Phase 64 |
| LLM and agent security | ✕ | Only guards Sparkle's own rule files | Phase 64 |
| Supply chain (known vulnerabilities) | ◐ | Dependency audit per phase, advisory. The SBOM feeds the learner loop, not security | — |
| Licence compliance | ✕ | Nothing found | — |
| Privacy | ○ | Template group, plus a “no PII in logs” check | — |
| Regulatory compliance (GDPR, SOC2, HIPAA) | ○ | Named in a template line. Nothing checks it | — |
| Safety (harm to people) | ✕ | Nothing found | — |

### 5. Usable by people

*Can real people, including those with disabilities, get their job done?*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Accessibility | ◐ | axe-core inside `/sparkle:verify e2e`, on demand. No WCAG level declared, no criterion cited | Phase 64, 67 |
| Usability and error prevention | ◐ | Design agents, plus walker findings on confusing messages | — |
| UX consistency | ◐ | `ux-patterns.md` conformance, E2E only | — |
| Internationalization | ○ | Template group only | — |
| Responsive and device fit | ◐ | E2E `responsive` finding class | — |
| User satisfaction and outcomes | ✕ | Nothing found | — |

### 6. Fits its surroundings

*Works with other systems, platforms and versions.*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Interoperability and contracts | ◐ | API doc requirements. Contract testing missing | Phase 63 |
| API compatibility over time | ◐ | Breaking-change mentions in review | — |
| Browser and platform support | ○ | Template group. The E2E walker only runs in Chrome | — |
| Portability and installability | ✕ | Nothing found | — |

### 7. Easy to change

*Can the next person understand and modify it safely?*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Readability and complexity | ◐ | Guidelines judged by the agent (“>50 lines”). Since 19.8.0 the per-phase reading is `structure-scan.sh --per-file`: changed files the phase took over the line or import limit (`docs/quality-programme-design.md` § 33) | — |
| Structure and drift | ◐ | Architecture-compliance check, plus `structure-scan.sh` (advisory, no gate) | — |
| Code smells | ◐ | Dead code and magic numbers, “Major” not “Blocker” | — |
| Testability | ◐ | TDD forces it. Nothing measures it | — |
| Documentation accuracy | ◐ | Sparkle docs and C4 are verified. Since 19.23.0 the per-phase reading is `doc-accuracy.sh`: paths, links, anchors and package scripts in the project's README, CONTRIBUTING and `docs/` that the change leaves unresolved (`docs/quality-programme-design.md` § 44). Whether the prose still matches the code is judged only on API work | Phase 82, 91 |
| Tech debt and dependency freshness | ◐ | Upgrade recommendations | — |
| Naming and glossary consistency | ● | `glossary-lint.sh` | shipped |
| Team comprehension | ✕ | Learner Loop is design only | Phase 71 |

### 8. Quality of the evidence itself

*Are the tests and the process trustworthy?*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Test effectiveness (mutation) | ● | Five language ecosystems. Any other stack falls to `n/a` | Phase 63 |
| Diff coverage | ✕ | Nothing found | Phase 63 |
| Flake detection | ✕ | Nothing found | Phase 63 |
| Technique breadth (property, contract, fault injection, characterization) | ✕ | Nothing found | Phase 63 |
| Traceability, requirement to test | ◐ | AC IDs and taxonomy lint | Phase 18b |
| Review quality at the human gate | ◐ | Trust Package. Phase 77 open | Phase 77 |
| Delivery health (DORA) | ✕ | Nothing found | Phase 66 (adjacent) |
| Process integrity | ● | `commit-guard`, ledger, protected-branch hooks | shipped |

### 9. AI-specific

*Only when the project being built uses a model.*

| Dimension | Today | Evidence | Roadmap |
|---|---|---|---|
| Output accuracy and evals | ✕ | Phase 68 covers Sparkle's own agents only | — |
| Grounding and hallucination | ✕ | Phase 82 covers Sparkle's own agents only | — |
| Fairness and transparency | ✕ | Nothing found | — |
| Model cost and drift | ✕ | Nothing found | — |

## What stops this being the vision

1. **The dimensions are hard-wired, not chosen.** Most checks are numbered sections inside one 1,032-line agent (`build-standards-agent.md`). A user cannot switch a dimension on or off, and the agent cannot report which ones it skipped.
2. **Declarations are decoration.** `product.md` has `Assessed: yes/no` groups for performance, security, privacy, accessibility, i18n and platforms. Its own comment says no agent reads a group by name.
3. **A dimension has no common shape.** Each one is a checklist, a script, or an E2E finding class. There is no single record of dimension, standard, measured value, threshold, and verdict or reason skipped.
4. **The two planned phases cover only part of the map.** Phase 64 covers 5 dimensions (design record written, nothing built: no ASVS, WCAG, Apdex or OWASP text is in the code). Phase 63 covers test techniques. Together they leave out privacy, licensing, compatibility, i18n, data, maintainability metrics and AI quality.

## Target design (proposal)

```
Registry  ->  Topology  ->  Spec + plan  ->  Build checkers  ->  Evidence lines  ->  Human gate
```

- **Registry**: every dimension: question, checker, evidence type
- **Topology**: this project's choice: enforce / advise / off / n/a
- **Spec + plan**: enforced dimensions become acceptance criteria; lint checks each has a method
- **Build checkers**: Tier 0 scripts, agent lenses, human attestation
- **Evidence lines**: one per dimension per phase, in the Trust Ledger
- **Human gate**: Trust Package lists every dimension, skips included

**A registry entry** (illustrative):

```yaml
- id: accessibility
  family: usable-by-people
  asks: "Can people using assistive technology complete the journey?"
  applies_when: [surface.ui]
  evidence: agent-lens            # tier0 | agent-lens | human-attested
  checker: agents/e2e-walker-agent.md
  default_standard: "WCAG 2.2 AA"
  default_mode: off
```

**A project topology** (illustrative):

```yaml
# .sparkle/quality.md   (proposal, not built)
profile: service-with-ui
dimensions:
  functional-correctness: { mode: enforce }
  code-security:          { mode: enforce, standard: "OWASP ASVS L2" }
  accessibility:          { mode: enforce, standard: "WCAG 2.2 AA" }
  latency:                { mode: advise,  standard: "Apdex >= 0.85 @ T=300ms" }
  licence-compliance:     { mode: enforce, standard: "allow-list: MIT, Apache-2.0" }
  safety:                 { mode: n/a,     reason: "no physical-world effect" }
```

**Evidence lines a phase would emit** (illustrative):

```
accessibility | WCAG 2.2 AA | 2 serious (SC 1.4.3) | threshold: 0 serious | FAIL
licence-compliance | allow-list | 0 violations in 41 deps | threshold: 0 | PASS
safety | n/a | — | reason: no physical-world effect | NOT COVERED
```

**Default topology = today's behavior.** Out of the box, the enforced set is exactly the 7 dimensions marked ● above (observability only when the diff touches service code). Nothing changes for an existing project until it opts in to more.

## Steps to get there

1. **Define a dimension registry.** Same pattern as the workflow graph: YAML plus a validator. Each entry has an id, a family, the question it asks, an evidence type, a checker, and an `applies_when` rule based on the detected surface (UI, API, LLM, data store). Evidence types: **Tier 0 script** (deterministic pass or fail), **agent lens** (an agent judges by reading), **human-attested** (a named person signs off and Sparkle records it; the honest form of “inspects” for safety, regulation and satisfaction).
2. **Add a per-project topology.** A table in `sparkle-config.md` or a new `quality.md`. Each dimension is `enforce`, `advise`, `off`, or `n/a — reason`, with a target standard (the Phase 64 `Standard` field). `/sparkle:ignite` proposes defaults from the detected surface.
3. **Make declarations bite.** The spec writer turns each `enforce` dimension into acceptance criteria. Plan lint fails if an `enforce` dimension has no verification method. This generalizes the T-005 check.
4. **Record one evidence line per dimension per phase.** The Trust Ledger gets `dimension / checker / measured / threshold / verdict-or-skipped`. The Trust Package prints every dimension, so a skip shows up as a skip.
5. **Break the standards agent into lenses the registry loads.** Phase 56's deterministic context selection is the natural resolver. A dimension with no automated checker routes to human attestation instead of being dropped.
6. **Fill gaps in order of cost.** (a) Ship Phase 64 as the first registry entries: WCAG, ASVS, API and LLM Top 10, Apdex and Core Web Vitals, SLO. (b) Add cheap Tier 0 checks: licence scan, diff coverage, complexity from the existing `structure-scan.sh`, a bundle or latency budget command. (c) Ship Phase 63 (technique breadth, flake detection) and Phase 66 (delivery health). (d) Add AI-quality evals for projects that embed a model.
7. **Prove it.** Extend the Hello World fixture with two topologies (a small CLI, and a UI plus API). Assert that a dimension marked `enforce` without a checker fails at plan time, and that an `off` dimension appears as “not covered”.

## Risks and tensions

- **Adoption tension.** Sparkle is unused and the standing preference is to remove surface area, not add it. A 52-entry registry works against that unless it replaces the hard-coded sections. Steps 1 to 5 must delete as much as they add, and the default topology must equal today's behavior.
- **Agent-lens checks are judgment, not measurement.** 22 of the 52 ratings are ◐, and many of those are an agent reading code and forming an opinion. Moving them into a registry makes them visible; it does not make them reliable. Prefer a Tier 0 measure wherever one exists.
- **Human attestation can become a rubber stamp.** A recorded sign-off proves someone clicked, not that the dimension was assessed. Keep the attester named and the evidence linked.
- **Surface detection is a heuristic.** `applies_when` rules (imports an LLM SDK, adds an endpoint) will misfire. Log every resolution decision; revisit only if the benchmark harness shows a real false rate (the answer Phase 64's design record already gives).
- **Standard drift.** WCAG, ASVS and the OWASP lists version over time. The registry pins a version per entry and says so, or the `Standard` field rots.

## Basis and sources

- [ISO/IEC 25010:2023, product quality model](https://www.iso.org/standard/78176.html): Nine characteristics, including safety, interaction capability and flexibility (flexibility replaced portability). Family names here follow it loosely; families 8 and 9 are additions.
- [arc42: update on ISO 25010, 2023 version](https://quality.arc42.org/articles/iso-25010-update-2023): Summary of what changed in the 2023 revision.

**What I read in the repo:**

- `docs/nfr-quality-dimensions-design.md` and `docs/quality-engineering-strategy.md`
- `ROADMAP.md` Phases 63 and 64 (both unchecked); grep of `commands/ agents/ context/ templates/ scripts/ hooks/` for ASVS, WCAG, Apdex, OWASP, SLO returned no standards text
- `agents/build-standards-agent.md` section headings, performance, security, observability and dependency-audit sections
- `agents/build-verifier-agent.md`, `commands/verify.md`, `agents/e2e-synthesizer-agent.md` finding classes
- `templates/product-template.md` NFR groups and its comment that no agent reads a group by name
- `scripts/structure-scan.sh` header, `context/ignite/sbom-init.md`
- Keyword sweeps for migration, rollback, runbook, DORA, licence, GDPR/PII, i18n, flake, coverage, traceability, prompt injection
