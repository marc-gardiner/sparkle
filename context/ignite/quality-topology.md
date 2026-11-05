# Quality Topology — propose `.sparkle/quality.md`, and move product.md's NFR groups into it

Loaded by `context/ignite/ignite-flow.md § Quality Topology`, on every path (greenfield,
brownfield, refresh). ROADMAP.md Phase 87, Wave 2 item 3; decided in
`docs/quality-programme-design.md` § 4.

`.sparkle/quality.md` says which quality dimensions the project enforces, only reports, turns
off, or marks `n/a — <reason>`. A dimension it does not list keeps the registry's default
(`${CLAUDE_PLUGIN_ROOT}/context/quality-registry.yaml`), so **a project with no `quality.md`
gets exactly what it always got**: fifteen enforced dimensions (api-security and llm-security
only on API and LLM work), two advised (readability-complexity, code-smells), every other one
off. This step
only ever proposes. **Nothing is written, and product.md is not touched, until the human says
yes.**

## 1. What there is to propose

Gather three things, from what the flow already has. The one new run is `llm-surface.sh`
below; do not otherwise re-scan the code.

**a. The surfaces.** Each is a fact with a file behind it, never a guess:

| Surface | Detected when |
|---|---|
| `ui` | a rendered UI: the E2E heuristic in `context/ignite/ignite-flow.md § Optional E2E Setup` (a `package.json`, `tsconfig.json` or `.html` file) **and** a UI component, page or template the explorers or the QUALITY block name |
| `api` | the project serves an API: route or endpoint definitions, or an OpenAPI or GraphQL schema |
| `llm` | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/llm-surface.sh <files>` exits 0 over the project's source files (Glob them by the extensions in `.sparkle/architecture.md`'s Component Structure) |
| `data-store` | a database client or ORM in the `ECOSYSTEM ===` manifests, or a migrations directory |

**b. product.md's old NFR groups.** A product.md written before 18.9.0 may hold
`## Non-Functional Requirements`, with groups marked `**Assessed**: yes` or `no`. Each group
that is filled in (`yes`, with at least one uncommented field) becomes an entry:

| product.md group | Dimension id |
|---|---|
| Performance | `latency` |
| Scalability | `capacity-scalability` |
| Security | `code-security` |
| Availability & Reliability | `availability-slo` (RTO, RPO and backup lines go in the `recoverability` note) |
| Data & Privacy | `privacy` |
| Accessibility | `accessibility` |
| Internationalization (i18n) | `internationalization` |
| Browser/Platform Support | `platform-support` |

A group marked `**Assessed**: no` carries nothing to move. It goes with the section.

**c. The QUALITY block** the brownfield Agent 5 or refresh Agent R3 returned. Its targets are
read the same way as a filled-in group, and its surfaces join (a).

## 2. Build the proposal

1. **Entries for the surfaces**, from the registry, by script:
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --propose <surface>[,<surface>...]
   ```
   It prints, ready to paste under `dimensions:`, each dimension that applies to a detected
   surface and has a checker, as `enforce` with its pinned standard, and lists as comments the
   ones nothing checks yet. Use its output as it is; do not pick dimensions by reading the
   registry yourself. No surface detected: skip this.
2. **Entries for the groups and the QUALITY block.** One per dimension id, and where the
   surface step already proposed that id, add to its entry rather than writing a second one:
   - `mode`: `enforce` when the surface step proposed it, otherwise `off` (it has a target,
     and nothing checks it yet; the check refuses `enforce` with no checker).
   - `standard`: only when the group names one with its version (`WCAG 2.2 AA`,
     `OWASP ASVS 5.0.0 L1`); otherwise leave it out, and the registry's stands.
   - `threshold`: only when the group states a number in the registry's unit for that id
     (`availability-slo` is a ratio: 99.9% is `"0.999"`). Anything else stays in the note.
   - The group's fields, word for word, under `## Notes` as `### <dimension-id>`, with a line
     `Moved from product.md (Non-Functional Requirements) on <YYYY-MM-DD>.`
3. **When `.sparkle/quality.md` already exists**, keep every entry it has. Propose only ids it
   does not list. Run the check on it first and show its result.

Nothing to propose (no surface, no filled-in group, no QUALITY targets) → skip this step
silently. No file is the right state: the defaults apply.

## 3. Ask, then write

Show the whole `quality.md` that would be written, and, when product.md has one, the
`## Non-Functional Requirements` section that would be removed. Then ask once:

```
Write .sparkle/quality.md[ and remove product.md's Non-Functional Requirements section]? [y/N/edit]
```

- **N** → write nothing, change nothing. When product.md still has NFR groups, add to the final
  summary: `product.md still holds NFR groups, and no agent reads them now — re-run
  /sparkle:ignite to move them into quality.md`.
- **edit** → take the human's changes, show the result again, ask again.
- **y** →
  1. Write `.sparkle/quality.md` from `${CLAUDE_PLUGIN_ROOT}/templates/quality-template.md`
     (Read and Write tools), with the entries under `dimensions:` and the notes under
     `## Notes`; on an existing file, add the new entries and notes to it.
  2. Check it:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh .sparkle/quality.md
     ```
     Exit 1 → show each `FAIL` line, correct those entries with the human, and run it again.
     Never go on with a file that fails.
  3. Remove product.md's `## Non-Functional Requirements` section: from that heading through
     its `<!-- END NFR GROUPS -->` line, or to the next `## ` heading when the marker is gone.
  4. Add `.sparkle/quality.md` to the init summary. Both writes join the init commit
     (`context/ignite/ignite-flow.md § Commit Init Writes (Branch Routing)`).
