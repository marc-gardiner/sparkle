# Batched Context Loading

When a dispatch prompt already contains a shared-context block (for example `SYSTEM PATTERNS`,
`NAMING CONVENTIONS`, a task-section excerpt), the subagent uses that inline copy and does not
re-read the source file. The reason: the orchestrator reads each stable, widely needed document
once per command and injects it into every dispatch that needs it, so N agents in a phase do not
each pay a cold read of the same `profile.md`.

Injected blocks belong in the stable prefix of the prompt
(`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`); the variable task data stays last.

## What the build session injects

| Document | Injected into | Source read once from |
|---|---|---|
| `profile.md` (Principles, Testing, Layout) | TDD, Standards, Adversarial Verifier | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print principles,testing,layout --ref <metadata_branch>` |
| `NAMING CONVENTIONS` glossary excerpt | TDD, Standards, Adversarial Verifier | glossary loader (already once-per-command) |

Conditional, task-specific documents (user-journey, `api-*-requirements.md`,
`canonical-taxonomy.md`) are not pre-injected. The agent loads them itself, in one parallel turn,
because whether and which one is needed depends on the task.

Agents in `agents/*.md` are registered: the file is the agent's system prompt, so there is no
"read your methodology" step. Commands dispatch by `subagent_type: "sparkle:<agent>"` and pass
only the variable task context in the prompt. `scripts/agent-registry-guard.sh` fails the build
when an agent is dispatched as `general-purpose`.
