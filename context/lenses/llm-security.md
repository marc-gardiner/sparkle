# Lens: llm-security

> *Does the model or agent integration resist the OWASP Top 10 for LLM Applications?*
> One of `build-standards-agent`'s lenses (ROADMAP.md Phase 87, Wave 2 item 6b). It is loaded
> when `scripts/quality-lenses.sh` lists it, which it does only when `scripts/llm-surface.sh`
> says the change touches an LLM or agent surface (or cannot tell). Under `enforce`, findings
> take the severity below. Under `advise`, report them at Major at most: advise never blocks.

## What to check

Read `${CLAUDE_PLUGIN_ROOT}/context/api-llm-requirements.md` and apply its **Security
Requirements — OWASP Top 10 for LLM Applications (2025)** table and its **Standards Check
Checklist**. A finding cites the row's ID (`LLM06:2025`) and the `file:line` where the control
is missing, and takes its severity from the table's "Blocker when" column. A row whose
"Applies when" the diff does not meet is `n/a`, not a pass. A control that lives only in a
prompt does not count.

## Report section

```
## LLM Security Review (OWASP Top 10 for LLM Applications 2025)
- Surface: [the llm-surface.sh line quoted in Lenses:, verbatim]
- Findings: [ID — file:line — what is missing, one per line, or "None"]
- Rows n/a: [IDs]

### LLM Security Verdict
[PASS / Blocker - list IDs]
```

## Result

The completion signal's `Lens results:` line gives `llm_security: pass` or `blocking-<N>` (its
Blockers) under `enforce`, and `llm_security: <N>`, the number of findings tagged
`llm-security`, under `advise`; the build session copies it into the Trust Ledger as
`standards.llm_security` (`n/a` there when this lens was not loaded), and `llm-surface.sh`'s yes
or no, from the `LLM surface:` line, as `standards.llm_surface`.