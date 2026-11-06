# Lens: naming-glossary

> *Does the code use the project's glossary terms consistently?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6). It is loaded
> when `scripts/quality-lenses.sh` lists it. Under `enforce`, findings take the severity
> below. Under `advise`, report them at info and never Blocker: advise never blocks.

## Step 1: the glossary check (Tier 0 — runs before your own naming judgment)

The mechanical half of naming review is a script, not something you re-derive by eye. Run it
before writing any `naming` finding by hand:

1. Read `glossary_enforcement` from `git show <metadata_branch>:.sparkle/sparkle-config.md`
   § Glossary (default `warn` if the key or the whole section is absent — this is the
   default-on-adoption value, not a fallback for a broken read).
   - `off` → skip this whole lens, including the script run below. Leave the `naming`
     category out of your review, the same as when no glossary exists at all.
2. Materialize the glossary to a real file — the script needs a path, not the inline
   NAMING CONVENTIONS text block:
   ```bash
   git show <metadata_branch>:.sparkle/c4/c4-glossary.md > /tmp/glossary-lint-<slug>.md 2>/dev/null
   ```
   A non-zero exit (glossary not yet built on the metadata branch) means skip the rest of
   this step — "Soft — Skippable when missing" (ROADMAP.md Phase 16 item 4), the same as every
   other glossary consumer.
3. Run it against the Files Changed list:
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/glossary-lint.sh /tmp/glossary-lint-<slug>.md <changed-file-1> [<changed-file-2> ...]
   ```
4. Translate every line the script reports into one `naming` finding, citing the script's
   own `<file>:<line>` and its stated fix — do NOT re-derive these yourself:
   - `RENAME` findings (a known non-canonical variant) → severity **info** when
     `glossary_enforcement: warn`, severity **Blocker** when `glossary_enforcement: block`.
   - `AMBIGUOUS` findings (a term inside an unratified cluster) → **always** severity info,
     in every enforcement mode — there is no ratified canonical yet to enforce, and blocking
     on an undecided cluster is how a glossary gets bypassed instead of respected. Point at
     `/sparkle:c4 --refresh-from glossary` to ratify.

## Step 2: your own judgment, on top

Using the NAMING CONVENTIONS block (Input Context item 8), add `naming` findings only for
drift the script's identifier tokenizer cannot reach: comment phrasing, doc terminology inside
longer prose. Never re-litigate what the script settled. These are always severity info,
whatever `glossary_enforcement` says (the policy key governs the deterministic RENAME class
only). Cite the `<file>:<line>` and the canonical alternative.

Apply this lens only when a NAMING CONVENTIONS block was provided or Step 1 ran. If both are
absent (no glossary built, or `glossary_enforcement: off`), leave the `naming` category out.

**Bounded-context entries:** when the file under review belongs to a component listed in a
bounded-context entry, use the BOUNDED form for that component as the canonical reference, not
the system canonical.

**Recommended action for the user:** rename the identifier (RENAME), or ratify the new term
into `c4-glossary.md` via `/sparkle:c4 --refresh-from glossary` (AMBIGUOUS).

Your findings are not this dimension's reading. `scripts/quality-evidence.sh` runs
`glossary-lint.sh` itself at Step 10, over the phase's changed files and the glossary on the
metadata branch, and records its RENAME count; a Step 2 finding is never counted there
(`docs/quality-programme-design.md` § 27). Step 1 is still yours to run: under
`glossary_enforcement: block` its RENAME findings are the Blockers that send the phase back to
the fix loop.

## Result

The completion signal's `Lens results:` line gives `naming_glossary: <N>`, the number of
findings tagged `naming-glossary`, in either mode, or `naming_glossary: n/a` when no glossary is
built or `glossary_enforcement: off`. It is the agent's own count, kept for the report to agree with
itself; the build session does not copy it into the Trust Ledger.
