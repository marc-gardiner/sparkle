# Model map — Scout's numbers to a task's `model` and `effort`

Scout (`context/scout.md § Assign`) sets each task's two fields from this page, using the numbers the measure step
measured and the agent's estimate. The fields name what the agents that implement the task run
at: the TDD agent, in `/sparkle:build`, which
read them with `scripts/task-model.sh`. A task with no graph entry runs at that agent's frontmatter,
which is this page's starting row (`scripts/model-tier-lint.sh`'s `tdd-start-row` check). Every other
agent runs at its own frontmatter, whatever the task. The TDD dispatch's description starts with the two
letters of the model and effort it ends up at (`<me>` in `context/build-steps/tdd.md`, the letters in
`context/model-selection-strategy.md` § Implementation Guidelines). This rule is a written design, reasoned and
not measured. The human can edit either field at
the approval gate (`context/scout.md § Approval`).

## The rule

| Scout's numbers say | `model` | `effort` |
|---|---|---|
| No signal fires | `sonnet` | `medium` |
| One signal fires | `sonnet` | `high` |
| `design_questions` > 0, or two or more signals fire | `opus` | `high` |

| Signal | Fires when | Why |
|---|---|---|
| Many callers | `dependents` >= 10 | A mistake spreads further |
| Callers with no tests | `dependents` > 0 and `covering_tests` = 0 | Nothing would catch a break in existing code. New files have no callers, so they stay clear of this |
| Long session | `est_context_tokens` > 200000 | Half the default budget (the gate's `budget` check). Anthropic says to move agentic coding [to `high` for harder or longer work](https://platform.claude.com/docs/en/build-with-claude/effort) |

The 10 and the 200000 are judgment. File count is left out because more than 3 files already keeps
`spec` (`context/scout.md` § Steps), and the budget gate already limits size.

## Why each line

- **`sonnet` at `medium` is the start.** It is what the TDD agent's frontmatter already says, and
  Anthropic's starting point for well-specified agentic coding on Sonnet 5.5.
- **`high` is the first raise, on the same model.** The price per token stays the same and the
  model reasons more, which is the cheapest answer to one sign of risk.
- **`opus` needs a design question or two signals.** A wrong design costs every task after it, and
  two signals together mean a hard task with little to catch a mistake.
- **`high` is the ceiling.** Anthropic describes `xhigh` as for work over 30 minutes with token
  budgets in the millions, and a task here is capped at the budget above. For Sonnet 5.5 it says to
  use `xhigh` only where evals show a quality gain, and Sparkle has no such evals. `xhigh` stays
  legal for a human to set by hand (`taxonomy://SCOUT_TASK_FIELDS`).
- **Haiku runs no task.** It is outside the closed set: scoring on cost alone ends there, and that
  was the trap of the complexity levels.

## The cascade

Choose the model up front; Sonnet-then-Opus is a rescue, not a plan. Opus costs 2× Sonnet
(`context/model-selection-strategy.md` § Current prices), and each switch loses the warm cache,
because caches are kept per model. If Sonnet fixes an easy task in one try, the cascade saves about
one Sonnet iteration. On a hard task it wastes three, plus the cold start. So it pays only if fewer
than about 1 task in 4 is hard. That is arithmetic on assumed iteration counts. Scout has now read
the code, so difficulty is no longer unknown at dispatch.

The rescue stays: one way, Sonnet to Opus, when the agent's hypotheses run out or the root cause is
outside its writable scope. Running out of hypotheses is the trigger, in place of an iteration
count.

## The rescue

An agent cannot change its own model, so the caller runs the rescue: the `/sparkle:build` session, or
`/sparkle:build`. It applies when the TDD agent escalates with the
trigger `hypotheses exhausted` or `root cause outside your scope`, and it runs at most once per
fix loop.

| The escalation | What happens |
|---|---|
| The agent ran on `opus`, or this loop was already rescued | The human decides |
| The loop has no fix left (`scripts/investigation-guard.sh`'s `ceiling` check) | The human decides |
| `root cause outside your scope`, and the file is not in the task's graph `files` | The human decides: the task is bigger than Scout measured, so it may need a re-scout |
| `root cause outside your scope`, and the file is in the task's graph `files` | Re-dispatch at `opus` and `high`, with that file added to what it may change |
| `hypotheses exhausted` | Re-dispatch at `opus` and `high` |

The re-dispatch is the same agent, with its iteration logs on disk to read. It numbers its logs on
from the highest one already there. The logs keep counting, so a rescue adds no fixes: the `ceiling` check's ceilings
stay as they are. Run the investigation guard on its return as usual. A same-failure recurrence
(the `same-failure` check), and every other trigger, goes to the human with no rescue.

Whenever a fix loop ends with the human deciding, the hand-off says in one sentence what the failed
fixes assumed in common. A bug that survives several fix rounds usually has a wrong assumption
underneath it that every round shared, so naming it gives the human the next thing to question.

## Opus at `low` or Sonnet at `high`

Sonnet at `high`, and Scout assigns Opus only at `high`. Opus at `low` pays double per token while
turning down the reasoning the extra price buys, and Anthropic says `low` carries "some capability
reduction". Anthropic's page does not compare the two directly, so this is reasoning, not evidence.

## When the user's settings override the fields

A warning, never a stop: `scripts/task-model.sh` says what was recommended and carries on. It sees
the two settings that beat a value passed on the dispatch. Both are environment variables, and
Claude Code's [subagent docs](https://code.claude.com/docs/en/sub-agents) give the order:

- **`CLAUDE_CODE_EFFORT_LEVEL`** beats a per-call `effort` (§ Choose an effort level).
- **`CLAUDE_CODE_SUBAGENT_MODEL_FORCE`** makes Claude Code ignore a per-call `model` (§ Run every
  subagent on one model). `CLAUDE_CODE_SUBAGENT_MODEL` alone ranks below a per-call `model` since
  v2.1.251, so it overrides nothing here (§ Choose a model).

It cannot see these, so they pass with no warning from Sparkle:

- `availableModels` and `deniedModels`. Claude Code substitutes another model, and in an interactive
  session shows its own warning ([§ Choose a model](https://code.claude.com/docs/en/sub-agents)).
- A `maxEffortLevel` cap ([Model configuration](https://code.claude.com/docs/en/model-config)).
- A mod's `agent.spawn` hook, which replaces the per-call `model`.
- What an alias means on a provider: `sonnet` is Sonnet 4.5 on Amazon Bedrock
  ([Available models](https://code.claude.com/docs/en/model-config)).

Claude Code's `/tasks` names the model and effort a running subagent has, for a human checking by hand.
