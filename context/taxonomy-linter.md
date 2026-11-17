# Taxonomy Linter

The taxonomy lint gate is **`scripts/taxonomy-lint.sh`**, a Tier 0 check. It is not a
reading protocol, and no agent applies these rules by hand.

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh [--quality <quality.md>] .sparkle/tasks/<slug>.md
```

`--quality` is the project's quality topology, which `verification-method` reads. Left out, it is
`.sparkle/quality.md` in the current directory, or the registry's defaults when there is
none. `/sparkle:spec` and the build phase gate pass the copy on `<metadata_branch>`.

| Exit | Meaning | Blocks? |
|---|---|---|
| `0` | PASS, or PASS WITH WARNINGS | No |
| `1` | FAIL — one or more ERROR-severity violations | **Yes** |
| `2` | Usage error, `canonical-taxonomy.md` missing/unparseable, or `scripts/quality-topology-check.sh` could not run (a `--quality` file that does not exist, say) | **Yes** |

There is **no override flag**. Exit 2 blocks as surely as exit 1: a linter that cannot
read its own allow-lists has not found the file clean, it has failed to look.

> **Until 2026-08-16 this file was the linter** — 274 lines of rules an agent read into
> context and applied by eye, and `/sparkle:build` was gated on the result. Every rule
> below is closed-set membership, field presence, or a regex capture; two competent
> reviewers would always agree on every one. That is the definition of a check nobody
> had written yet, and the linter is that check.

---

## What the script checks

Allow-lists are read from `context/canonical-taxonomy.md` **at run time** — the closed
sets stay editable per project, including the `PROJECT EXTENSIONS` block, and the script
holds no second copy of them.

| Rule | Checks | Severity |
|---|---|---|
| **ac-prefix** | Every AC declaration's prefix is in `taxonomy://AC_PREFIX` (plus project extensions) | ERROR |
| **work-item-type** | `Work Item Type` is exactly one of `taxonomy://WORK_ITEM_TYPE` — no trailing parentheticals | ERROR |
| **ac-priority** | Every `#### AC-*` block has a `**Priority**` from `taxonomy://AC_PRIORITY` | ERROR |
| **given-when-then** | Every `#### AC-*` block has all of Given / When / Then | WARNING |
| **verification-method** | An NFR task has `### Verification Method` with all of `taxonomy://VERIFICATION_METHOD_FIELDS`. A spec also has an AC block with `**Dimension**: <id>` and `**Verified by**:` for every dimension `quality.md` raises to `enforce` above its registry default; a criterion's dimension is a known id the topology sets to `enforce` or `advise`; its `Verified by` is not empty, not a bare `n/a` in any case, and not a placeholder (`TBD`, `TODO`, `TBA`, `unknown`, `none`, `-`, `?`). A `quality.md` that fails its own check fails this too | ERROR |
| **spec-headers** | `###` sub-headers under `## Specification` are in `taxonomy://SPEC_SECTION_HEADERS` | WARNING |
| **test-strategy-headers** | `###` sub-headers under `## Test Strategy` are in `taxonomy://TEST_STRATEGY_HEADERS` | WARNING |
| **prefix-for-type** | Every AC prefix is legal in this file's `Work Item Type`, per `taxonomy://APPLICABILITY` | ERROR |
| **task-sections** | `##` sections are in `taxonomy://TASK_SECTIONS` | WARNING |
| **header-for-type** | Every `## Specification` sub-header is legal in this file's `Work Item Type` | WARNING |
| **task-covers** | The task's `**Covers**:` line (in `## Task Description`) lists `SC-<n>` ids or `none`, and every listed id is named by some `#### AC` block's `**Covers**:`. A task that names a feature but has no `**Covers**` line gets a WARNING | ERROR |
| **ac-covers** | Every `#### AC` block without a `**Dimension**:` line has a `**Covers**:` naming at least one id, and every id it names is on the task's `**Covers**` line | ERROR |

**ERROR blocks `/sparkle:build` and the `/sparkle:spec` lint gate. WARNING is surfaced
and does not block** — that split is the shipped behaviour and the script preserves it.

### Seven scope decisions, stated because the prose was ambiguous and code cannot be

1. **An AC declaration is line-anchored**: `#### AC-X-1:` (what `agents/spec-writer-agent.md`
   emits) or `- AC-X-1:` (hand-written shorthand). A mid-sentence mention of `AC-VERIFY-3`
   is a reference, not a declaration, and is not flagged. Flagging prose is how a gate
   earns a reputation for false positives and gets routed around.
2. **`ac-priority` and `given-when-then` apply to the `####` block form only.** A one-line list item has no
   body, so there is nothing to check — and pretending otherwise would fire on every
   file that used the shorthand legitimately.
