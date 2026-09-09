# benchmark/agent-evals/ — golden-output regression evals for Haiku-tier agents

Answers a narrower question than the rest of `benchmark/`: not *"is this
change cheaper/faster"*, but **"does this specific Haiku-tier agent still do
its one mechanical job correctly?"** — the question raised in the
Haiku-sufficiency analysis this directory implements (ROADMAP.md Phase 68).

## The claim under test

`context/model-selection-strategy.md` assigns Haiku to roughly a dozen
agents on one argument: judgment already happened upstream, so the agent's
own job is lookup + template, with an explicit "no synthesis" contract in
its own file. That's a checkable claim, and it's narrower than "is Haiku as
smart as Sonnet" — it's "does the agent's output match a hand-computable
expected string, on a fixed input, every time." A fixture with a known
manifest and a known set of AUTO-MANAGED blocks has exactly one correct
output; no model judgment is needed to know what that output is, which is
what makes it possible to check with a plain string comparison instead of
an LLM-as-judge.

This is deliberately a script that exits 0/1 grading a live model turn, not
a model grading another model — see `model-selection-strategy.md` Rule 0
("a script that exits 0/1, not a Haiku agent") and the commit-guard
incident it cites (`docs/orchestrator-cost-findings.md`: a Haiku
self-verification agent rubber-stamped its own boolean gate). The same
principle applies one level up here: don't ask a model whether Haiku's
output was correct when the correct output is fully computable in advance.

## Why this, and not the two mechanisms that look like a fit

