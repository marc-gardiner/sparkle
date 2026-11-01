# Model map — Scout's numbers to a task's `model` and `effort`

Scout (`context/scout.md` S3) sets each task's two fields from this page, using the numbers S2
measured and the agent's estimate. The fields name what the agents that implement the task run
at: the TDD and Batch Test agents, once dispatch reads them (ROADMAP.md Phase 89). Every other
agent runs at its own frontmatter, whatever the task. This rule is a written design, reasoned and
not measured (ROADMAP.md § Dropped, "Phase 89's model sweep"). The human can edit either field at
the approval gate (S5).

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
| Long session | `est_context_tokens` > 200000 | Half the default budget (G8). Anthropic says to move agentic coding [to `high` for harder or longer work](https://platform.claude.com/docs/en/build-with-claude/effort) |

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

## Opus at `low` or Sonnet at `high`

Sonnet at `high`, and Scout assigns Opus only at `high`. Opus at `low` pays double per token while
turning down the reasoning the extra price buys, and Anthropic says `low` carries "some capability
reduction". Anthropic's page does not compare the two directly, so this is reasoning, not evidence.
