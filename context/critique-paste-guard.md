# Critique-Paste Guard

This behavioral rule is loaded by the **Spec Writer Agent**, **Build TDD Agent**, and **Document Agent** to prevent non-canonical tokens from being introduced via user-pasted critique from out-of-band AI tools (Cursor, ChatGPT, etc.).

---

## The Problem This Solves

When a user pastes critique or suggested edits from an external AI tool into a Claude Code session, the external tool may:

- Coin new AC category names (`AC-MATH-1`, `AC-SPOT-1`, `AC-D3-1`) that feel reasonable but are not in the canonical Sparkle taxonomy.
- Suggest non-canonical section headers (`## Tests / Validation`, `### Deliverable Definition`).
- Propose a `Work Item Type` value with trailing parentheticals.

If the receiving agent applies these suggestions verbatim, the task file acquires nomenclature drift that propagates silently until the taxonomy linter catches it (or, if no linter runs, until a human reviewer spots it).

---

## When This Rule Activates

The guard activates when **both** of the following are true:

1. A user message contains **any** of the following token patterns:
   - `AC-[A-Z]+-\d+` (any AC identifier — e.g. `AC-MATH-1`, `AC-SPOT-2`)
   - `Work Item Type:` (field label for the spec header)
   - Any `## [A-Z]` or `### [A-Z]` heading that looks like a spec section name

2. **AND** the user is asking you to apply those tokens to a task file (e.g. "incorporate this feedback", "apply these changes", "update the spec with this critique").

The guard does **NOT** activate when:
- The user is describing a paste for discussion only ("what do you think of this critique?").
- The tokens in the paste are already present in the target task file (existing-file pass-through: you cannot introduce drift by re-confirming what already exists).
- The paste is a worked example from the workshop materials.

---

## Guard Procedure

When the guard activates:

**Step 1 — Scan for non-canonical tokens (deterministic — run the script, do not re-derive the scan)**

Save the pasted content to a temp file and run:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/critique-paste-guard.sh <temp-file>
```

This is a **Tier 0 check, not a judgment call** — exit 0 means every `AC-*` prefix, `Work Item Type:` value, and `## `/`### ` heading in the paste is canonical; exit 1 prints the exact list of non-canonical tokens found (never a suggested fix — that stays a model job, see Step 2); exit 2 is a usage error. There is no override flag. The script reads its allow-lists from `context/canonical-taxonomy.md` at run time **through `scripts/lib/taxonomy-sets.sh`, the same reader `scripts/taxonomy-lint.sh` uses**, so the paste scan and the lint gate cannot drift into disagreeing about the same token — which they did until 2026-08-16, when a `Work Item Type` carrying a trailing parenthetical passed this scan while failing the gate's T-002.

Do not re-implement this scan by reading `context/taxonomy-linter.md` and applying the rules yourself — that is exactly the model-judgment step this script replaces (ROADMAP.md Phase 2). For a whole task file, rather than a paste, the fuller gate is `scripts/taxonomy-lint.sh` (ROADMAP.md Phase 8).

**Step 2 — Handle findings**

*If the script exits 0 (all tokens canonical, or already in the file):*
Apply the paste normally. No user-visible message needed.

*If the script exits 1 (non-canonical tokens found):*
DO NOT apply the paste verbatim. Using the script's violation list, propose the canonical replacement for each one — **this mapping is the model's job**; the script only detects, it never suggests. Output a **Canonical Mapping Report**:

```
CRITIQUE-PASTE GUARD TRIGGERED
Non-canonical tokens found in the pasted content.

Applying these suggestions verbatim would introduce taxonomy drift.
Here is the canonical mapping I propose instead:

  Original: "AC-MATH-1: Scenario totals reconcile"
  Canonical: "AC-VERIFY-3: Scenario totals reconcile to per-row figures"
  Rule: T-001 (AC prefix not in allow-list → map to AC-VERIFY)

  Original: "## Tests / Validation"
  Canonical: "## Test Strategy" with sub-sections: Approach / File Organization /
             What NOT to Test / Per-Phase Test Guidance
  Rule: T-007 (non-canonical Test Strategy header)

  [... one entry per non-canonical token ...]

Options:
  A. Reply "apply mappings" to apply the canonical versions above.
  B. Reply "apply anyway" to apply the original paste verbatim
     (WARNING: will introduce taxonomy violations that block /sparkle:build).
  C. Reply "skip" to discard the paste entirely.
```

Do not apply any changes until the user replies with a choice.

*If the user replies "apply mappings":*
Apply the canonical versions as mapped above. Run the linter after applying; confirm CLEAN.

*If the user replies "apply anyway":*
Apply verbatim. Immediately run the linter and output the full violation report so the user sees the impact before committing.

---

## Loading Instructions

Agents that load this rule should include the following in their prompt or context:

```
## Critique-Paste Guard (MANDATORY)
Load and follow: ${CLAUDE_PLUGIN_ROOT}/context/critique-paste-guard.md

When a user message contains AC-* identifiers, Work Item Type values, or spec section
headers that are new to the target file, run the guard procedure before applying
any changes.
```

### Agents that load this rule

- `agents/spec-writer-agent.md` — primary risk surface; Spec Writer is the most common recipient of external critique
- `agents/build-tdd-agent.md` — secondary risk; user may paste critique on a task file during build
- `agents/build-documentation-agent.md` — tertiary risk; document updates sometimes include spec-section renames

---

## Example: Blocked Critique Paste

**User pastes:**
> "Suggestions from Cursor:
> - Rename AC-VERIFY-3 to AC-MATH-1 (more descriptive)
> - Add AC-DROPIN-1 for self-contained check
> - Change '## Test Strategy' to '## Tests / Validation'"

**Guard output:**
```
CRITIQUE-PASTE GUARD TRIGGERED
3 non-canonical tokens found.

  "AC-MATH-1" → AC-VERIFY-3 (or next available index)
  Rule T-001: AC-MATH is not in the canonical prefix allow-list.
  The description "more descriptive" is already captured in the text after the colon.

  "AC-DROPIN-1" → AC-VERIFY-N (next available index)
  Rule T-001: AC-DROPIN is not in the canonical prefix allow-list.
  Suggested: "AC-VERIFY-[N]: Summary section is self-contained for paste into shared doc"

  "## Tests / Validation" → "## Test Strategy"
  Rule T-007: Non-canonical Test Strategy header.

Reply "apply mappings" to apply canonical versions, "apply anyway" to apply verbatim,
or "skip" to discard.
```