3. **`##`-level headings are checked against `taxonomy://TASK_SECTIONS` (`task-sections`).** The set
   exists because a task
   file legitimately carries `## Task Description`, `## Implementation Roadmap` and
   `## Trust Ledger`, so a rule without the set would have fired on every file ever
   written. Declaring the set is what made the rule possible. The old rule text — "every
   `## ` and `### ` heading inside the `## Specification` section (up to the next `## `
   heading)" — remains incoherent as written and is not what `task-sections` does: `task-sections` is
   file-scoped, not Specification-scoped. A section that was removed gets its own hint
   rather than the generic one: a leftover `## Workflow Provenance` or `## Research State`
   says it was removed and is safe to delete, so older task files warn without blocking.
4. **A malformed `Work Item Type` still classifies the task.**
   `NFR Infrastructure (analytical deliverable)` is a `work-item-type` violation *and* an NFR task,
   so `verification-method`, `prefix-for-type` and `header-for-type` report in the same run rather than one rerun later. A file
   with **no** recognisable Work Item Type is not judged on applicability at all — there is
   nothing to judge it against, and guessing would invent the rule.
5. **`AC-NAV` / `AC-PERF` are accepted wherever the closed set lists them.** This file
   used to say they were legal "only if declared in the project's extension block", while
   `canonical-taxonomy.md` lists them among the allowed prefixes outright. The closed set
   wins, because it is the source of truth both the lint gate and
   `scripts/critique-paste-guard.sh` read — and the two must not disagree about what
   "canonical" means. Removing them from the allow-list is how a project opts out.
6. **The `verification-method` rule's dimension half asks for criteria only in a file with a `## Specification`.** A
   task that drops `spec` has no acceptance criteria to carry one, and Scout already showed the human
   that it drops `spec`. A dimension criterion found anywhere is still checked. Only the
   dimensions a project *raised* need one: the fourteen enforced by default are checked by the
   build every phase and get an evidence line each (`scripts/quality-evidence.sh`), so a
   criterion for them would restate the pipeline (`docs/quality-programme-design.md § A declaration that bites`).
7. **`task-covers` and `ac-covers` judge a file that has a `## Specification` and a `**Covers**` line.** A task
   that drops `spec` has no acceptance criteria to name a success criterion, and a task file
   written before the rule has no line, so neither starts failing. The lists come from the
   feature file's `success_criteria:` through the graph entry's `covers`, so the rule holds for a
   project with no Story Complete universe. A block with a `**Dimension**:` line checks a quality
   dimension, and is left out of `ac-covers`.

---

## Output schema

Unchanged from the prose linter, so downstream consumers are unaffected. Violations are
ordered **by line**, so a human fixes down the file once.

```
TAXONOMY LINT [CLEAN | VIOLATIONS FOUND: N]
Task: <slug>
File: .sparkle/tasks/<slug>.md

[If violations:]

Violations:
  1. Line [N] | [ERROR|WARNING] | [RULE_ID]
     Found:    [what was found]
     Expected: [what was expected]
     Hint:     [suggested fix]

Summary:
  Errors (hard):   [N]
  Warnings (soft): [N]

RESULT: [FAIL | PASS WITH WARNINGS | PASS]
```

### The `Hint:` field is the one place a model may still add value

The script emits a hint for every violation, looked up from the forbidden-pattern tables
in `canonical-taxonomy.md` where a mapping exists (`AC-DATA` → `AC-VERIFY-N: ...`), and a
generic one where none does. That is a deterministic default, not a judgment.

An agent handling a FAIL **may** phrase a better suggestion on top of a hint — that is
legitimate Tier 2, *model proposes, script verifies*. What it may not do is treat the
hint, or its own reading of the task file, as grounds to proceed: the verdict is the exit
code and nothing else changes it.

---

## Invocation points

| Where | File | On FAIL |
|---|---|---|
| `commands/spec.md § Taxonomy lint gate` | `commands/spec.md` | Re-prompt the Spec Writer with the violation list, 2 retries |
| `commands/spec.md § Taxonomy lint of the whole file` | `commands/spec.md` | Fix the named section, 2 fixes at most; do not commit |
| Phase gate before `/sparkle:build` | `context/phase-gates.md` | Refuse to enter the build |

The critique-paste guard (`context/critique-paste-guard.md`) runs a narrower scan over
*pasted* content via `scripts/critique-paste-guard.sh`. Both read their allow-lists
through `scripts/lib/taxonomy-sets.sh`, so the paste scan and this gate cannot drift into
disagreeing about the same token.

Tests: `tests/scripts/taxonomy-lint.test.sh`.
