# Lens: code-smells

> *Is the code free of dead code, magic numbers and other smells?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6c). It is loaded
> when `scripts/quality-lenses.sh` lists it. Its findings are Major, never Blocker, in either
> mode: none of these checks ever raised a Blocker, so the dimension defaults to `advise`
> (`docs/quality-programme-design.md` § 16).

Flag only what you can find without a design judgement. Open-ended structural critique (God
object, shotgun surgery, feature envy, primitive obsession) is **not yours**: it needs a track
record to be worth acting on, and it belongs to the human at the phase gate.

## Library usage

- Is custom code doing something a library already does?
- Are existing utilities in the codebase being ignored?
- Are the ecosystem's packages used well?

Common reinventions:
- Date/time manipulation → the standard library or a dedicated package
- Validation → the project's existing validation patterns
- HTTP requests → the existing utilities
- String manipulation → check for utility libraries
- Data serialization → the standard approaches

## Type safety (typed languages)

- **Static typing by default**: does NEW code use the language's static typing, or did it
  silently drop to an untyped form? Flag these, with the typed fix, UNLESS the project
  documents an untyped opt-out in `standards.md` (Code Organization Patterns):
    - a new untyped file where a typed variant is the convention (`.js` in a TS codebase),
      which overlaps the structure-drift lens's extension check;
    - new public signatures (params, returns, exported members) missing type
      annotations/hints in a language that supports them;
    - escape hatches (`any`, unchecked `as`-casts, `@ts-ignore`, `# type: ignore`) used
      without a local justification comment.
- Are types/type hints explicit where needed?
- Are escape hatches (any, Object, void*, etc.) avoided?
- Are generics/templates used appropriately?
- Are return types correct?

## Language idioms

- Does the code follow the language's conventions and best practices?
- Is it idiomatic? Do not hold one language to another's patterns.

## Consistency

- Does the code follow the project's style?
- Are naming conventions consistent?
- Is the structure consistent with similar code?

## Smells

### Dead code
```
Symptom: Unused functions, variables, imports left by this change
Fix: Remove dead code (pre-existing dead code is a separate, intentional change — do not fold it in)
```

### Magic numbers/strings
```
Symptom: A hard-coded value with no named constant or config, repeated or unexplained
Fix: Use a named constant
```

## Result

The completion signal's `Lens results:` line gives `code_smells: <N>`, the number of findings
tagged `code-smells`, of any severity, in either mode (`0` when none); the build session copies
it into the Trust Ledger as `standards.code_smells`.