**Not `claude plugin eval` / the planned `evals/` directory** (ROADMAP
Phase 13's "mechanical wiring smoke test"). Confirmed against the actual
tool before building this: it's gated behind org-level early-access
enablement (not available in this environment), it has no per-agent
isolation — a case drives the plugin through a slash command from a fresh
session, it cannot force-dispatch one named subagent against pre-seeded
fixture files — and it has no deterministic file-content grader, only
`regex` / `tool_used` / `tool_order` / `file_exists` (existence, not
content) / `llm` (a judge) / `baseline`. It's the right tool for "does the
command load and dispatch at all" (Phase 13's actual scope, still open);
it's the wrong tool for "is this literal string correct," which has no
grader that fits without going through an LLM judge — exactly the thing
Rule 0 says not to do for a checkable claim.

**Not `benchmark/`'s lifecycle harness** (`harness.py` / `run_lifecycle`).
That machinery is built around a `/sparkle:task → /sparkle:reflect →
/sparkle:ship` command sequence with DECISION_NEEDED/HALT protocol parsing
— none of the dozen Haiku agents this initiative cares about (c4-code,
c4-annotator, c4-backlink, c4-verifier, the two aggregators,
build-documentation-agent, uat-e2e-spec-writer) are reachable from that
fixture or that command sequence. Rather than duplicate its subprocess
plumbing, this directory **imports `benchmark/harness.py` directly**
(`build_claude_argv`, `_run`, `_clean_subprocess_env`,
`_check_subscription_auth`, `_rmtree`) for the parts that are genuinely
reusable — the argv construction and the fix for `CLAUDE_*` env leaking
into a nested session — and skips the parts that aren't.

## The pattern, demonstrated once

`c4_backlink_eval.py` is the one built-out example: `c4-backlink-agent` was
picked because its methodology (`agents/c4-backlink-agent.md`) is fully
literal — given a manifest, there is exactly one correct AUTO-MANAGED block
body per doc, spelled out step-by-step in the agent's own file. That
made it possible to hand-compute `EXPECTED_BLOCKS` directly from the
methodology rather than guessing at a plausible-looking answer.

1. **Fixture** (`fixtures/c4-backlink/`) — a `.sparkle/c4/` tree with a
   3-row manifest, a context doc, and one doc per layer (code/component/
   container), each carrying an empty AUTO-MANAGED placeholder block *and*
   a `CANARY:DO-NOT-TOUCH` block wrapping unrelated content the agent must
   never edit (the agent's own Critical Rules: "Read-Only Outside
   AUTO-MANAGED Regions").
2. **Dispatch** — `agents/c4-backlink-agent.md` goes in as
   `--append-system-prompt`, `--model haiku`, run against a copy of the
   fixture via a headless `claude -p` turn (reusing `harness.py`'s argv
   builder), given the same Input Context fields the `/sparkle:c4`
   orchestrator would hand it.
3. **Grading** — three deterministic checks, no judge:
   - Every AUTO-MANAGED block equals the literal expected string.
   - Every CANARY block is byte-identical to the original fixture.
   - A second dispatch against the now-linked docs changes nothing
     (the agent's own stated idempotency contract).

Run it:

```bash
python3 benchmark/agent-evals/c4_backlink_eval.py            # haiku (default)
python3 benchmark/agent-evals/c4_backlink_eval.py --model sonnet  # comparison run
python3 benchmark/agent-evals/c4_backlink_eval.py --keep      # inspect .runs/<label>/ after
```

Same cost model as `benchmark/`: consumes your Claude subscription's
usage/rate-limit window, not a metered charge; refuses to run under
`ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN`. **This has not yet been run
against a live model** — the grading logic was self-tested against a
simulated correct output and a simulated corrupted one (both pass/fail as
expected) without spending any quota; the first real dispatch is a
deliberate action for whoever runs this, not something this initiative
does silently on your behalf.

## Extending the pattern to the rest of the Haiku roster

`c4-backlink-agent` was the easiest case: fully literal templating, no
ambiguity in what "correct" means. The others need the same treatment, in
roughly this order of decreasing literalness (easiest fixture-to-expected
mapping first):

| Agent | Fixture shape needed | Notes |
|---|---|---|
| `c4-annotator` | A `architecture.md`/`technology.md` with existing AUTO-MANAGED markers | Same shape as this one — pure block substitution |
| `c4-verifier` | A manifest + a source tree with a deliberate drift (an extra/missing directory) | Expected output is "did it report the drift," closer to a `regex`/exit-status check than a block diff |
| `c4-entity-aggregator`, `c4-glossary-aggregator` | A handful of `c4-code-*.md` docs with `## Entities`/terms sections | Merge logic is deterministic per the agent's own file, but the fixture needs enough entries to exercise the merge, not just pass-through |
| `build-documentation-agent` | A finished phase diff + existing memory docs | More surface area (multiple files), still checkable since it's templating from a reviewed phase, not synthesis |
| `uat-e2e-spec-writer` | A vetted walker telemetry blob | Same "judgment upstream, transcription downstream" shape; the expected spec is computable from the telemetry once its format is fixed |

Each one is its own fixture + `EXPECTED_*` dict + `grade()` — deliberately
not a shared abstraction across agents yet. Three of these exist so far;
generalizing the harness (a shared fixture-stage/dispatch/grade driver
parameterized per agent) is worth doing once there are enough of them that
the duplication actually hurts, not before — see CLAUDE.md's own
"no premature abstraction" guidance.

## What this does and doesn't prove

**Proves, once it's actually run and green:** on this fixture, `haiku` and
whatever `--model` you compare against produce identical output for this
agent's job. That's evidence for the "no synthesis" contract holding on the
case tested — not a guarantee it holds on every manifest shape (multi-
container libraries, orphan code docs, marker-repair paths, and the
"marker errors" branch are exercised by the agent's methodology but not by
this fixture yet).

**Doesn't prove:** anything about the agents where the Haiku assignment
argument doesn't reduce to a literal-template claim in the first place —
there currently aren't any (per the routing table's own reasoning), but if
one is ever added on a judgment-shaped rationale, this pattern is the wrong
tool for it; that case needs `benchmark/`'s comparative lifecycle harness
(ROADMAP Phase 14) once it has a trustworthy baseline, not a golden file.
