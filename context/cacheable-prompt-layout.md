# Cacheable Prompt Layout (dispatch convention)

Every subagent dispatch prompt MUST be ordered so the byte-stable prefix can be
cached and the varying data never invalidates it. Basis: arXiv:2601.06007 and
Anthropic's prompt-caching documentation.

**This is a deliberate vendor trade** (`docs/guiding-principles.md` Lens 3 § Declare),
not incidental coupling: it exploits Anthropic's specific prompt-caching mechanics —
cache hits keyed on a byte-identical prefix — and the 41–80% cost win below only
materializes because of that. Porting to a provider with a different (or no)
prompt-caching model would forfeit that win and need this ordering rule rebuilt
around whatever caching semantics that provider offers, if any.

## The rule

Order every dispatch prompt as:

1. **STABLE PREFIX (cacheable, byte-identical per agent type):**
   - Role line. **No methodology pointer** — every agent in `agents/` is a registered
     agent whose file IS its system prompt, framework-loaded when it is dispatched as
     `sparkle:<name>`. A `Read your methodology from ${CLAUDE_PLUGIN_ROOT}/agents/<agent>.md`
     line buys an extra read turn per dispatch for content the agent already has.
   - The startup-reads / batched-loading directive
     (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`)
   - Tool/output-format definitions
   - Shared-context blocks constant for the run — `NAMING CONVENTIONS`, and the
     `SYSTEM PATTERNS` block the orchestrator injects once per build (P3) so agents
     do not each re-read `standards.md`
2. **VARIABLE SUFFIX (never cached, always LAST):**
   - The task/phase specifics, the minimal discovery projection (see
     `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Minimal Projection),
     file lists, iteration number, prior-fix summaries.

Never interleave variable data into the stable prefix. The injected `SYSTEM PATTERNS`
and `NAMING CONVENTIONS` blocks are stable for the run, so they belong in the cached
prefix — placing them last would defeat both the cache and the re-read savings.

## Why ordering, not just "turn caching on"

The unconditional "13–31% faster TTFT" claim was **refuted** in verification:
naive full-context caching can *regress* TTFT (−8.8% on GPT-4o) because dynamic
tool results trigger cache writes that offset read savings. The 41–80% cost win
and any TTFT benefit materialize **only** when the dynamic content is last and
the prefix is byte-stable. Layout matters more than the toggle.

## Applies to

Every dispatch template in `commands/build.md`, `commands/c4.md`,
`context/verify/e2e.md`, and every `agents/*.md` prompt. When editing a dispatch
prompt, structure it stable-first, variable-last, and keep the prefix identical
across invocations of the same agent type.
