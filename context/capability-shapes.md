# Capability Shapes — what each agent *does*, independent of who calls it

**Read this when**: adding an agent, or asking whether two agents do the same kind of work.
**Generated from**: nothing — this file is the one judgment in the capability map. Everything
else (`bash scripts/agent-registry-guard.sh --map`) is derived from the live roster.

Sparkle's agents are filed alphabetically in one flat directory and named after the command
that first needed them. That naming answers *who calls this* and nothing else, so two agents
doing identical work under two command prefixes look like two unrelated files. A command →
agent map would redraw the same tree: it is `ls` with arrows.

This file keys agents on **capability shape** instead — the kind of work, not the caller. The
owning command becomes a column in the generated map rather than the organising principle.

`scripts/agent-registry-guard.sh --map` reads the assignment block below, joins it against the
live `agents/*.md` roster, and fails if the two disagree — so an agent cannot be added without
being classified, and a row cannot outlive the agent it names. The shapes are a judgment; the
map is not.

---

## capability://SHAPES

Six shapes, closed. The test a shape has to pass: **two agents sharing a shape are a
plausible merge**, and two agents in different shapes are not. A vocabulary that fails that
test is grouping by topic, not by capability.

| Shape | What it does | What makes it distinct |
|---|---|---|
| `walk` | Drives a live, running system step by step and records what it observed | The only shape whose input is a **runtime**, not a file |
| `extract` | Reads a corpus it does not control — a source tree, the web, official docs — and emits structured, graded facts | One input domain in, one artifact out; no merging |
| `aggregate` | Fan-in: reads many sibling artifacts and merges them into one | Its inputs are *other agents' outputs* |
| `author` | Writes a new artifact from context and judgment | No corpus to extract from and no siblings to merge — the content did not exist anywhere first |
| `verify` | Re-derives a claim independently and returns a verdict | Changes nothing it inspects; the output is a judgment about work already done |
| `mutate` | Changes the repository — source, tests, docs at declared markers, or the working tree | The only shape that writes **outside `.sparkle/`** |

ALLOWED SHAPES (exact strings, case-sensitive):

```
walk
extract
aggregate
author
verify
mutate
```

The review that opened this work (`ROADMAP.md` Phase 58, now in `CHANGELOG.md`) proposed five
candidates — walk, extract, aggregate, author, verify — and asked for them to be confirmed
against the real roster rather than assumed. Confirming them added two: `mutate` and
`orchestrate`. Ten agents then wrote to the repository or dispatched other agents (today five
write to it and none dispatch), and neither of
those is *authoring an artifact from evidence*; filing them under `author` would have hidden
the one distinction with a security consequence, which is the shape that touches source code.

`orchestrate` was dropped in v16.4.0, when its last member, `build-orchestrator-agent`, was
folded into `/sparkle:build` (`CHANGELOG.md` 16.4.0). **With
it gone, no Sparkle agent holds `Task` (or `Agent`), so no agent can dispatch another: only a
command's session dispatches** — for the research and design agents, `/sparkle:spec`'s stages
(`context/spec/research.md`, `context/spec/design-options.md`). `tests/scripts/agent-registry-guard.test.sh` pins both halves:
the shipped map has no `orchestrate` heading, and every agent lists its tools without `Task` or
`Agent`. Bringing the shape back means reopening that property on purpose.

---

## capability://AGENT_SHAPES

One row per agent in `agents/`. Adding an agent without adding a row here fails
`--map`; a row naming an agent that no longer exists fails it the same way.

AGENT SHAPES (agent -> shape):

```
build-adversarial-verifier-agent  mutate
build-documentation-agent         mutate
build-standards-agent             verify
build-tdd-agent                   mutate
build-verifier-agent              verify
c4-annotator-agent                mutate
c4-backlink-agent                 mutate
c4-code-agent                     extract
c4-component-agent                aggregate
c4-container-agent                aggregate
c4-context-agent                  aggregate
c4-entity-aggregator-agent        aggregate
c4-glossary-aggregator-agent      aggregate
c4-verifier-agent                 verify
design-algorithm-agent            author
design-architecture-agent         author
design-uiux-agent                 author
design-user-journey-agent         author
reflection-agent                  author
research-academic-research        extract
research-adversarial-agent        verify
research-codebase                 extract
research-deep-research-agent      extract
research-docs                     extract
research-first-principles-review  verify
research-framing-agent            author
research-oss-production           extract
research-practitioner-discourse   extract
research-synthesis-agent          aggregate
scout-agent                       extract
spec-writer-agent                 author
e2e-spec-writer-agent         author
e2e-synthesizer-agent             aggregate
ux-walker-agent               walk
e2e-walker-agent                  walk
```

---

## Half-fits

An agent that half-fits a shape is a finding about the vocabulary, recorded rather than
rounded off. Five, as classified above:

- **`build-documentation-agent` — filed `mutate`, half `author`.** It writes inline comments
  into source *and* authors Sparkle docs. Filed under the wider capability: writing to source
  is what constrains its tool grant, and a reader checking "which agents can touch code" must
  find it.
- **`research-framing-agent` — filed `author`, but a router.** Its artifact is a routing
  decision (which lanes activate), not a document about the problem. It is the only agent
  whose output changes which other agents run without itself dispatching them. (It was
  "half `orchestrate`" until that shape was dropped in v16.4.0.)
- **`c4-annotator-agent` and `c4-backlink-agent` — filed `mutate`, but the narrowest kind.**
  They edit only between declared markers, only in `.sparkle/` docs, and never touch source —
  the one pair in `mutate` that the shape's own distinguishing clause ("writes outside
  `.sparkle/`") does not describe.
- **`build-adversarial-verifier-agent` — filed `mutate`, half `verify`.** Its *output* is an
  evidence bundle a gate consumes (adversarial verification's check, build Step 8b), which is `verify`'s job. But it
  executes code, drives a mutation tool over source, and writes adversarial tests into the
  tree to get there — so it needs `Write`/`Edit`/`Bash` on source, the grant `mutate` exists
  to keep visible. Filing it `verify` beside `research-adversarial-agent` (which only writes
  its own report) would hide that.
- **`e2e-spec-writer-agent` — filed `author`, but declares itself "structured templating".**
  Shape-wise it authors; economically it fills in a form, which is why it runs at Haiku beside
  Opus-tier siblings in the same shape. `author` does not distinguish generation from
  templating, and the model column in `--map` is currently the only place that shows.
