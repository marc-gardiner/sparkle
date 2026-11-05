# LLM and Agent Requirements

This context file defines the documentation and security requirements for code that calls a
large language model (LLM), runs an agent, or offers tools to a model. Load it when a phase
adds or changes such code.

## When to Load This File

Not by judgment. The standards agent reads it through the llm-security lens
(`${CLAUDE_PLUGIN_ROOT}/context/lenses/llm-security.md`), which `scripts/quality-lenses.sh`
loads when this check says yes:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/llm-surface.sh --task .sparkle/tasks/<slug>.md <changed-file-1> [<changed-file-2> ...]
```

- **Exit 0** (`llm-surface: yes`) — the lens loads, and this file with it.
- **Exit 1** (`llm-surface: no`) — it does not.
- **Exit 2** (the call was wrong) — it loads anyway.

LLM security is a security dimension, and security dimensions fail closed: when the surface is
uncertain, the check runs (`docs/quality-programme-design.md` § 7). That is why exit 2 loads the
lens, and why the script says yes, marked `uncertain`, when it cannot read the task file.

The loader quotes the script's first line in its `Lenses:` line; the review copies it, and its
yes or no goes into the phase's Trust Ledger `standards:` line (`llm_surface: yes|no`, `n/a`
when the project turns llm-security off), so every decision is on record.

The script says yes when any changed code file:

- imports a known LLM or agent SDK (Anthropic, OpenAI, Google GenAI, Bedrock runtime,
  LangChain, LlamaIndex, the Vercel AI SDK, an MCP SDK, and others; the list is in the script);
- calls a hosted LLM endpoint directly (`api.anthropic.com`, `api.openai.com`, ...);
- drives a model's tool calls (offers tools, reads a `tool_use` / `tool_calls` stop reason,
  sends a tool result back);

or when the task file declares `**LLM Integration**: Yes` (written at spec time,
`${CLAUDE_PLUGIN_ROOT}/context/stages/spec.md` § 6), or cannot be read.

It is a heuristic (a pattern list), chosen over judgment on purpose: it can be tested, and
every answer says why. If it missed an LLM surface, or fired on code that calls no model, say
so in the review; that is how the list gets corrected.

## Documentation Requirements

### LLM Integration Notes (MANDATORY)

Each LLM integration the phase adds or changes is described in one place the project already
uses for design notes (the task file, `architecture.md`, or a README beside the code):

```
- Model and provider: <provider> <model id>, pinned (not "latest")
- Where the prompts live: <path>; what the system prompt is allowed to contain (no secrets)
- Untrusted input: which parts of the prompt come from users, documents, web pages, tool results
- Tools offered to the model: <name> — <what it can do> — <who authorizes it>
- Where the model's output goes: <shown to a user / parsed as JSON / used in a query / runs code>
- Limits: max tokens per call, max loop iterations, rate limit or spend cap per user
- Data sent to the provider: <categories>; personal or confidential data <yes/no, and why>
```

A tool or output path that is not written down cannot be checked against the table below, so a
missing note is a Major finding.

## Security Requirements — OWASP Top 10 for LLM Applications (2025)

**Pinned standard:** [OWASP Top 10 for LLM Applications, 2025 edition](https://genai.owasp.org/llm-top-10/)
(checked 2026-11-03; still the current edition). The IDs and names below are copied from that
page; each links to its own page. A newer edition is a deliberate edit to this file, never a
silent update.

Check the phase against each row. A finding cites the row's ID (`LLM06:2025`) and the
`file:line` where the control is missing. A row whose "Applies when" the diff does not meet is
`n/a`, not a pass. A control the model is asked to keep in its prompt ("never reveal X", "only
call delete when the user confirms") does not count: a prompt can be overridden, so the control
has to be in code.

| ID | Risk | Applies when | What to check in the diff | Blocker when |
|----|------|--------------|---------------------------|--------------|
| [LLM01:2025](https://genai.owasp.org/llmrisk/llm01-prompt-injection/) | Prompt Injection | Any untrusted text (user input, documents, web pages, tool results, emails) goes into a prompt | Untrusted text is kept apart from instructions and marked as data; the model's role and limits are set in the system prompt; anything the model can trigger is limited by the rows below, not by the prompt | Untrusted text reaches a model that can call tools which change data or send things, with no check outside the model (see `LLM06`) |
| [LLM02:2025](https://genai.owasp.org/llmrisk/llm022025-sensitive-information-disclosure/) | Sensitive Information Disclosure | Prompts, retrieved data or tools can contain personal, confidential or other users' data | The model gets only the data this user may see; personal data is removed or masked before it is sent where it is not needed; output is checked before it is shown | Another user's or tenant's data can reach the prompt or the output |
| [LLM03:2025](https://genai.owasp.org/llmrisk/llm032025-supply-chain/) | Supply Chain | The phase adds or changes a model, SDK, plugin, MCP server or model file | SDKs and models are pinned to a version; models and weights come from a trusted source and are checked (hash or signature); new packages exist and are the real ones (a model can suggest a name that does not exist) | A model, weight file or package is loaded from an unpinned or unverified source |
| [LLM04:2025](https://genai.owasp.org/llmrisk/llm042025-data-and-model-poisoning/) | Data and Model Poisoning | The phase ingests data for training, fine-tuning, embedding or retrieval | Where each data source comes from is recorded; untrusted sources are kept apart and checked before use; the loader can reach only approved sources | Major, not Blocker, unless untrusted user content feeds a shared model or index without review |
| [LLM05:2025](https://genai.owasp.org/llmrisk/llm052025-improper-output-handling/) | Improper Output Handling | Model output goes anywhere but plain display: HTML, Markdown, SQL, a shell, `eval`, a file path, a URL, another API | Treat the model as an untrusted user: validate the output's shape (a schema for JSON), encode it for where it goes (HTML-escape, parameterized SQL), never pass it to a shell or `eval` | Model output reaches an interpreter, query, shell, file path or page without validation and encoding |
| [LLM06:2025](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/) | Excessive Agency | The model can call tools or functions | Each tool does one narrow thing (no "run any command" tool); it runs with the user's own permissions, checked by the system it calls, not by the model; actions that change, delete, spend or send need a human yes; tool calls are logged | A tool can change, delete, spend or send with no authorization check outside the model and no human approval |
| [LLM07:2025](https://genai.owasp.org/llmrisk/llm072025-system-prompt-leakage/) | System Prompt Leakage | Always, when there is a system prompt | No secrets, API keys, connection strings or permission rules in any prompt; access rules live in code | A credential or secret is in a prompt, or a permission rule exists only in the prompt |
| [LLM08:2025](https://genai.owasp.org/llmrisk/llm082025-vector-and-embedding-weaknesses/) | Vector and Embedding Weaknesses | The phase adds or changes retrieval (RAG), embeddings or a vector store | Retrieval filters by the caller's permissions or tenant before results reach the prompt; documents come from trusted sources and are checked for hidden text before indexing; what was retrieved is logged | Retrieval can return documents from another tenant or from a source the caller may not read |
| [LLM09:2025](https://genai.owasp.org/llmrisk/llm092025-misinformation/) | Misinformation | Model output is shown as fact, drives a decision, or becomes code or a dependency | Output that matters is checked (against sources, a schema or a rule); AI-written content is labelled; high-stakes results go to a person | Major, not Blocker: name the output and what checks it |
| [LLM10:2025](https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/) | Unbounded Consumption | Always | Input size is limited; every call sets max tokens and a timeout; an agent or tool loop has a maximum number of turns; requests are rate-limited or capped per user | A loop has no turn limit, or a user can trigger calls with no size, rate or spend limit |

Each Blocker row also needs a test. The useful ones: a prompt-injection string in the untrusted
input does not cause a tool call (`LLM01`, `LLM06`); a tool refuses when the user lacks the
permission, whatever the model asked for (`LLM06`); model output that is not the expected shape
is rejected (`LLM05`); the loop stops at its turn limit (`LLM10`). Mock the model in these tests:
the property under test is the code around the model, not the model.

## Verification Checklist

### Documentation
- [ ] LLM Integration Notes exist for every integration the phase adds or changes
- [ ] The model is pinned to a version, not "latest"
- [ ] Every tool offered to the model is listed with what it can do and who authorizes it

### Standards Check Checklist (for the Standards Agent, build Step 8a)
- [ ] `scripts/llm-surface.sh`'s first line, as the loader quoted it, is copied into the review
- [ ] Every OWASP LLM Top 10 (2025) row checked or marked `n/a`; each finding cites its ID
- [ ] No control lives only in a prompt
- [ ] Each Blocker row has a test that mocks the model and tries the attack

## Common Issues to Avoid

1. **The prompt as the security boundary** - "Never call `delete_user` unless asked" is an instruction a crafted input can undo; the check belongs in the tool
2. **Model output trusted as code or a query** - It is text from an untrusted source, however it was prompted
3. **One broad tool** - A `run_shell` or `http_request` tool gives the model everything the process can do
4. **No turn limit on an agent loop** - One bad answer becomes an endless, paid loop
5. **Secrets in the system prompt** - System prompts leak; keep keys in the environment and access rules in code
