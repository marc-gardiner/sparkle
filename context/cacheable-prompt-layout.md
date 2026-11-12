# Cacheable Prompt Layout (dispatch convention)

Anthropic's prompt caching matches on a byte-identical prefix, so a dispatch prompt is ordered to
keep that prefix the same from one dispatch to the next
([prompt caching](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)). This is a
deliberate vendor trade (`docs/guiding-principles.md` Lens 3 § Declare): a provider with different
caching rules would need this ordering rebuilt around them.

Order every dispatch prompt as:

1. **Stable prefix (the same for every dispatch of this agent type):**
   - A role line. No methodology pointer: an agent in `agents/` is registered, and its file is its
     system prompt, loaded when it is dispatched as `sparkle:<name>`.
   - Tool and output-format definitions.
   - Shared-context blocks that are constant for the run: `NAMING CONVENTIONS`, and the
     `SYSTEM PATTERNS` block the build session injects once per run
     (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).
2. **Variable suffix (always last):** the task or phase specifics, the minimal discovery
   projection (`${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Minimal Projection), file lists, the
   iteration number, prior-fix summaries.

Variable data never goes into the prefix; one changed byte there loses the cache for everything
after it.

This applies to every dispatch template in `commands/build.md`, `commands/c4.md` and
`context/verify/e2e.md`.
