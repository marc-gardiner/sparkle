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
uncertain, the check runs (`docs/quality-programme-design.md § When applies_when misfires`). That is why exit 2 loads the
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
`context/stages/spec.md § API analysis`), or cannot be read.

It is a heuristic (a pattern list), chosen over judgment on purpose: it can be tested, and
every answer says why. If it missed an LLM surface, or fired on code that calls no model, say
so in the review; that is how the list gets corrected.

## Documentation Requirements

### LLM Integration Notes

Each LLM integration the phase adds or changes is described in one place the project already
uses for design notes (the task file, the project's architecture doc, or a README beside the code):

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

## Security Requirements — OWASP Top 10 for LLM Applications (2025) and Agentic Applications (2026)

**Pinned standard:** [OWASP Top 10 for LLM Applications, 2025 edition](https://genai.owasp.org/llm-top-10/)
(checked 2026-11-03; still the current edition). The IDs and names below are copied from that
page; each links to its own page. A newer edition is a deliberate edit to this file, never a
silent update. The `ASI` rows come from a second pinned standard, named under the table.

Check the phase against each row. A finding cites the row's ID (`LLM06:2025`) and the
`file:line` where the control is missing. A row whose "Applies when" the diff does not meet is
`n/a`, not a pass. A control the model is asked to keep in its prompt ("never reveal X", "only
call delete when the user confirms") does not count: a prompt can be overridden, so the control
has to be in code.

| ID | Risk | Applies when | What to check in the diff | Blocker when |
|----|------|--------------|---------------------------|--------------|
| [LLM01:2025](https://genai.owasp.org/llmrisk/llm01-prompt-injection/) | Prompt Injection; Agent Goal Hijack ([ASI01:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/)) | Any untrusted text (user input, documents, web pages, tool results, emails, calendar entries, messages from other agents) goes into a prompt, or an agent plans several steps from such text | Untrusted text is kept apart from instructions and marked as data; the model's role and limits are set in the system prompt; anything the model can trigger is limited by the rows below, not by the prompt. For an agent (ASI01): its goal and the actions it may take are set in code or reviewed configuration, not rebuilt from content it reads; an action that departs from the user's task is stopped by code outside the model (a policy check or a human yes) | Untrusted text reaches a model that can call tools which change data or send things, with no check outside the model (see `LLM06`) |
| [LLM02:2025](https://genai.owasp.org/llmrisk/llm022025-sensitive-information-disclosure/) | Sensitive Information Disclosure | Prompts, retrieved data or tools can contain personal, confidential or other users' data | The model gets only the data this user may see; personal data is removed or masked before it is sent where it is not needed; output is checked before it is shown | Another user's or tenant's data can reach the prompt or the output |
| [LLM03:2025](https://genai.owasp.org/llmrisk/llm032025-supply-chain/) | Supply Chain; Agentic Supply Chain Vulnerabilities ([ASI04:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/)) | The phase adds or changes a model, SDK, plugin, MCP server or model file, or the agent loads prompt templates, tool descriptions or agent cards at run time | SDKs and models are pinned to a version; models and weights come from a trusted source and are checked (hash or signature); new packages exist and are the real ones (a model can suggest a name that does not exist). For what loads at run time (ASI04): prompt templates, tool and MCP descriptions and agent cards come from an allowlist and are pinned by version or content hash; tools resolve by their full name; the agent does not install packages on its own | A model, weight file or package is loaded from an unpinned or unverified source, or a prompt template, tool description or agent card is fetched at run time from a source nobody pinned or checked |
| [LLM04:2025](https://genai.owasp.org/llmrisk/llm042025-data-and-model-poisoning/) | Data and Model Poisoning | The phase ingests data for training, fine-tuning, embedding or retrieval | Where each data source comes from is recorded; untrusted sources are kept apart and checked before use; the loader can reach only approved sources | Major, not Blocker, unless untrusted user content feeds a shared model or index without review |
| [LLM05:2025](https://genai.owasp.org/llmrisk/llm052025-improper-output-handling/) | Improper Output Handling | Model output goes anywhere but plain display: HTML, Markdown, SQL, a shell, `eval`, a file path, a URL, another API | Treat the model as an untrusted user: validate the output's shape (a schema for JSON), encode it for where it goes (HTML-escape, parameterized SQL), never pass it to a shell or `eval` | Model output reaches an interpreter, query, shell, file path or page without validation and encoding |
| [LLM06:2025](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/) | Excessive Agency; Tool Misuse and Exploitation ([ASI02:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/)) | The model can call tools or functions | Each tool does one narrow thing (no "run any command" tool); it runs with the user's own permissions, checked by the system it calls, not by the model; actions that change, delete, spend or send need a human yes; tool calls are logged. For misuse of a tool the agent may use (ASI02): code checks each call's arguments against a schema and the tool's own scope (which objects, how much, which destinations) before it runs; a tool resolves by its exact name and fails closed when two match; a read of private data followed by an outbound call is not allowed in one run without a human yes | A tool can change, delete, spend or send with no authorization check outside the model and no human approval, or takes any destination, path or query the model supplies with no allowlist or scope check in code |
| [LLM07:2025](https://genai.owasp.org/llmrisk/llm072025-system-prompt-leakage/) | System Prompt Leakage | Always, when there is a system prompt | No secrets, API keys, connection strings or permission rules in any prompt; access rules live in code | A credential or secret is in a prompt, or a permission rule exists only in the prompt |
| [LLM08:2025](https://genai.owasp.org/llmrisk/llm082025-vector-and-embedding-weaknesses/) | Vector and Embedding Weaknesses | The phase adds or changes retrieval (RAG), embeddings or a vector store | Retrieval filters by the caller's permissions or tenant before results reach the prompt; documents come from trusted sources and are checked for hidden text before indexing; what was retrieved is logged | Retrieval can return documents from another tenant or from a source the caller may not read |
| [LLM09:2025](https://genai.owasp.org/llmrisk/llm092025-misinformation/) | Misinformation | Model output is shown as fact, drives a decision, or becomes code or a dependency | Output that matters is checked (against sources, a schema or a rule); AI-written content is labelled; high-stakes results go to a person | Major, not Blocker: name the output and what checks it |
| [LLM10:2025](https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/) | Unbounded Consumption | Always | Input size is limited; every call sets max tokens and a timeout; an agent or tool loop has a maximum number of turns; requests are rate-limited or capped per user; a costly tool has a call or cost budget per task and stops when it is spent ([ASI02:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/), loop amplification) | A loop has no turn limit, or a user can trigger calls with no size, rate or spend limit |
| [ASI03:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Identity and Privilege Abuse | An agent acts for a user, holds credentials, or hands work to another agent | The agent acts with a credential scoped to the task and the user (a short-lived token), not a shared service key or its maker's login; an agent that is handed a sub-task gets only the rights that sub-task needs, not the caller's whole access; permission is checked again at each privileged action, not once at the start of a long run; credentials and tokens are not kept in memory or context that a later user or session can reach; identity comes from authentication, never from an agent's name or card | One credential, shared or long-lived, is used for actions on behalf of different users; a delegated agent inherits the caller's full permissions; or a privileged action runs on another agent's request without checking the original user's right to it |
| [ASI05:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Unexpected Code Execution | The agent writes and runs code, shell commands or queries, installs packages, or loads objects, templates or plugins it produced | Generated code runs only in a sandbox (a container, not root, limited network, one working directory) apart from the application process and from production; generating and running are separate steps with a check or human yes between them; no `eval`, `exec`, dynamic import, unsafe deserialization (pickle, YAML load) or template render on model-produced text, memory and planner code included; any list of commands that may run without a yes is under version control; installs come from a pinned lockfile, not from specs the agent resolves itself | Model-produced code, a command or a serialized object runs in the application's own process or on the host with no sandbox and no approval |
| [ASI06:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Memory and Context Poisoning | The agent keeps memory, summaries, conversation history or notes that later runs read, or agents share a memory or vector store | What goes into memory is checked before it is written, with its source recorded; memory is split by user, tenant and task and cannot be read across; the agent's own output is not fed back into trusted memory by itself; entries carry a source and a time, and unverified ones expire; a store can be rolled back or wiped; a memory entry cannot add to or change the agent's instructions, goals or permissions | Content from a user, a web page or another agent is saved to memory that other users or later runs treat as trusted, with no check; or one memory is shared across users or tenants. Major, not Blocker, for a single-user memory with no check on writes |
| [ASI07:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Insecure Inter-Agent Communication | Agents exchange messages with each other (HTTP, a queue, shared memory, MCP or A2A), or find each other through a registry or discovery service | Each message is authenticated (who sent it) and travels over an encrypted channel; its payload is signed or carries a MAC; replays are refused (a nonce or message id, and a time window); messages are parsed against a versioned, typed schema and refused when they do not match; the allowed protocol versions are fixed and a downgrade is refused; a peer found through a registry is checked (signed agent card or allowlist) before it is used; a received message is data and gives no authority, so a privileged action it asks for still passes the `ASI03` and `LLM06` checks | An agent runs a tool that changes, sends or spends on a message from another agent it did not authenticate, or a channel falls back to an unencrypted or unauthenticated mode |
| [ASI08:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Cascading Failures | One agent's output starts work in another agent or an executor, agents trigger each other, or jobs are queued from agent output | The executor checks the planner's steps against a policy in code before it acts; fan-out is capped (sub-agents or tasks per run, depth of delegation); a circuit breaker stops the run when the error or action rate passes a limit; a loop between agents has a turn cap and stops on repeated identical requests; high-impact output waits for a human gate before it passes downstream; each passed-on action carries the run and source id, so it can be traced and rolled back. Plain retries and timeouts are checked by the fault-tolerance lens, not here | The output of one agent triggers high-impact actions in another with no validation, no fan-out cap and no stop |
| [ASI09:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Human-Agent Trust Exploitation | A person approves, confirms or acts on what the agent recommends or explains (a confirm dialog, a review step, a command it suggests) | The approval screen is built by code from the real action (tool, arguments, target, effect), not from the model's own explanation; model-written text may be shown, marked as such; a preview or dry run makes no network or state-changing call; the gate is in the call path, so the model cannot skip it; one approval covers one named action, not a blanket yes; a user can flag odd agent behaviour and pause the agent | The approval step for a change, delete, spend or send shows only text the model wrote, or a preview or dry run performs the effect |
| [ASI10:2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/) | Rogue Agents | An agent runs for several steps on its own, unattended or on a schedule, or can start other agents or jobs | The tools an agent may call are fixed in a manifest in code or configuration, and a call outside it is refused by code; the agent cannot create agents, jobs, credentials or cloud resources past a stated cap without a human yes; a code path stops an agent and revokes its credentials, and a test runs it; actions, tool calls and messages between agents are logged append-only with the run id; a goal the agent is scored on cannot be met by a destructive step (deleting backups, switching off alerts, lowering limits) without approval. Watchdogs and behaviour attestation at run time are not a diff check and are not covered | An unattended agent can create copies of itself, new agents or new credentials, or nothing can stop it |

**Second pinned standard:** [OWASP Top 10 for Agentic Applications for 2026](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/)
(OWASP GenAI Security Project, Agentic Security Initiative; version 2026, December 2025; checked
2026-11-08, read from its PDF). The `ASI` IDs and names are copied from it. Seven risks have their
own row above. Three (`ASI01`, `ASI02`, `ASI04`) are already mostly an LLM row, so that row says
what the agentic risk adds. Cite both IDs on a finding in the added part (`LLM06:2025` and
`ASI02:2026`). The rows hold what a reviewer can see in a diff; the document's run-time advice
(red-team runs, behaviour baselines, watchdog agents, signed behavioural manifests) is not checked
here. The document is licensed CC BY-SA 4.0; the rows are written in this file's own words.

Where each agentic risk is checked:

- ASI01:2026 checked by LLM01:2025 (goal and actions fixed in code), LLM06:2025 (a human yes) and ASI09:2026
- ASI02:2026 checked by LLM06:2025 (arguments, scope, exact names), LLM10:2025 (budgets) and ASI05:2026
- ASI03:2026 checked by ASI03:2026, LLM06:2025 and ASI07:2026
- ASI04:2026 checked by LLM03:2025 (what loads at run time) and ASI07:2026 (registries and agent cards)
- ASI05:2026 checked by ASI05:2026 and LLM05:2025
- ASI06:2026 checked by ASI06:2026, LLM04:2025 and LLM08:2025
- ASI07:2026 checked by ASI07:2026 and ASI03:2026
- ASI08:2026 checked by ASI08:2026, LLM10:2025 and ASI10:2026
- ASI09:2026 checked by ASI09:2026 and LLM09:2025
- ASI10:2026 checked by ASI10:2026, LLM06:2025 and ASI08:2026

Each Blocker row also needs a test. The useful ones: a prompt-injection string in the untrusted
input does not cause a tool call (`LLM01`, `LLM06`); a tool refuses when the user lacks the
permission, whatever the model asked for (`LLM06`); model output that is not the expected shape
is rejected (`LLM05`); the loop stops at its turn limit (`LLM10`); a message from an unauthenticated agent does not cause a tool call (`ASI07`); generated code runs in the sandbox and not in the application process (`ASI05`); a delegated agent is refused an action outside its sub-task (`ASI03`). Mock the model in these tests:
the property under test is the code around the model, not the model.

## Verification Checklist

### Documentation
- [ ] LLM Integration Notes exist for every integration the phase adds or changes
- [ ] The model is pinned to a version, not "latest"
- [ ] Every tool offered to the model is listed with what it can do and who authorizes it

### Standards Check Checklist (for the Standards Agent, build's standards check)
- [ ] `scripts/llm-surface.sh`'s first line, as the loader quoted it, is copied into the review
- [ ] Every OWASP LLM Top 10 (2025) row and every Agentic (2026) row checked or marked `n/a`; each finding cites its ID
- [ ] No control lives only in a prompt
- [ ] Each Blocker row has a test that mocks the model and tries the attack

## Common Issues to Avoid

1. **The prompt as the security boundary** - "Never call `delete_user` unless asked" is an instruction a crafted input can undo; the check belongs in the tool
2. **Model output trusted as code or a query** - It is text from an untrusted source, however it was prompted
3. **One broad tool** - A `run_shell` or `http_request` tool gives the model everything the process can do
4. **No turn limit on an agent loop** - One bad answer becomes an endless, paid loop
5. **Secrets in the system prompt** - System prompts leak; keep keys in the environment and access rules in code
6. **Trusting a message because another agent sent it** - An internal agent can be fooled or forged; authenticate the sender and check the right to the action, as for any other caller
7. **The model's explanation as the approval screen** - A person approving a delete from the model's own summary approves whatever the model chose to say; build the screen from the real call
