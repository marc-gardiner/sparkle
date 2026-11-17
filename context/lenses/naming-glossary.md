# Lens: naming-glossary

> *Does the code use the project's glossary terms consistently?*
> One of `build-standards-agent`'s lenses. It is loaded
> when `scripts/quality-lenses.sh` lists it. Its mode, on that `load` line, is the one naming
> setting (`advise` by default; a project sets it in `.sparkle/quality.md`). Under `enforce`,
> findings take the severity below. Under `advise`, report them as Minor and never Blocker:
> advise never blocks. Under `off` or `n/a` the lens is not handed to you at all.

## The glossary check (Tier 0 — runs before your own naming judgment)

The mechanical half of naming review is a script, not something you re-derive by eye. Run it
before writing any `naming-glossary` finding by hand:

1. Materialize the glossary to a real file — the script needs a path, not the inline
   NAMING CONVENTIONS text block:
   ```bash
   GLOSSARY=$(mktemp "${TMPDIR:-/tmp}/sparkle-glossary.XXXXXX")
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/c4/c4-glossary.md > "$GLOSSARY" 2>/dev/null || { rm -f "$GLOSSARY"; exit 1; }
   ```
   Note the path `mktemp` printed: a variable does not last between Bash calls, so the next command uses
   that path if it runs in a later call.
   A non-zero exit (glossary not yet built on the metadata branch) means skip the rest of
   this step — "Soft — Skippable when missing", the same as every
   other glossary consumer.
2. Run it against the Files Changed list:
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/glossary-lint.sh "$GLOSSARY" <changed-file-1> [<changed-file-2> ...]
   ```
3. Translate every line the script reports into one `naming-glossary` finding (its heading's tag, per the report format), citing the script's
   own `<file>:<line>` and its stated fix — do NOT re-derive these yourself:
   - `RENAME` findings (a known non-canonical variant) → severity **Blocker** when the lens's
     mode is `enforce`, severity **Minor** when it is `advise`.
   - `AMBIGUOUS` findings (a term inside an unratified cluster) → **always** severity Minor,
     in either mode — there is no ratified canonical yet to enforce, and blocking
     on an undecided cluster is how a glossary gets bypassed instead of respected. Point at
     `/sparkle:c4 --refresh-from glossary` to ratify.

## Your own judgment, on top

Using the NAMING CONVENTIONS block (Input Context item 8), add `naming-glossary` findings only for
drift the script's identifier tokenizer cannot reach: comment phrasing, doc terminology inside
longer prose. Never re-litigate what the script settled. These are always severity Minor,
whatever the mode (the mode governs the deterministic RENAME class only). Cite the
`<file>:<line>` and the canonical alternative.

Apply this lens only when a NAMING CONVENTIONS block was provided or the glossary check ran. If both are
absent (no glossary built), leave the `naming` category out.

**Bounded-context entries:** when the file under review belongs to a component listed in a
bounded-context entry, use the BOUNDED form for that component as the canonical reference, not
the system canonical.

**Recommended action for the user:** rename the identifier (RENAME), or ratify the new term
into `c4-glossary.md` via `/sparkle:c4 --refresh-from glossary` (AMBIGUOUS).

Your findings are not this dimension's reading. `scripts/quality-evidence.sh` runs
`glossary-lint.sh` itself in the Sparkle-files update, over the phase's changed files and the glossary on the
metadata branch, and records its RENAME count; a finding of your own judgment is never counted there
(`docs/quality-programme-design.md § Naming-glossary is read from the script`). The glossary check is still yours to run: under `enforce` its
RENAME findings are the Blockers that send the phase back to the fix loop.

## Result

The completion signal's `Lens results:` line gives `naming_glossary: <N>`, the number of
findings tagged `naming-glossary`, in either mode, or `naming_glossary: n/a` when no glossary is
built. It is the agent's own count, kept for the report to agree with
itself; the build session does not copy it into the Trust Ledger.
