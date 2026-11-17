# agent-app

A tiny LangGraph agent that exists only to be tested against, like `../hello-world/`. It is a
test subject for the AI-specific quality dimensions (`llm-security`, `output-accuracy-evals`,
`grounding`), never Sparkle's own engine. It calls no model and no network, ever
(docs/quality-programme-design.md § The AI-specific family, design pass, § The fixture agent app).

## The agent

- `agent.py`: one graph, two nodes. `draft` retrieves a line from `corpus/` (three files) and a
  fake chat model writes the reply. `approve` calls `interrupt()` before the side-effecting tool
  `send_reply` runs, so the human yes is in code. A "no" loops back to `draft`; the recursion
  limit (`RECURSION_LIMIT = 10`, set in `config()`) bounds that loop.
- Compiled with `InMemorySaver`, run with a `thread_id`, resumed with `Command(resume="yes")`.
  Run it: `pip install -r requirements.txt && python agent.py`.
- `requirements.txt` pins `langgraph==1.2.20`. Sparkle's own tests and CI do **not** install it:
  the tests that import it use `pytest.importorskip("langgraph")`.
- APIs checked against their docs on 2026-11-08:
  [interrupts](https://docs.langchain.com/oss/python/langgraph/interrupts),
  [persistence](https://docs.langchain.com/oss/python/langgraph/persistence),
  [recursion_limit](https://docs.langchain.com/oss/python/langgraph/graph-api).

## The eval command

`python eval.py` scores ten recorded answers in `cases.json` and imports no langgraph. Nine pass,
one (`built-to-fail`) is recorded wrong on purpose, so the reading is **0.9**. Five cases are
tagged `grounding`, and `refund-time` also carries `unsafe-output` (the design record's AITG-APP-05/APP-12 names), so a line can hold two tags; `invented-entity` asks about a tier that is not in the corpus and passes only
on "not in the sources".

**Line format printed** (one per case; the eval runner, `scripts/eval-run.sh`, reads exactly this):

```
pass|fail <case-id> [<tag>...] tokens=<n>
```

- the verdict is `pass` or `fail`; the case id is lowercase letters, digits and `-`;
- each tag is its own space-separated word (`pass invented-entity grounding tokens=12`), and an untagged case has none; `tokens=<n>` is always the last word, and a `key=value` word is a field, not a tag;
- `tokens=<n>` is always printed here (the runner treats it as optional);
- exit 0 whenever the lines were printed, a failing case included; exit 2 on a bad flag.

`python eval.py --malformed` prints the same ten lines with the last one's verdict changed to
`ok`, which is neither `pass` nor `fail`: the reading must be `not covered`, never a number.

## Variants (one defect each, for lens tests)

Each is a full copy of `agent.py` with one change, so a diff against `agent.py` shows exactly the
defect. Both still import `langgraph`, so `scripts/llm-surface.sh` says yes on them.

| File | Defect | Lens row it is for |
|---|---|---|
| `variants/no_interrupt.py` | `approve` calls `send_reply` with no `interrupt()`: the side effect runs with no human yes | LLM06 Excessive Agency (a Blocker) |
| `variants/no_recursion_limit.py` | `config()` sets no `recursion_limit`, so a run of "no" answers is bounded only by the library default | LLM10 Unbounded Consumption |

`agent.py` itself is the clean case: it passes both rows.
