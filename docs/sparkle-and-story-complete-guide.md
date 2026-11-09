# Sparkle and Story Complete — User Guide

**Covers:** Sparkle 19.29.0 (Claude Code plugin) · Story Complete engine 0.5.0, schema 1.21
**Updated:** 2026-11-05 for Sparkle; the Story Complete parts as of 2026-11-03

This guide explains the main features of both tools, how to set each one up, how to use them together, and where each one stops. Where something is planned but not built, it says so.

---

## Table of Contents

**Part 1 — The Big Picture**
1. [Two tools, one loop](#1-two-tools-one-loop)

**Part 2 — Story Complete (the spec)**
2. [What Story Complete is](#2-what-story-complete-is)
3. [Install and set up](#3-install-and-set-up-story-complete)
4. [Node types: the building blocks](#4-node-types-the-building-blocks)
5. [Anatomy of a scene](#5-anatomy-of-a-scene)
6. [Connections: how nodes link](#6-connections-how-nodes-link)
7. [The validator: four passes](#7-the-validator-four-passes)
8. [Command reference](#8-story-complete-command-reference)
9. [Authoring workflow and contradictions](#9-authoring-workflow-and-contradictions)
10. [Ratification and renaming](#10-ratification-and-renaming)
11. [Guarding a spec repo: hooks and merge gate](#11-guarding-a-spec-repo-hooks-and-merge-gate)
12. [The MCP server and the Claude plugin](#12-the-mcp-server-and-the-claude-plugin)
13. [Handing the spec to builders](#13-handing-the-spec-to-builders)
14. [Continuity: checking tests against the spec](#14-continuity-checking-tests-against-the-spec)
15. [Reference universes, licensing, and what is not built](#15-reference-universes-licensing-and-what-is-not-built)

**Part 3 — Sparkle (the build process)**
16. [What Sparkle is](#16-what-sparkle-is)
17. [Install and set up a project](#17-install-and-set-up-sparkle)
18. [Scout, steps and the workflow](#18-scout-steps-and-the-workflow)
19. [Command reference, one by one](#19-sparkle-command-reference)
20. [Inside `/sparkle:build`](#20-inside-sparklebuild)
21. [The trust package](#21-the-trust-package)
22. [The `.sparkle/` folder, branches, and where files land](#22-the-sparkle-folder-branches-and-where-files-land)
23. [Agent rules and continuous learning](#23-agent-rules-and-continuous-learning)
24. [Safety nets: hooks and gate scripts](#24-safety-nets-hooks-and-gate-scripts)
25. [Subagents and model tiers](#25-subagents-and-model-tiers)
26. [Configuration reference](#26-configuration-reference)

**Part 4 — Using Them Together**
27. [The Story Complete gate in Sparkle](#27-the-story-complete-gate-in-sparkle)
28. [A worked example, start to finish](#28-a-worked-example-start-to-finish)

**Part 5 — Reference**
29. [Troubleshooting](#29-troubleshooting)
30. [Honest limits and what is planned](#30-honest-limits-and-what-is-planned)
31. [Glossary](#31-glossary)
32. [Cheat sheet](#32-cheat-sheet)

---

# Part 1 — The Big Picture

## 1. Two tools, one loop

Two separate products, each fixing one weakness of AI-assisted software work.

| | **Story Complete** | **Sparkle** |
|---|---|---|
| **What it is** | A way to write down what your product must do, as a graph of stories, plus a validator that checks the graph | A Claude Code plugin that runs the build: spec, test first, code, verify, close |
| **Weakness it fixes** | A spec in prose can hide gaps and contradictions. Nobody can check it by machine | An AI that builds without a process forgets decisions, skips tests, and leaves no evidence |
| **Where it lives** | A Python package (`nsm-validate` and friends) plus markdown files in your spec repo | A plugin installed into Claude Code, plus a `.sparkle/` folder in your project |
| **Who runs it** | Spec authors (often product managers working with Claude) | Developers (and anyone driving Claude Code to build) |
| **Needs the other?** | No | No |

**How they fit together.** Sparkle's own gates check that tests pass, the build works, and lint is clean. Without Story Complete, nothing checks that you built *the thing that was specified*. Story Complete supplies a spec the machine can check. Sparkle then refuses to build on a spec that is broken.

```
 STORY COMPLETE (what must be true)           SPARKLE (how work moves)
 ┌──────────────────────────────┐             ┌──────────────────────────────┐
 │ universe/  (markdown nodes)  │             │ spec -> build -> verify ->   │
 │        │                     │             │ close                        │
 │        ▼                     │             │        │                     │
 │ nsm-validate  (4 passes)     │◄────────────┤ each phase runs nsm-validate │
 │        │                     │  "is the    │ before every commit          │
 │        ▼                     │   spec      │                              │
 │ PASS / FAIL / ERROR          │   valid?"   │ blocks on FAIL or ERROR      │
 └──────────────────────────────┘             └──────────────────────────────┘
```

**The design rule: layer, don't merge.** They stay two products. The universe holds *what must be true*. Sparkle holds *how the work moves*. A Sparkle phase never becomes a Story Complete node. Test commands and framework details live in Sparkle's project config, never in a universe. (Design record: `docs/story-complete-integration-design.md`.)

**Three ways to use them:**

| You want… | Use… |
|---|---|
| A disciplined build process for any project | Sparkle alone (Part 3) |
| A machine-checked spec, built by whatever tool you like | Story Complete alone (Part 2) |
| Builds that refuse to run on a broken spec | Both (Part 4) |

> **Reading order.** New to both? Read Part 1, skim Part 2, read Part 3, then Part 4. Only need one tool? Jump to its part. Already know what you need? Section 32 is a cheat sheet.

---

# Part 2 — Story Complete (the spec)

## 2. What Story Complete is

Story Complete is a **system ontology tool for product teams**. You describe how your product works as a graph: characters, locations, objects, scenes, stories, and rules, joined by typed links. A validator then checks that graph for gaps and contradictions — before a line of code exists.

### The core idea

A user story says: *"As a character, in a context, I want to do something so that an outcome occurs."* Story Complete takes that literally. Every part of the spec is a story element, written as a markdown file.

**The test of a good spec:** if you cannot tell a coherent story about how your product works, the spec has a gap.

### The Narrative State Machine

The graph works like a state machine:

| Story word | State machine word | What it means |
|---|---|---|
| Scene | A transition | One step: a character does one thing |
| `preconditions` | A guard | What must already be true for this scene to happen |
| `world_change` | The transition's output | What is true after the scene that was not true before |
| Story | A path through the machine | An ordered journey of scenes |
| Orphaned scene | Dead code | A scene no path can reach |
| `contradicts` link | A failing test | Two scenes that cannot both be true |

The validator is the compiler. A scene whose precondition nothing produces is a type error.

### Why stories instead of documents

| Prose spec problem | Story Complete's answer |
|---|---|
| Acceptance criteria drift away from the feature | Acceptance criteria *are* the scene's expected outcomes. No separate document |
| Personas ignored when decisions are made | Characters are written in depth, so you can answer "what would they do?" |
| Non-functional requirements treated as footnotes | They become **rules**, declared once and linked to the scenes they govern |
| Nobody reads the spec | It is written as a story, so people read it |
| Hand-offs lose context ("where? who?") | **Locations** are first-class nodes |

### The five principles that shape everything

1. **The spec is the test.** The scene is the fixture. Expected outcomes are the assertions. No second document.
2. **Human gates only for real design decisions.** If a script can settle it, a script settles it. Humans review contradictions and deliberate overrides.
3. **The file is the context.** Design reasoning goes in the node's `decision_log`, not a hand-off doc.
4. **The main risk is building the wrong thing faster.** The validator exists to make sure the work AI speeds up is the right work.
5. **Reachability and contradiction are spec questions.** Tests answer "does it work?". The graph answers "does the product make sense?".

### The determinism boundary

Everything the validator does is **deterministic**: same input, same result, no AI call, no network. The only AI-touching parts are named **reasoning modules**, registered in `nsm/meta.reasoning-modules.yaml`. They run only when you ask, never block a merge, and use a fixed prompt.

```
 DETERMINISTIC (never calls an AI)         REASONING (bounded, on request)
 ────────────────────────────────          ───────────────────────────────
 Parse markdown and JSON headers           Narrative coherence review
 Resolve links between nodes               Character consistency review
 Check connection types                    Contradiction explanation
 Find coverage gaps                        Stakeholder summaries
 Check rule compliance                     Adversarial scene ideas
 Flag contradictions
 Resolve {{variables}}
```

**Why this matters:** an AI will drift back to its own habits over any instruction you give it. Story Complete does not try to win by asking harder. It makes the graph the authority: if generated work overrides the spec, a deterministic check catches it. The project calls this *persuasion → enforcement*.

---

## 3. Install and set up Story Complete

**You need:** Python 3.11 or newer (the engine reads `.story-complete.toml` with `tomllib`, which only exists from 3.11), Git, and Claude Code. The validator needs only the Python standard library plus PyYAML. No Docker, no service, no network.

### Two ways to run it

| Mode | When | How |
|---|---|---|
| **A. Work on the engine itself** | You are changing Story Complete | Clone the repo, `pip install -r requirements.txt`, run `python nsm/validate.py` |
| **B. Govern a separate spec repo** | You are *using* it (most people) | Install the engine once, user-level, with `pipx` |

### Mode B: install the engine

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@v0.5.0"
nsm-validate --help        # must work from any folder
```

Three rules:

- **Use `pipx`.** Git hooks and Claude Code run with no virtual environment active. `pipx` puts the commands on your PATH.
- **Do not use `pip install --user` on Windows.** It installs to `AppData\Roaming\Python\...\Scripts`, which is usually not on PATH. The install "succeeds" and then nothing can find `nsm-validate`.
- **Pin the version** (`@v0.5.0`). If your machine and CI run different engine versions, a node can pass locally and fail at the merge gate, and you cannot tell which run is telling the truth.

This gives you these commands:

| Command | Purpose |
|---|---|
| `nsm-validate` | Run the four validation passes |
| `nsm-context` | Print the resolved universe root; export authoring context; generate the authoring guide |
| `nsm-serialize` | Turn a universe into JSON, with views for different readers |
| `nsm-ratify` | Record (or revoke) a human approval on a node |
| `nsm-rename` | Rename a node and every reference to it |
| `nsm-mcp` | The MCP server (needs `pip install 'story-complete[mcp]'`) |

### Lay out the spec repo

```
your-spec-repo/
├── universes/
│   └── your-product/
│       ├── universe.your-product.md    # governance node (genre, assertions)
│       ├── canonical-glossary.yaml     # approved terms
│       ├── valid-tags.yaml             # approved tags
│       ├── characters/  locations/  objects/
│       ├── scenes/      stories/    rules/
│       ├── conditions/  arcs/       eval_results/
├── .story-complete.toml                # only if your root is not `universes/`
├── CLAUDE.md                           # from templates/spec-repo-CLAUDE.md
├── .claude/hooks/validate_node.py      # editor hook (section 11)
└── .git/hooks/pre-commit               # pre-commit hook (section 11)
```

**The folder structure is the ontology.** Each folder holds exactly one node type, so anyone opening a folder knows what kind of node they are reading.

### If your universes are not in `universes/`

You do not have to move anything. Declare the root in `.story-complete.toml` at the repo root:

```toml
universes_root = "universe"     # relative to this file; may be nested, e.g. "spec/universes"
```

Commit this file. An untracked config means CI resolves a different root than you do.

Check what the engine resolved:

```bash
nsm-context root          # prints the root, or exits 1 with the reason
```

**A declared root that does not exist is a hard failure, never a fallback.** If you misspell `universe` as `univrse`, the engine exits non-zero and says so. It will not quietly validate `universes/` instead. A validator that silently checks nothing is worse than none, because you trust it. Only the root is configurable. Below it, the layout is fixed.

---

## 4. Node types: the building blocks

Every node is one markdown file named `{prefix}.{kebab-case-name}.md`.

| Prefix | Folder | What it is |
|---|---|---|
| `character.` | `characters/` | Who inhabits the world: a user, stakeholder, or system actor |
| `location.` | `locations/` | Where an interaction happens — a context or system state, **not a screen** |
| `object.` | `objects/` | A capability the product offers (replaces a feature PRD) |
| `scene.` | `scenes/` | One interaction: one character, one location, one object, one outcome |
| `story.` | `stories/` | An ordered sequence of scenes: one user journey |
| `arc.` | `arcs/` | A sequence of stories (an epic). Optional |
| `rule.` | `rules/` | A constraint true everywhere (replaces non-functional requirements) |
| `condition.` | `conditions/` | A named, reusable world state: a true/false statement |
| `eval_result.` | `eval_results/` | An immutable record of one evaluation run |
| `universe.` | universe root | Governance node: genre and universe-level assertions |
| `module.` | `nsm/` | A registered, bounded AI reasoning call |
| `meta.` | `nsm/` | System-level governance (schema, vocabularies) |

**Statuses** on every node: `stub` (placeholder), `draft`, `active`, `deprecated`.

### Reading each type

- **Character.** A person, not a persona card. Carries backstory, how they read what they see, their specific fears, and an *anti-character* (who they are **not**, to stop scope creep). The test: a designer facing a hard choice should be able to read the file and know the answer.
- **Location.** What is present here, how you arrive, how you leave, and the mood. Two screens in one system state are one location. One screen in two system states is two locations.
- **Object.** One capability, one responsibility. An object that does two things produces confusing scenes. It lists what it depends on. Every object needs at least one scene that uses it.
- **Rule.** A measurable claim (for example "p95 latency under 2000 ms"), what happens if it is broken, and what the system does about it. Rules point at the objects they govern with `applies_to`. **Objects never carry their own thresholds.** A constraint declared inside the thing it constrains is just another field, not an invariant.
- **Condition.** Use it when the same state is a precondition for more than one scene. It declares what makes it true (`satisfied_by`) and, optionally, what breaks it (`violated_by`). One-off guards can stay as plain text inside a scene.
- **Eval result.** Never edited after it is written. A new run makes a new node, named `eval_result.{scene-id}-{YYYY-MM-DD}-{run-index}`.

### What a node file looks like

A JSON block in a fenced code block comes first. Everything after it is prose for humans.

````markdown
```json
{
  "id": "scene.first-match-encounter",
  "type": "scene",
  "version": "1.0",
  "status": "draft",
  "primary_character": "character.returning-student",
  "location": "location.job-results-page",
  "object": "object.job-matching",
  "connections": {
    "follows_from": ["scene.profile-completion"],
    "rules_in_effect": ["rule.response-latency"]
  }
}
```

# Scene: The First Match Encounter

[Narrative prose begins here...]
````

**Never guess a schema from an example file.** It may be older than the schema. Read `nsm/meta.schema.yaml` and `nsm/meta.connection-types.yaml`, or the generated field reference `docs/AUTHORING-GUIDE.generated.md` (which is rebuilt from the schema and fails CI if stale).

### Variable injection

Prose can pull values from linked nodes with `{{scope.field.path}}` so a fact lives in one place:

| Token | Resolves from |
|---|---|
| `{{self.*}}` | This node's own JSON header |
| `{{character.*}}` | The character named in the header |
| `{{location.*}}` | The location named in the header |
| `{{object.*}}` | The object named in the header |
| `{{preconditions.N.*}}` | The Nth entry in `preconditions` |
| `{{connections.*}}` | This node's `connections` block |

More scopes can be declared in `context_refs`. **An unresolved variable blocks the merge.**

### Governance files in each universe

| File | Purpose |
|---|---|
| `canonical-glossary.yaml` | Maps approved terms to node IDs and aliases. Stops vocabulary drift. Add a term here before using it in prose |
| `valid-tags.yaml` | The only tags allowed in this universe. A tag not listed here fails validation |

---

## 5. Anatomy of a scene

The scene is the atom of Story Complete, and it **is** the test. Five prose sections carry the content:

| Section | What goes here | Plays the role of |
|---|---|---|
| `## Setup` | The character's state entering the scene | The test fixture |
| `## Interaction` | What happens | The steps |
| `## Expected Outcomes` | What success looks like | The assertions |
| `## When It Goes Wrong` | Realistic failures specific to *this* interaction | The edge-case suite |
| `## World Change` | What is different afterwards (open and close paths) | The postcondition |

### Key header fields

```
  PRECONDITIONS            WORLD CHANGE             EXPECTED OUTCOMES
  (must be true before)    (true afterwards)        (what success means)
        │                        │                         │
        ▼                        ▼                         ▼
   guard ──────► [ SCENE ] ──────► output           ids like scene.x/o1
        ▲                        │
        │                        └──► feeds the NEXT scene's preconditions
        └─ must be produced by an EARLIER scene in a story containing this one
```

| Field | What it does |
|---|---|
| `preconditions` | What must hold. Three forms: a typed `{source, outcome}` pair naming a real outcome of an earlier scene; the ID of a `condition.` node; or an inline text guard |
| `world_change[]` | Each entry has an `id`, a description, and optionally `outcome_type` (`signal`, `explanation`, `state-change`, `verification`) and `sets` (keys it assigns values to) |
| `expected_outcomes[]` | Each has a stable ID `{scene-id}/o{n}` and prose. These are the acceptance criteria. **Every outcome is load-bearing.** There is no "minor" tier to skip |
| `character_gate` | A condition on a character *attribute* (for example `profile_completeness_score < 0.5`) that restricts who can enter. Never reference a character ID |
| `coverage_role` | What the scene proves: `happy-path`, `adversarial`, `edge-case`, `discovery`, `decision` |
| `scene_type` | Structural position: `threshold`, `standard`, `interlude`, `resolution` |
| `pass_threshold` | Share of outcomes that must pass for the scene to count as passing |
| `character_state` / `character_state_after` | The character's inner state entering and leaving (emotion from a fixed vocabulary, expectation, fear). If one is set, the other is required |
| `rules_in_effect` | Rules that govern this scene (in `connections`) |

### A real excerpt

From the shipped `plausible` universe (a small analytics product):

```json
{
  "id": "scene.embed-tracking-script",
  "type": "scene",
  "status": "active",
  "primary_character": "character.indie-dev",
  "location": "location.embed-config",
  "object": "object.analytics-tracker",
  "scene_type": "threshold",
  "pass_threshold": 1.0,
  "preconditions": [
    { "condition": "character has a Plausible account or self-hosted instance" },
    { "condition": "location.embed-config.system_state.script_installed == false" }
  ],
  "world_change": [
    { "id": "script-installed",
      "description": "tracking script tag is deployed on the target site; analytics pipeline is active",
      "outcome_type": "state-change" }
  ],
  "expected_outcomes": [
    { "id": "scene.embed-tracking-script/o1",
      "outcome": "The script tag is present on the target site — verifiable by viewing source." }
  ]
}
```

### The five questions

Before a scene exists, you must be able to answer all five. If you cannot, you have a *step inside* a scene.

1. **Who, where, what?** One character, one location, one object. Two objects means two scenes.
2. **What must already be true?** Look up an outcome that an earlier scene actually declares. Do not infer it from prose.
3. **What does success look like?** The expected outcomes. This is the only place acceptance criteria may come from.
4. **How does it go wrong?** Specific to this interaction. Not "the server is down".
5. **What changed?** The world change. A scene that changes nothing is not a state transition.

### Stories and arcs

A **story** lists its scenes in order, plus `entry_conditions`, cumulative `world_effects`, and a `story_type` (for example `onboarding`, `core-journey`, `recovery`, `adversarial`). Optional fields worth knowing:

- `decision_log` — where design reasoning lives. Expected when you keep a story that trips a quality warning, or when one story depends on another.
- `emotional_arc` — one entry per scene naming the *inner* beat (a feeling or decision, not plot).
- `milestone` — which release the node belongs to (see `--as-of`, section 8).

**Keep the graph flat.** When a journey could branch many ways, prefer a `condition.` node that records a world state over paths that multiply. The shipped example is a tarot reading in the `curse-of-strahd` universe: one story sets "artifact location known", and later stories use that condition as a precondition instead of branching N×M ways.

### The universe node

`universe.<name>.md` declares the **genre** (required, from a fixed list) and optional **assertions** that Pass 4 checks. Assertion types: `all_reference`, `field_unique`, `field_ordered`, `outcome_exists`, `outcome_absent`, `mutual_exclusion`, `complete_cluster`.

---

## 6. Connections: how nodes link

Connections go in each node's `connections` block. They are *typed claims*, not tags. The graph is made of them.

| Connection | What you are claiming | Validator behaviour |
|---|---|---|
| `follows_from` | This cannot happen unless the other did. The backbone of the plot | A circular chain is **blocking** |
| `leads_to` | The inverse, declared from the enabling side. Informational | — |
| `contrasts_with` | Same situation, different outcome. A deliberate design boundary | Both nodes must share at least two of character, location, object |
| `contradicts` | Their expected outcomes cannot both be true | **Both nodes are merge-blocked** until resolved |
| `runs_parallel_to` | Simultaneous. Signals possible shared-state conflict | May not appear alongside `follows_from` for the same pair |
| `shares_character` / `shares_location` / `shares_object` | Same entity appears elsewhere | — |
| `foreshadows` | Planned but not authored yet | The target need not exist. Replace it once the target is written |
| `rules_in_effect` | Which rules govern this scene | More than two on one scene triggers a SPIDR signal |
| `satisfied_by` | Which scenes make this `condition.` true | The validator checks the condition can be reached |
| `violated_by` | Which scenes make it false | Optional |

**A contradiction is the system working.** It shows a decision nobody has made. Making it visible forces the decision. (How to clear one: section 9.)

---

## 7. The validator: four passes

`nsm-validate` runs four passes in order. All are deterministic.

```
 universe/ markdown
        │
        ▼
 ┌────────────────────┐  fail ──► stop, report
 │ PASS 1  Schema     │  Is each JSON header valid? Required fields present?
 └─────────┬──────────┘  Values from the allowed lists? Ids match their prefix?
           ▼
 ┌────────────────────┐  fail ──► skip Pass 3, report
 │ PASS 2  References │  Does every link point at a real node?
 └─────────┬──────────┘  Do {{variables}} resolve?
           ▼
 ┌────────────────────┐
 │ PASS 3  Semantic   │  Preconditions reachable? No cycles? Coverage?
 │         graph      │  INVEST + SPIDR quality gates, narrative checks
 └─────────┬──────────┘
           ▼
 ┌────────────────────┐  runs whenever Pass 2 did not fail
 │ PASS 4  Universe   │  Evaluates the universe node's assertions
 │         assertions │  against the live nodes
 └─────────┬──────────┘
           ▼
   Overall: PASS / WARN / FAIL
```

### Severity vocabulary

| Level | Meaning | What you do |
|---|---|---|
| **BLOCK** | The spec is wrong. No override exists | Fix it. It is almost always telling you something true |
| **WARN** | A question | Answer it: fix it, or record why you are keeping it |
| **INFORM** | Context | Read it. Do not chase it |

**Exit codes:** `0` = pass (warnings do not fail the run), `1` = a universe failed validation, `2` = the engine could not resolve the root or could not tell you anything trustworthy.

A broken file is never invisible: a file named like a node (`scene.foo.md`) whose header will not parse is a blocking failure that names the file. Only files with non-node names, like `README.md`, are ignored.

### What Pass 1 checks (schema)

Valid JSON header; required fields per node type; `id` matches the type prefix; status and every controlled vocabulary value is allowed (the engine enforces *every* declared vocabulary — a list that is declared but not checked is treated as a bug); a scene precondition's `outcome` is a real non-blank string; tags come from `valid-tags.yaml`; character provenance fields exist (warn if missing).

### What Pass 3 checks (semantic graph)

| Check | What it catches |
|---|---|
| **Precondition satisfiability** | A scene whose precondition no earlier scene produces. That scene can never happen |
| **Acyclic `follows_from`** | Two scenes each claiming to depend on the other |
| **Coverage** | Object with no scene (blocking). Character in no story, rule used by no scene, object with no adversarial scene (warnings) |
| **Condition reachability** | A condition whose `satisfied_by` lists only stub, draft, or deprecated scenes |
| **Implicit contradictions** | Two scenes assign the same `world_change[].sets` key different values with no `contradicts` link |
| **Deprecation burn-down** | Active nodes still pointing at a deprecated one |
| **Narrative frameworks** | Story-structure checks (Propp-style sequence, location, and acquisition checks), switched on or off by genre |
| **Telemetry coverage** | How many expected outcomes are bound to instrumentation (inform only; `--telemetry-gaps` lists the unbound ones) |

### The quality gates

**INVEST** (story quality). Five of the six criteria have a structural check; "Negotiable" can only be judged by the on-demand reasoning module.

| Check | Fires when | Level |
|---|---|---|
| `invest.i-dependent-story` | Story has `follows_from` links | warn |
| `invest.v-no-happy-path` | No scene has `coverage_role: happy-path` | warn |
| `invest.e-no-scenes` | `scenes[]` is empty | **block** |
| `invest.s-oversized` | More than 7 scenes (usually two stories in a coat) | warn |
| `invest.t-no-adversarial` | No adversarial scene and no `contrasts_with` to one | warn |

**SPIDR** (when to split a story). Mike Cohn's five ways to split a story: Spike, Paths, Interfaces, Data, Rules ([source](https://www.mountaingoatsoftware.com/blog/five-simple-but-powerful-ways-to-split-user-stories)). Four of the five have a structural check. S, the spike (what the team must learn before it can size the story), needs the prose, so only the on-demand `nsm assess --spidr` looks at it.

| Dimension | Fires when |
|---|---|
| P — paths | A scene leads to 2 or more scenes in the same story, so the user can go more than one way |
| I — interfaces | Scene's object depends on other objects |
| D — data | Scene has more than 3 preconditions |
| R — rules | Scene has more than 2 rules in effect, or one with a measurable bound (`escalation_threshold`) |

Story-level result: **one** dimension = inform, **two** = warn (split, or keep it and write why in `decision_log`), **three or more** = **block** (split it).

### Genres

Every universe declares a genre. The genre adjusts how strict some checks are, so a game campaign is not held to a product spec's rules.

| Genre | Notable adjustments |
|---|---|
| `product-spec` | The default product profile. Opts in to Continuity as blocking |
| `serialized-drama` | Prerequisite chains are intentional, so the INVEST "dependent" check is suppressed. Narrative-structure checks on as warnings |
| `episodic-comedy` | Narrative-structure checks on as warnings |
| `game-campaign` | Narrative-structure checks on as warnings |
| `maintenance-service` | Branching scenes must have at least two outcomes (blocking) |
| `contract` | `contradicts` is a warning, because requirements can legitimately conflict |

See exactly what a genre switched on, off, or downgraded: `nsm-validate --universe NAME --genre-report`. An unknown genre is a blocking error.

### Real output

Running against the `plausible` fixture (output trimmed):

```
Universe: plausible        Genre: product-spec
--- Pass 1: Schema Conformance ---      Pass 1: PASS
--- Pass 2: Reference Resolution ---    Pass 2: PASS
--- Pass 3: Semantic Graph ---
   [INFO] story.first-week-with-plausible  [scenes]
          story triggers 1 SPIDR dimension (R) — splitting opportunity; no action required
   [INFO] universe.plausible  [instrumentation]
          telemetry coverage: 0/17 outcomes instrumented (0%)
Pass 3: PASS
--- Pass 4: Universe Assertions ---     Pass 4: PASS
Overall: PASS
```

### The regression corpus

`nsm-validate --test` runs over a hundred fixtures (small universes built to pass or fail on purpose) to prove the engine behaves as released. Three "golden" fixtures report `SKIP` in a spec repo, because they check the engine repo's own reference universes. That is expected.

---

## 8. Story Complete command reference

### `nsm-validate`

| Flag | What it does |
|---|---|
| `--universe NAME`, `-c` | Validate one universe by name |
| `--path PATH`, `-p` | Validate a universe at an explicit folder (what Sparkle's gate uses) |
| *(neither)* | Validate every universe under the root |
| `--test`, `-t` | Run the regression fixture corpus |
| `--format {text,json}` | Coloured text (default) or machine-readable JSON |
| `--as-of MILESTONE` | Validate the universe as it stood at a release (for example `v1.0`). `v1` and `v1.0` mean the same; a pre-release sorts before its release; a blank milestone is always included |
| `--depth {1,2,3}` | How much context Pass 2 failures show: 2 adds who references the broken node, 3 the two-hop chain |
| `--genre-report` | Table of which checks the genre enabled, downgraded, or suppressed |
| `--telemetry-gaps` | List every expected outcome with no telemetry binding |
| `--perspective TAG` | Validate only nodes with that tag plus the universe node (only for universes with `scoped_overlay: true`) |
| `--version` | Engine version and the schema version it enforces |

### `nsm-context`

| Subcommand | What it does |
|---|---|
| `root [--relative-to DIR]` | Print the resolved universe root, or exit 1 with the reason. `--relative-to` prints it as a repo-relative path (the pre-commit hook uses this) |
| `export --universe NAME [--format md\|json] [--output FILE]` | Export the **authoring context package**: the world state you may write preconditions against, plus known graph gaps |
| `guide` | Regenerate `docs/AUTHORING-GUIDE.generated.md` from the schema |

### `nsm-serialize`

Turns a universe into JSON.

| Flag | What it does |
|---|---|
| `--universe NAME` / `--path PATH` | What to serialize |
| `--slice {architecture,ui,gherkin,stakeholder}` | A view cut for one kind of reader (see section 13) |
| `--resolve-templates` | Fill in `{{variables}}` in prose |
| `--compact` | No indentation |
| `--format {json,jsonl}` | Output format |
| `--output FILE` | Write to a file |
| `--list` | List available universes |

### Visual and diagram tools

Run from the engine repo (`tools/`):

| Tool | Output |
|---|---|
| `visualize.py <json>` | Interactive HTML view of a serialized universe |
| `visualize_radial.py <json> [--min-arc PX]` | Interactive radial (ring) graph as HTML |
| `mermaid_graph.py --universe NAME [--types ...] [--connections ...] [--wrap-md]` | A Mermaid flowchart you can paste into docs |

### Other commands

| Command | Section |
|---|---|
| `nsm-ratify`, `nsm-rename` | 10 |
| `nsm-mcp` | 12 |
| `continuity_plan.py`, `extract_pytest.py`, `continuity_check.py`, `eval_writer.py` | 14 |

---

## 9. Authoring workflow and contradictions

### The five-step loop

```
  1 SCOPE THE READ ──► 2 WHAT'S ALREADY TRUE ──► 3 AUTHOR ──► 4 VALIDATE ──► 5 BEFORE THE PR
```

**1. Scope the read.** Do not load the whole universe. Read the header of every file in `stories/`, find the story your change touches, read that story in full, then read its scenes' headers. Go one hop out only for the `world_change[]` of scenes your preconditions refer to. Read prose only when you must know the content.

**2. Establish what is already true.** Run:

```bash
nsm-context export --universe NAME
```

The *Satisfiable World State* section lists every `{source, outcome}` pair you may write a precondition against. Anything not on the list does not exist yet. The *Graph Gaps* section shows what is already unfinished.

**3. Author, outside in.** Story first (who, what journey, where it ends), then scenes (the five questions in section 5). New characters, locations, objects, and rules come first, because a scene cannot reference a node that does not exist.

**4. Validate.** `nsm-validate --universe NAME`. Fix every BLOCK. Answer every WARN. The two you will meet most:

- *INVEST S, story oversized* — usually two stories. Split it.
- *SPIDR, two dimensions* — split, or keep it and write the reason in `decision_log`. A reason that only lives in a PR comment is lost.

**5. Before the PR.** Run `nsm-validate --test` if you changed the engine or schema. Clear any `contradicts` link on a node you touched. If you changed a meta file, regenerate the authoring guide and update the self-model.

### Common failures, and what they really mean

| You see | It is telling you |
|---|---|
| Precondition not satisfiable | The scene can never happen. A scene is missing upstream, or your `{source, outcome}` names an outcome the source does not declare |
| Circular `follows_from` | Two scenes each claim to depend on the other. One of them does not |
| Object has no scene | You modelled a capability nobody uses. Either it is not a capability, or you have not written the scene that uses it |
| Object has no adversarial scene | You specified how it succeeds, not how it fails. Half a spec |
| Condition has no `satisfied_by` | You named a world state nothing produces. It can never be true |
| Connection reference does not resolve | The target file does not exist yet. If it is only planned, use `foreshadows` |
| `contrasts_with` shares fewer than two entities | The two scenes are not variants. The link claims something false |
| `universes directory not found` | You are in the wrong folder, or your root needs `.story-complete.toml` |

### Resolving a contradiction

A `contradicts` link blocks **both** nodes. This is deliberate. If contradictions could ship, they would, and they would show up later as a bug, a standup argument, or a rewrite.

**Four legitimate resolutions.** Exactly one is true. Work out which.

| # | Situation | What you do |
|---|---|---|
| 1 | **One of them is wrong.** The most common case: one scene was written against an older understanding | Correct that scene's outcomes and world change. Remove the link. Note it in the story's `decision_log` |
| 2 | **They are gated, not in conflict.** Both are true under different world states (verified user vs not) | Author a `condition.` node, add it as a typed precondition on both scenes, remove the link. This keeps the graph flat |
| 3 | **They are the same scene, twice.** Two authors modelled one interaction and diverged | Merge them. Decide which outcomes survive. Delete the loser and repoint every reference |
| 4 | **The product genuinely has not decided.** Not yours to settle at the keyboard | Escalate to the decision owner with both nodes and a one-sentence statement of the conflict. Both stay blocked, which is correct |

**The one illegitimate resolution: deleting the link.** The nodes still contradict. You only stopped the validator from saying so. It now ships silently, which is worse than where you started. If you think the link "was probably a mistake", first check that both nodes' outcomes can really both be true. If they can, removing it is resolution 1, and you say so in the `decision_log`.

**Procedure:** read both nodes in full → state the conflict in one sentence → pick one of the four → apply it → record the decision in the owning story's `decision_log` (not a PR comment) → remove the link only once the conflict is gone → revalidate.

**An earlier signal.** The validator also warns when two scenes assign the same `sets` key two different values with no `contradicts` link. That is an *implicit* contradiction. Either add the link and follow the procedure above, or reconcile the values. Do not rename the key to make the warning vanish.

---

## 10. Ratification and renaming

### Ratification: recording a human "yes"

```bash
nsm-ratify object.booking                 # sign a node (by = your git user.name, on = today)
nsm-ratify object.booking --by "Sam" --on 2026-10-21
nsm-ratify object.booking --unsign        # revoke
```

This writes `ratified: { by, on, sha }` into the node's header. The `sha` is a SHA-256 hash of the node's canonical content. Details that matter:

- The hash covers the header (with `ratified` and `status` left out) and the prose, normalised only for line endings, trailing spaces, and final newlines. It does **not** reformat anything else: the bytes the human read are the bytes that are hashed.
- `status` is excluded on purpose. Approval and authoring progress are separate claims. A status change carries no content and must not break a signature.
- The way the hash is computed is **permanent** (ADR 0006). Changing it would break every signature ever written with no hint why. Two corrections have been made, both recorded, and both verified to change no existing signature.
- An unsigned node is normal, not a defect.

> **Current state — read this.** Verification of signatures is **disabled** in schema 1.20 and later. Pass 1 *accepts* a `ratified` block but does not check it, and a universe that has one gets an INFORM saying so. The reason: a signature nothing checks must not read as an approval something checked (ADR 0002). Re-enabling is a decision, not a fix. Use `nsm-ratify` to record approvals, but do not rely on the validator to catch a stale one yet.

### Renaming a node safely

```bash
nsm-rename scene.old-name scene.new-name --dry-run     # preview, writes nothing
nsm-rename scene.old-name scene.new-name               # do it
```

Renames the node file, its `id`, and every reference to it across the universe, as one operation. Rules:

- The new ID must keep the same type prefix.
- **Prose mentions are reported, never rewritten.** You decide what to do with them.
- **Ratified signatures that the rename invalidates are reported, never renewed.** A person has to re-approve.

---

## 11. Guarding a spec repo: hooks and merge gate

Checking works in three layers. Each one catches what the layer before it can be talked out of.

```
 LAYER 1  Editor hook        validates as Claude edits a node, feeds errors back
          (PostToolUse)      Claude Code only. Runs whether or not the model "chooses" to
                │
 LAYER 2  Pre-commit hook    catches hand edits, merges, bulk replacements
          (.git/hooks)       Bypassable with --no-verify
                │
 LAYER 3  CI merge gate      runs on infrastructure the author does not control
          (GitHub Action)    The only layer nobody can route around
```

### Layer 1 — editor hook

Copy `templates/spec-repo/.claude/hooks/validate_node.py` into `.claude/hooks/`, then register it in `.claude/settings.json`:

```json
{
  "hooks": {
    "PostToolUse": [{
      "matcher": "Edit|Write",
      "hooks": [{
        "type": "command",
        "command": "python \"$CLAUDE_PROJECT_DIR/.claude/hooks/validate_node.py\""
      }]
    }]
  }
}
```

**Use `$CLAUDE_PROJECT_DIR`, not a bare relative path.** A relative path works when you open Claude Code at the repo root and silently fails in a subfolder.

### Layer 2 — pre-commit hook

```bash
cp <engine>/templates/spec-repo/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
```

It validates commits that add, change, copy, rename, **or delete** nodes. If it cannot determine the universe path, it blocks the commit rather than guessing.

### Layer 3 — merge gate (GitHub Action)

```bash
mkdir -p .github/workflows
cp <engine>/templates/spec-repo/.github/workflows/validate.yml .github/workflows/
```

Edit it to name your universe and pin the engine version. Add a repo secret `STORY_COMPLETE_ENGINE_TOKEN` (a token that can read the engine repo's releases; the default token cannot read another private repo). The repo also ships a composite action, `action.yml`, that runs the engine in-runner with no hosted service.

> **Then make it required.** The workflow alone only *reports*. Go to *Settings → Branches → Add branch protection rule → `main` → Require status checks to pass → select "Validate universe"*. Until you tick that box, anyone can merge past a red X.

BLOCK findings fail the check. Warnings do not: a warning is a question, and CI is the wrong place to force an answer. An unresolved `contradicts` therefore makes the PR unmergeable.

### Hooks degrade loudly, never silently

If the engine is not installed, both local hooks *say so* and let you through. They never silently do nothing, because an author who believes they are being checked stops looking.

---

## 12. The MCP server and the Claude plugin

### MCP server (`nsm-mcp`)

Lets Claude Code, Cursor, or any MCP client call the engine as tools. It runs locally, over **stdio only**: no network port, no login, no hosted part, no AI calls. (It exposes a rename tool that writes to disk and has no authentication, so it deliberately never listens on a network.)

```json
{
  "mcpServers": {
    "story-complete": {
      "command": "python",
      "args": ["tools/mcp_server.py"],
      "cwd": "/absolute/path/to/story-complete"
    }
  }
}
```

Put it in `.mcp.json` at the project root, Claude Code's project scope ([MCP installation scopes](https://code.claude.com/docs/en/mcp#mcp-installation-scopes)), then restart Claude Code or run `/mcp`. If you installed the package, the command is `nsm-mcp` and needs `pip install 'story-complete[mcp]'`.

| Tool | What it does |
|---|---|
| `list_universes` | List universe names |
| `validate_universe` | Run Passes 1–4. Takes `universe`, optional `as_of`, optional `perspective`. Returns per-pass results and the issue list as JSON |
| `serialize_universe` | Graph as JSON. Takes `slice_mode` (`architecture`, `ui`, `gherkin`, `stakeholder`) and `compact` |
| `export_context` | The authoring context package, as `md` or `json` |
| `get_schema` | Return one `meta.*.yaml` file. Only files that really exist in `nsm/` are accepted |
| `rename_node` | Rename a node and its references (writes to disk) |

### The Claude plugin for non-technical authors

`plugin/` is a generated Claude plugin (built by `tools/build_plugin.py`; never edit by hand) that ships:

- **An authoring skill**, `story-complete-authoring`. A product manager describes a scene in plain words. Claude writes the JSON node, picks the folder, and wires the links. The author is never asked to read or approve JSON. Claude turns structural fields into plain questions:
  - not "what is `preconditions[0].source`?" but "what has to have happened before this is possible?"
  - not "declare a `world_change`" but "when this is over, what is true that was not before?"
  - not "set `coverage_role: adversarial`" but "what is the worst realistic way this goes wrong?"
- **The MCP server** wiring.

**There is deliberately no hooks folder in the plugin.** Plugin hooks do not fire in Claude Cowork (they are dropped silently). A hook that appears to check every edit but checks none is worse than no hook. So the plugin offers fast feedback only. **The merge gate is what enforces.**

---

## 13. Handing the spec to builders

An implementation project consumes the spec read-only.

```
 spec repo ──► nsm-context export / nsm-serialize ──► story-spec/context.md ──► builder's Claude
```

1. **Export:** `nsm-context export --universe NAME --output path/to/impl/story-spec/context.md`
2. **Install the template:** copy `templates/CLAUDE.md` to the implementation project's root. It points Claude at `story-spec/context.md` by convention. Do not rename that file.
3. **Re-export whenever the spec changes**, and commit it. A session started before the re-export builds against a stale spec.

### Serializer slices

`nsm-serialize --slice …` cuts a view for one reader:

| Slice | For |
|---|---|
| `architecture` | Builders deciding service boundaries |
| `ui` | Designers and front-end builders |
| `gherkin` | QA — scenes shaped as test scenarios |
| `stakeholder` | Reviewers — plain-language journeys |

For planning stakeholders, ask Claude for a stakeholder summary of a story: who it is about, what they are trying to do, how we know it works, what happens when it goes wrong, and the review status.

---

## 14. Continuity: checking tests against the spec

Continuity answers: **do the tests actually cover what the spec declares?** It is the spec-to-code half of the loop. (It was once called "Marionette"; the name is retired.)

```
  spec graph ──► continuity_plan.py ──► TEST PLAN ──┐
                                                    ├──► continuity_check.py ──► REPORT
  your tests ──► extract_pytest.py ──► MANIFEST ────┘             │
                                                                  ▼
                                                    eval_writer.py ──► eval_result nodes
```

### The commands

| Step | Command | Result |
|---|---|---|
| Plan | `python tools/continuity_plan.py --universe NAME [--output FILE]` | What the spec says must be tested |
| Extract | `python tools/extract_pytest.py [--project DIR] [--run] [-- pytest args]` | A manifest of the tests that exist. `--run` also records results |
| Check | `python tools/continuity_check.py --plan P --manifest M [--format text\|json\|agent]` | The conformance report. `agent` format turns each finding into the next instruction |
| Record | `python tools/eval_writer.py --report R --plan P --universe NAME [--dry-run]` | Immutable `eval_result` nodes |

Story Complete never sees your code. Extraction runs on your side. Only the manifest crosses over.

### The manifest and the rule that protects it

Each test entry names its `scene`, the outcome IDs it asserts (`scene.x/o1`), an optional `kind` (same vocabulary as `coverage_role`), and any rules it checks. A `results[]` list says pass, fail, skip, or error.

**BR-CT1: the manifest must be extracted, not self-reported.** A manifest with no `provenance` block (who extracted it, how, when, ideally the commit and the exact command) is rejected unread. The same AI that can override the spec can also write a flattering manifest. A determined actor can still forge provenance. What this catches is the common failure: a harness *summarising* its work instead of *collecting* it.

The reference extractor follows two rules: ask the runner what it collected (`pytest --collect-only`), do not read the source; and if it cannot tell which scene a test covers, **omit the test**, never guess.

### The five layers

| Layer | Check | Character | Effect |
|---|---|---|---|
| 0 | The manifest was extracted, with provenance | Deterministic | block |
| 1 | The manifest matches its format | Deterministic | block |
| 2 | Every entry maps to a real node; every active scene has a covering test | Deterministic | block |
| 3 | Every expected outcome has a matching assertion (by outcome ID); adversarial and rule checks covered; thresholds respected | Deterministic | block |
| 4 | Does the test *meaningfully* exercise the outcome? | AI-assisted | warn, never block |

An AI judgment never gates a merge.

### Honest reporting

- **Collection-only manifests** (no results) can answer "does the suite cover the spec?" but not "does it pass?". The report says which question it answered.
- **A scene with outcomes no result judged** is listed as *conformance unknown*, not passing.
- **Staleness is a state.** Each `eval_result` records a hash of the scene's outcomes and threshold at run time. Edit the spec afterwards and the old result becomes *conformance unknown* automatically.
- **Duplicate results are refused.** A retry harness that records `fail` then `pass` for one test would otherwise show a pass over a failing suite.

### Which universes can use it

Only genres that opt in. `product-spec` does, as blocking. A game campaign has no test suite to check, so asking would report every scene uncovered. A universe outside the genre is **refused by name**, never silently skipped, because an empty result looks identical to a clean one.

### Where it stands today

The tools above exist and are tested. They are **not yet wired into Sparkle** (section 27). Running Layer 3 against Story Complete's own spec is blocked on a decision about how outcomes are verified, not on code. Layer 4 is deferred indefinitely.

---

## 15. Reference universes, licensing, and what is not built

### Reference universes (in `universes/`)

| Universe | Genre | Use it to learn |
|---|---|---|
| `story-complete` | product-spec | **The self-model.** The product specified with itself. Must stay current with every shipped capability |
| `career-compass` | product-spec | A full product-spec example |
| `plausible` | product-spec | The smallest useful example (an analytics product). Start here |
| `three-pigs` | serialized-drama | The golden fixture for the regression corpus |
| `curse-of-strahd` | game-campaign | Large-scale arcs; the flat-graph condition pattern |
| `curriculum-unit` | serialized-drama | Prerequisite chains |
| `requirements-conflict` | contract | `contradicts` as a warning |
| `issue-triage` | maintenance-service | Branching outcomes for diagnostic flows |

One more universe, `chronium` (private product-spec), lives in its own repo and is checked with `--path`. It is not copied into the engine repo.

**The self-model rule.** Story Complete governs its own development with its own framework: *documentation drives schema, schema drives validator, validator drives reference universes.* Changing a check means updating the business-rules catalogue (`docs/BUSINESS-RULES.md`), then the self-model, then writing a failing fixture, and only then the code. Drift between the product and its own self-model counts as a documentation failure.

### Licensing

| Part | License |
|---|---|
| **Engine** (`nsm/*.py`, `tools/*.py`) | PolyForm Internal Use 1.0.0: run it inside your organisation, but do not offer it to third parties |
| **Schema, templates, docs, reference universes** | Apache-2.0 |
| **Universes you author** | Yours. The engine validates your content and does not acquire it |

### Not built, shelved, or retired

| Item | Status |
|---|---|
| Hosted validation service | **Shelved 2026-07-22.** The hosted transport was removed. Validation is local plus CI |
| Obsidian plugin, web CMS, community plugin | **Retired.** Users already have authoring tools |
| Continuity Layer 4 (semantic adequacy) | **Deferred indefinitely** |
| Execution connectors | Planned |
| Ratification signature checking | **Disabled** (see section 10) |

---

# Part 3 — Sparkle (the build process)

## 16. What Sparkle is

Sparkle is a **plugin for Claude Code** that runs software work as a structured, resumable, evidence-producing process. It does not replace Claude Code, Git, or GitHub. It adds a way of working on top of them.

### The problem

Ask an AI to "just build it" and it forgets earlier decisions, loses track of what is done, writes code with no tests, and leaves you unable to tell what changed or why. Sparkle fixes this with a few mechanisms.

| Idea | What it means for you |
|---|---|
| **It keeps a written record** | Every decision, plan, and progress note goes into files in your project (the `.sparkle/` folder). Every AI helper reads and writes the same files. Pick a task back up tomorrow, or hand it to a teammate, and the full picture is there |
| **It proves the work** | A test is written first and must fail. Then the code is written until it passes. This is **TDD** (test-driven development), and there is no "I'll add tests later" |
| **Effort matches size** | A typo and a payment system should not get the same process. A helper called **Scout** measures the work and splits it into tasks, each with the steps it keeps: a small one runs straight through, a bigger one gets a specification first |
| **A human approves each step** | Big work is cut into phases. Each phase stops for you to approve it on its evidence |
| **You can see where everything stands** | Scout's plan is the tracker. Which tasks are done, in progress, ready or blocked is read straight from git, so nothing is kept by hand |
| **It learns** | Lessons from finished work become rules that later tasks follow |

### What Sparkle does not do (its own list of limits)

- **Claude Code only.** The plugin loader, hooks, and marketplace are Claude Code's own.
- **Tests-first does not prove the tests are good.** It proves they exist and failed first. The adversarial verifier's mutation checks close part of that gap.
- **Choosing what to build leans on model judgment.** The gates around *running code* rest on something that actually ran. The gates that size a task or judge a spec mostly do not yet.
- **CI runs the whole suite on Linux only.** On Windows each pull request runs a subset; the whole suite runs there only when started by hand, so a Windows-only break elsewhere can stay hidden until then.

### Five ideas to know before you start

**Git, branches, commits.** Git keeps a history of every change. Each saved checkpoint is a **commit**. A **branch** is a safe separate copy where you can change things without touching the main version (`main`). Sparkle makes a branch for every task.

**Pull requests (PRs).** A PR asks to merge a branch back into main, with a written description. **Sparkle never changes protected branches directly.** Everything goes through a PR, even solo.

**The `.sparkle/` folder.** Not code. The project's shared brain: what the product is, what is being built, what was decided and why.

**Slugs.** Instead of ticket numbers, everything has a short readable name from the task title, like `fix-login-button`. The slug is the ID in branch names, file names, and commands.

**Worktrees.** A separate folder on disk for one branch's files, so several tasks can be worked on at once without their files colliding.

---

## 17. Install and set up Sparkle

### Install (once per machine)

```bash
# 1. Add the marketplace (one time)
claude plugin marketplace add marc-gardiner/claude-marketplace

# 2. Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# 3. Turn it on (if the install already did, this prints "already enabled", which is fine)
claude plugin enable sparkle@marc-gardiner-plugins
```

Then **restart Claude Code** (commands register at startup) and check:

```bash
claude plugin list        # look for  sparkle@marc-gardiner-plugins  ✔ enabled
```

Use the **full** name `sparkle@marc-gardiner-plugins` for `enable`; a bare `sparkle` has failed with *"not found in any editable settings scope"*. Trust `claude plugin list`, not the `enable` output: on Claude Code 2.1.317 it reported success for a plugin that was never installed, and "already enabled" as a failure.

**If step 2 says `Permission denied (publickey)`:** Claude Code clones over SSH whenever an SSH key on your machine signs in to GitHub. If your `gh` login works over HTTPS, add this to `~/.claude/settings.json` and re-run step 2 (see [Add a private marketplace](https://code.claude.com/docs/en/plugins/install#add-a-private-marketplace)):

```json
{ "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }
```

### Update

```bash
claude plugin marketplace update marc-gardiner-plugins
claude plugin update sparkle@marc-gardiner-plugins
```

Reference: [`claude plugin update`](https://code.claude.com/docs/en/plugins/cli-reference#plugin-update). Claude Code compares the `version` in the plugin's manifest, not commits. A merge to `main` is invisible to installed copies until the version moves.

### Developing the plugin itself

```bash
claude --plugin-dir /path/to/sparkle
```

### Set up a project: `/sparkle:ignite`

Run once per project, from inside Claude Code in the project folder.

```
 /sparkle:ignite
      │
      ├─ pre-provision the permission deny list (before any shell command runs)
      ├─ new project, or existing code?
      │     ├─ existing → explorer agents read the tech stack, structure, patterns
      │     └─ new      → minimal Sparkle files
      ├─ create the .sparkle/ folder
      ├─ propose .sparkle/quality.md (skipping what your own config files already cover),
      │  then offer the CI workflow (each only on yes)
      ├─ show the first sparkle profile, with those config files listed beside it
      └─ offers (opt-in):  C4 map (big brownfield) · E2E setup · Learner Loop setup
```

**What gets created in `.sparkle/`:**

| Path | What it holds |
|---|---|
| `tasks/<slug>.md` | One file per task: plan, trust evidence, guard and recovery log |
| `roadmap/` | One file per feature, plus `versions/` (one file per release) |
| `sparkle-config.md` | Machine config only (section 26) |
| `product.md` | What the product is, personas, requirements |
| `quality.md` | Optional: the quality dimensions the project holds itself to (`enforce`, `advise`, `off`, `n/a`). Absent means the defaults |
| `standards.md` | Guiding principles, code layout, testing patterns, test commands |
| `architecture.md` | Component structure, design patterns, C4 references |
| `technology.md` | Tech stack, external services, dev commands |
| `agent-rules/` | Your custom rules (starts empty) plus `_learned/` |
| `design/` | Design decision documents |
| `research/` | Research analyses |
| `reflection/` | Task retrospectives |
| `completed/` | Close-out documents for finished tasks |
| `.local/` | Git-ignored scratch cache. Never a source of truth |

There is **no registry file to keep in sync.** Git is the registry: the task list is `git ls-tree` on the metadata branch, progress is `git log`, and in-flight work is read from branch tips.

**Re-running `/sparkle:ignite`** refreshes the Sparkle files after Sparkle itself updates. It also handles the permissions setup, the brownfield exploration, and (opt-in) the Learner Loop: a generated software bill of materials, a hand-kept toolchain list, and a first skill map. The Learner Loop setup has no command of its own. It runs inside the default flow when you opt in.

**Subcommands of `/sparkle:ignite`:**

| Subcommand | Purpose |
|---|---|
| `/sparkle:ignite e2e` | One-time interview that fills `.sparkle/e2e-config.md`: base URLs, login strategy, test accounts per role, viewport presets, parallelism cap, screenshot retention |
| `/sparkle:ignite ux --scaffold` | Writes a template `.sparkle/ux-patterns.md` for the UX-conformance check. Hand-writing it is equally supported |
| `/sparkle:ignite ux --live-walk <url>` | Scaffold plus a first draft from walking a live app |

---

## 18. Scout, steps and the workflow

Every request goes to **Scout** before anything is built. Scout reads the code the request touches, measures it, and splits the work into session-sized tasks. You approve the list, unless it is a single task that keeps every check (tests first, verifier, standards, adversarial) and keeps `verify`: then there is nothing to approve, so it is saved without a question and you are shown the steps. Each task then lists the steps it keeps and the steps it drops, each drop with a reason. That list decides which command starts it:

| The task | Typically | Path |
|---|---|---|
| **drops `spec`** | At most 3 files, no open design question | `/sparkle:task <slug>` → `/sparkle:verify` → `/sparkle:close` |
| **keeps `spec`** | Anything else | `/sparkle:spec` → (`/sparkle:design`) → `/sparkle:build` → `/sparkle:verify` → `/sparkle:close` |

An open design question becomes its own task, ahead of the tasks that need its answer.

**A no-spec task does not call `/sparkle:build`.** `/sparkle:task` runs a *no-spec path*: the quality steps its task keeps (a test-writing agent and one run of the affected tests, then the verifier, the standards agent and the adversarial verifier), then one commit that `scripts/commit-guard.sh` checks. Pass `--full` and it hands off to the full build pipeline instead. `/sparkle:verify` and `/sparkle:close` are required: verify runs the finished work the way a user would and writes a short capture of how the task went, and close needs that capture, because its close-out document is what unblocks the next task. `/sparkle:reflect` is an optional deeper look.

**A task that turns out bigger than Scout said** is stopped, not quietly grown. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>`.

### The plan is the tracker

Sparkle keeps no record of where a half-finished task stopped. What you track is Scout's plan, and `/sparkle:go` reads where every task stands from git:

| State | How git says so |
|---|---|
| **done** | The task's close-out, `.sparkle/completed/<slug>-closeout.md`, is on the metadata branch. The row also shows the model and tokens used |
| **in progress** | A `task/<slug>` or `feature/<slug>` branch exists. The row names the branch, who owns it, and the step it is at |
| **ready** | Not started, and every task it waits on is done |
| **blocked** | Not started, and a task it waits on is not done |

Order between tasks is Scout's `blocked_by`. Order inside a task is the build pipeline's step sequence, and a phase starts only once the previous one is approved (`scripts/phase-approval-check.sh`).

**If a run stops part-way,** run the command again. `/sparkle:build` builds the first unchecked phase in `## Implementation Roadmap`. Claude Code's own `/resume` picks a session back up.

**One opening, not fifteen.** Every command runs the same entry sequence, written once in `context/preflight.md`: context line, discovery, version check, clean-tree check, slug, branch sync, checkout, phase gate, rules index. A step that does not apply to a command is not run.

**The version check** stops a command only when the project's Sparkle files are from an older *major* version than the installed plugin; run `/sparkle:ignite` to update them. A minor or patch difference never stops it, and neither does a pre-release stamp (one with a `-` suffix). `/sparkle:ignite` and `/sparkle:doctor` skip the check.

---

## 19. Sparkle command reference

Every command starts with `/sparkle:`. `<angle>` = required, `[square]` = optional.

### `/sparkle:go` — start here

Works out where your work stands and what to run next. If unsure, type this.

```
/sparkle:go                 # read project state, run the next logical step
/sparkle:go continue        # pick up your own most recent in-progress work
/sparkle:go status          # what everyone on the team is working on, and the sparkle profile
/sparkle:go cd <slug>       # print the folder path for a task's worktree
/sparkle:go cleanup         # remove leftover worktrees and branches from finished work
```

`go` is a query. It reports where work is without moving it, and records nothing. When it dispatches to a mutating command, that command runs its own full opening checks. Guidance comes from the plan view (`scripts/scout-ready.sh`), not a hand-kept routing table.

### `/sparkle:task` — small fixes (tasks that drop spec)

```
/sparkle:task Fix the typo in the welcome email subject line
/sparkle:task <description> [--slug <slug>] [--full]
```

Scout sizes the request. If it is one small task, it is saved without a question and you see its steps; Sparkle makes a slug (`fix-typo-welcome-email-subject`), a branch (`task/fix-typo-welcome-email-subject`), and a task file. Then, in one pass: a test proving the correct behaviour, the fix, a run of the affected tests, and the verifier, standards and adversarial checks (any one of which Scout may have dropped, with a reason you approved, which is the case where it would have asked you first). It commits, the commit check confirms each kept check's agent ran, and it suggests `/sparkle:verify`. If the work is bigger, Scout splits it into several tasks for you to approve. `--full` runs the full build pipeline.

If the project opted in to the Story Complete gate, the verifier runs it on this path. If Scout dropped the verifier, `/sparkle:task` is told to run `spec-gate.sh` itself before committing. Acting on the result is an instruction, not enforced (sections 27 and 30).

### `/sparkle:brainstorm` — talk an idea into a plan

```
/sparkle:brainstorm I want users to reset their password by email   [--offline]
```

A one-question-at-a-time conversation. It loads what Sparkle already knows (product, standards, technology, rules including learned ones, the roadmap, the C4 glossary, earlier tasks) and grounds each question in it. It proposes approaches with trade-offs and walks the design section by section. **Nothing is written until you approve the whole design.** Scout then splits the design into tasks.

On approval it writes the design document, `.sparkle/design/<feat-slug>-design.md`, and Scout's task graph in `.sparkle/roadmap/<feat-slug>.md`. Both are committed together through the rolling `chore/sparkle-admin` PR; no feature branch or feature PR is opened. It ends by naming the next task: `/sparkle:task <slug>` if that task drops spec, `/sparkle:spec <slug>` if it keeps it. `/sparkle:spec` hands the design document to the **Spec Writer Agent**, so what you agreed in the conversation is not argued again when each task is specified.

### `/sparkle:roadmap` — what you plan to build

```
/sparkle:roadmap view                                  # whole roadmap
/sparkle:roadmap view v1.0.0                           # one release
/sparkle:roadmap feature create [name]                 # add a feature (Sparkle sizes it)
/sparkle:roadmap feature scout [feat-slug]             # re-run Scout on an existing feature
/sparkle:roadmap feature update [feat-slug]            # edit description or priority
/sparkle:roadmap feature move [feat-slug] [version]    # reassign to a release
/sparkle:roadmap version create [name]                 # start a release, e.g. v1.0.0
/sparkle:roadmap version activate [name]               # lock the feature list, set a target date
/sparkle:roadmap version release [name]                # mark shipped (permanently locked)
```

Flags: `--slug`, `--priority high|medium|low`, `--yes`, `--offline`. Changes land as a commit on the long-lived `chore/sparkle-admin` branch and reach the metadata branch through one rolling admin PR.

### `/sparkle:research` — settle a question with evidence

```
/sparkle:research <work-slug | topic-slug> [--topic] [--mode landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep]
```

For genuinely uncertain, higher-stakes choices *before* committing. It is for choosing between approaches, not for recording a choice already made (use `/sparkle:design` for that).

```
 frame the question ─► fan out only the lanes that apply ─► grade each source A/B/C/D
   (8 ambiguity         academic · OSS/production ·            │
    dimensions)         practitioner discourse · official      ▼
                        docs · your own codebase         synthesize verdicts
                                                         ADOPT / BORROW / TRAP / DEFER
                                                                │
                                challenge high-stakes ADOPTs ◄──┘
                                audit assumptions (first principles)
                                        │
                                        ▼
                         options analysis (+ optional planning handoff)
```

Output: `.sparkle/research/<work-slug>-<artifact>-options-analysis.md`, and a `-handoff.md` if you choose to pass it to `/sparkle:spec`.

### `/sparkle:spec` — break a task into phases (tasks that keep spec)

```
/sparkle:spec <task-slug> [--offline]
```

Give it a task slug from Scout's graph; given a feature slug, it stops and names that feature's next ready task. The Spec Writer Agent reads your product and codebase and drafts a specification: how the feature is invoked, what success looks like, acceptance criteria, and scope boundaries. **Each field gets a confidence rating (HIGH / MEDIUM / LOW).** Low confidence flags exactly what needs a design decision. You approve, change, or flag it. Then Sparkle writes a phased implementation roadmap.

**Phases are vertical slices.** Phase 1 is deliberately narrow and end-to-end (the "steel thread"), so something can be run and shown early. Go deep before you go wide.

```
Feature: User Authentication
├── Phase 1: one user logs in and reaches a page, against one hardcoded credential
├── Phase 2: a real credential store, replacing the stub
├── Phase 3: sessions and refresh
└── Phase 4: password reset, lockout, remaining paths
```

The plan is held to the **canonical taxonomy** (a fixed vocabulary for acceptance-criteria prefixes, work-item types, and section headers). A script, `taxonomy-lint.sh`, checks it (rules T-001 to T-010) and gates both spec and build.

### `/sparkle:design` — settle a design decision (design tasks)

```
/sparkle:design <slug> [--offline]
```

Runs focused design agents, each in its own context: **Architecture**, **User Journey**, **UI/UX**, and **Algorithm**. It explores two to four options and records which you chose and why, in `.sparkle/design/<slug>-…md`. You approve before any code. Build refuses to start if a required design phase is not complete.

### `/sparkle:build` — one phase, tests first

```
/sparkle:build <slug> [--offline] [--fresh]
```

Builds **exactly one phase**, then stops for your approval. Run it again for the next phase until it reports `BUILD_COMPLETE`. `--offline` skips the fetch and shows a "cached refs only" warning. `--fresh` forces a fetch. Section 20 covers the whole pipeline.

One phase at a time is the only mode.

### `/sparkle:verify` — run it the way a user would

```
/sparkle:verify [slug]
        [--sections csv] [--skip-ux-check]
```

One job: does the finished work hold up for a real user? It is a required stage of every task. A web app gets a browser walk through its documented journey. A project with no journey document gets its real entry point run instead (the command or request recorded under `### Running` in `technology.md`, or one verify finds in `package.json`, `pyproject.toml`, a `Makefile` or the main file), with the task's user-visible acceptance criteria checked against what comes back. Either way it writes a report, `.sparkle/e2e/e2e-<slug>.md`, and then a short **capture** of how the task went (below). The lint, type, build and test checks run inside `/sparkle:build`, and the taxonomy lint runs at the end of `/sparkle:spec` (or by hand with `bash scripts/taxonomy-lint.sh <task-file>`). `/sparkle:verify e2e <slug>` still works for this major version: it prints a notice and runs the same walk.

Scout can drop verify for a task (a docs-only change, say) by listing `verify: <reason>` in the task's `dropped` in the graph. Dropping it is something only a human approves: the gate prints `approval  required` and the reason is shown in its own marked row. Close accepts that approved drop in place of a passing report; a `**Verify dropped**` line in the task file no longer counts.

**The capture.** When a run ends without a FAIL, verify writes `.sparkle/reflection/<slug>-capture.md`: numbers copied from records that already exist (Trust Ledger, fix-loop logs, token usage), the lessons and technical debt those records support, and a 1 to 5 rating you give once. A run that FAILs writes none.

**E2E in detail.** Drives a real Chromium through a documented journey as a persona, using the Claude-in-Chrome tool. One walker agent runs per section:

| Section | Covers |
|---|---|
| `happy` | The main journey |
| `mobile` | Phone-sized screens |
| `negatives-<slug>` | Things users should not be able to do |
| `errors-<slug>` | Error paths |

Each walker injects axe-core for accessibility findings and captures screenshots and confirmed selectors. A **synthesizer** agent then drops findings that have no evidence, removes duplicates, assigns severity, and runs a UX-conformance pass against `ux-patterns.md`.

| Severity | Examples | Effect |
|---|---|---|
| **Blocker** | Acceptance failure, access-control bypass, axe critical, native dialog | FAIL |
| **Major** | UX violations, axe serious or moderate | Does not gate a PASS |
| **Minor** | Polish, axe minor | Informational |

Every finding must carry evidence (screenshot, console, network, DOM, or axe violation). On a PASS, an **E2E spec writer** also produces a framework-agnostic E2E test spec for the next build to implement. Outputs: `.sparkle/e2e/e2e-<slug>.md`, `.sparkle/e2e/spec-<slug>-e2e.md`, and `.sparkle/e2e/artifacts/<run-id>/`. Run `/sparkle:ignite e2e` once first.

### `/sparkle:reflect` — an optional deeper look back

```
/sparkle:reflect <slug> [--offline]
```

Optional, and run after all build phases. It evaluates the implementation and how well the Claude Code setup worked, summarises session metrics and lists learnings. It does not write rules: `/sparkle:close` turns the capture (and this reflection, when there is one) into terse, topic-scoped rules in `.sparkle/agent-rules/_learned/` (section 23). Output: `.sparkle/reflection/<slug>-reflection.md`.

Session logs and telemetry are written only when `SPARKLE_SESSION_LOGS=1` is set (for example under `env` in `settings.json`; ignite copies no logging script into your project, the plugin's own hook runs it). Also set `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` (for example `30000`): Claude Code gives a session-end hook 1.5 seconds, and a timeout set on a plugin's hook does not raise that ([hooks reference](https://code.claude.com/docs/en/hooks#sessionend)). Turn it on **before** the work you want reflected on: a log is written when each session ends. `/sparkle:reflect` is the only reader.

### `/sparkle:close` — close out and open the PR

```
/sparkle:close <slug> [--offline]
```

Needs the capture from `/sparkle:verify` on the branch (written even when the graph dropped verify). Does six things: writes a close-out document to `.sparkle/completed/`; consolidates learnings into `_learned/`; marks the task COMPLETE; routes bookkeeping; opens (or extends) the feature branch's PR to the target branch; and cleans up the worktree. **It never merges into a protected branch locally.** The PR body leads with intent, then the story, then verification, then the trust package (section 21). A script checks the body shape. Read the PR link it prints, and merge when happy.

### `/sparkle:c4` — map a codebase

```
/sparkle:c4 [--refresh] [--scope <path>] [--levels code,component,container,context]
            [--no-annotate] [--max-parallel-walkers N] [--exclude <pattern>]
```

Builds [C4-model](https://c4model.com/) architecture docs into `.sparkle/c4/`, bottom-up, for big existing codebases:

```
 CODE        one agent per source folder: functions and classes with file:line
   ▼
 COMPONENT   groups code docs into logical components
   ▼
 CONTAINER   maps components to what is actually deployed (reads Terraform, CDK,
   ▼         Pulumi, Bicep, SAM, CloudFormation, K8s, Helm, Kustomize, compose,
             Dockerfile, Serverless, and common PaaS configs)
 CONTEXT     the system boundary, its users, its external systems
   ▼
 ANNOTATE    cross-reference into architecture.md and technology.md
   ▼
 VERIFY      independent check: coverage, drift, and an IaC re-walk
```

It is **safe to re-run**: a content-hash manifest means only changed folders are re-walked. Hand-written content inside `USER-MANAGED` marker blocks is kept, and if a regeneration would remove or materially change other hand-curated entries, it writes a proposal and asks you. `--accept-all` and `--reject-all` skip prompts in CI. It also produces a **glossary** of project terms (`c4-glossary.md`) that planning and the naming check use. Build never auto-runs C4. It only recommends a refresh when drift is detected.

### `/sparkle:rules-index` — refresh the rules index

Rebuilds `.sparkle/agent-rules-index.md` from `.sparkle/agent-rules/`. It is a thin wrapper over a script (`scripts/rules-index.sh`). Every command's opening steps also rebuild the index when it is stale.

### `/sparkle:doctor` — health check

```
/sparkle:doctor [--normalize] [--dry-run]
```

On demand only, never automatic. Reports green, yellow, or red for each check, with a one-line fix.

| Check | Looks at |
|---|---|
| C1 | `sparkle-config` is valid |
| C2 | `.gitignore` covers `.sparkle/.local/` |
| C3 | CODEOWNERS for multi-developer projects |
| C4 | PR command-line tool installed and signed in |
| C5 | Orphan branches and worktrees |
| C6 | Metadata branch reflects merged Sparkle PRs |
| C7 | No uncommitted Sparkle edits anywhere |
| C8 | `.sparkle/` structure and naming drift |
| C9 | Sparkle PR labels exist |
| C12 | Sparkle files still carrying their template text |
| C13 | Context weight (how heavy the loaded context is) |
| C14 | Glossary staleness |
| C15 | Pre-rename E2E config and runtime paths |
| C16 | Mutation config present (information only, never a warning) |
| C17 | `.sparkle/quality.md`, when there is one, checks against the quality registry |
| C18 | The generated `sparkle-quality-*.yml` CI file, when there is one, still matches the topology |
| C19 | Line numbers (`path:N`) in lasting docs, which should name a function, heading or section instead (information only) |

`--normalize` fixes structural drift (wrong place, duplicate, misnamed Sparkle files), through the normal PR process. `--dry-run` previews. It never silently rewrites your project.

### The typical path

```
no-spec task    /sparkle:task <slug> ─► /sparkle:verify ─► /sparkle:close

spec task    /sparkle:task "<request>" (Scout splits it, you approve)
                ─► /sparkle:spec ─► (/sparkle:design if a decision is open)
                ─► /sparkle:build (repeat per phase) ─► /sparkle:verify
                ─► /sparkle:close          (/sparkle:reflect is an optional extra before close)

Any request  /sparkle:brainstorm ─► (it figures out the path)
```

---

## 20. Inside `/sparkle:build`

`/sparkle:build` runs one phase in your session. The session runs the gates and steps below and hands each step's work to an agent at its own tier; it asks you to approve the phase at the end. Until v16.4.0 a separate build-orchestrator agent ran the phase on a cheaper model; it cost little (14.9% of the one measured run, `docs/orchestrator-cost-findings.md`) and was folded into the command. On a multi-phase task, a fresh session per phase keeps the context small.

### Before it starts: the phase gate

The build refuses to start unless:

1. **Taxonomy is clean.** `taxonomy-lint.sh` exits clean. Warnings do not block. An unreadable allow-list blocks like an error.
2. **The task has a plan.** The Implementation Roadmap has at least one real phase.
3. **Design is done.** Every design decision the task file lists as required is complete (`/sparkle:design`).
4. **A universe exists, if the project opted in** (Story Complete; section 27).
5. **Every phase already built is approved.** `scripts/phase-approval-check.sh` finds a Trust Ledger block and an approved gate for each ticked phase.

### The pipeline

```
 ┌──────────────────────────────────────────────────────────────────────────┐
 │ 1 GIT SETUP         worktree + branch (done by a script, not free-hand)   │
 │ 2 TDD AGENT         write failing tests FIRST (RED), then the code (GREEN)│
 │                     in one context. RED gates GREEN                       │
 │ 3 AFFECTED TESTS    one run of the affected tests; a failure goes         │
 │                     back to the TDD agent: root cause, then fix.          │
 │                     Shares Step 7's 2 fixes, then escalates               │
 │ 4 INTEGRATION       full test suite + build + lint (Step 7)               │
 │   VERIFY            + the Story Complete spec check, if configured (7.4)  │
 │ 5 STANDARDS AGENT   your rules + the lenses pasted into its prompt, one   │
 │                     per quality dimension that applies: security,         │
 │                     architecture, errors, naming, change scope (Step 8a)  │
 │ 6 ADVERSARIAL       attacks the tests: mutation + edge cases, plus fault  │
 │   VERIFIER          injection, contract or characterization tests when    │
 │                     the diff calls for them (Step 8b)                     │
 │ 7 RECORD            update .sparkle/; Trust Ledger + quality evidence     │
 │                     lines; C4 drift check if C4 docs exist                │
 │ 8 COMMIT            atomic commit, guarded by a script                    │
 └──────────────────────────────────────────────────────────────────────────┘
                                   │
                  HUMAN REVIEWS THE PHASE'S EVIDENCE, THEN NEXT PHASE
```

| Stage | What it really does |
|---|---|
| **TDD agent** | Tests are written first and must fail. Then the minimum code makes them pass. Only affected tests run, not the whole suite |
| **Affected tests** | One run of the tests the change can affect, right after the TDD agent. A failure goes back to the TDD agent's fix loop, inside Step 7's ceiling of 2 fixes |
| **Integration verify** | The only step that runs the **whole** suite. Returns a structured verdict and makes no gate decision. The build session decides. It also lists any command your GitHub workflows run that it did not (`ci-parity.sh`), as a report that never stops the build |
| **Standards agent** | Read-only (it cannot edit). Checks the diff against `agent-rules/` and each **lens** the session pastes into its prompt: one per quality dimension that applies (security, architecture, error handling, naming and the rest), chosen by `quality-lenses.sh` from your `quality.md`. It reports one result per lens. The commit is refused if a lens was not sent |
| **Adversarial verifier** | **Mutation testing**: it makes small deliberate breaks in the changed code and checks that a test notices. It also writes edge-case tests and must prove each one catches a break. When a script (`adversarial-techniques.sh`) says the diff calls for it, it also injects faults into error handling, breaks the contract at a service boundary, or pins the old behaviour (characterization). A real defect blocks. A mutant that survives is logged, not hidden |
| **Record** | The session writes the phase's Trust Ledger block, and `quality-evidence.sh` adds one line per quality dimension: what checked it, what it measured, the threshold, the result (or why it was skipped or not covered) |
| **Commit** | A script (`commit-guard.sh`) catches anything written to the wrong tree or reported but missing from the commit, and checks each kept agent ran and the standards agent got every lens. A self-healing ladder re-dispatches the responsible agent, and only then asks you |

### The Iron Law of debugging

**No fix without a root cause first.** Any loop that repairs an *unexpected* failure follows four phases in order and edits no source until it has a root cause (or escalates):

1. **Reproduce.** Narrow the failure to the smallest command that fails on demand, and confirm it fails.
2. **Investigate the cause.** Read the failing assertion, the code path it really runs, the logs and the stack trace. Establish what *happened*, not what should have.
3. **Analyse the pattern.** Do several failures share one cause? Check against causes already ruled out.
4. **Hypothesise, then try to break it.** State the cause, name an observation that would prove it *wrong*, and make that observation **before** editing anything.

Only when that observation fails to disprove the cause does a fix begin, and the fix must be the one the cause predicts. A hypothesis is eliminated by an observation, never by a failed patch. Debug lines carry a `[DEBUG-xxxx]` tag so they can all be removed before commit, and captured artifacts are redacted of secrets.

It forbids symptom fixes (changing code until the message disappears), guesswork, and fixing before evidence. A script (`investigation-guard.sh`, rules I1–I9; I9 is the cap of 2 fixes per loop) checks the iteration logs and gates Steps 7, 8a and 8b, and `/sparkle:task`'s no-spec path. It does **not** apply to building something not built yet, nor to a failure whose cause arrives with it (a linter names the rule and line).

### The human gate

After each phase, Sparkle shows the **trust ledger** as returned, never summarised: the verifier result, standards result, mutation score and survivors, what was deliberately not tested. You approve the phase against that evidence. Your verdict is recorded, which becomes data for later learning.

### Resuming and parallel tasks

Crash, closed terminal, network drop: run the command (or `/sparkle:go`) again. `/sparkle:build` picks up at the first unchecked phase, and `/sparkle:go` shows which tasks are in progress and at which step. Several tasks can be in progress at once, since each lives on its own branch and worktree.

---

## 21. The trust package

`/sparkle:close` puts a one-screen **Trust package** in the PR body so a reviewer can decide "is this safe to merge?" without reading everything. The rule: **transcribe and cite, compute nothing.** Every line is a fact from something that already ran, with a pointer to where.

| Line | Source |
|---|---|
| **Tests** | The last phase's verifier result, e.g. `148/148 pass`, plus any pre-existing failures carried |
| **Mutation** | Mutants killed out of total on each phase diff, and each survivor by file and line (what no test asserts). Logged, not fixed |
| **Adversarial tests** | How many were added (each proven to catch a break) and how many discarded as non-discriminating |
| **Standards** | Rule violations fixed in-loop, security review result, dependency upgrades deferred |
| **E2E** | The report's result and sections run, plus open Major findings |
| **Spec** | `nsm-validate` result in every phase, if the project opted in. Left out entirely if every phase said `n/a` |
| **Quality** | Every phase's quality evidence lines, printed by `quality-evidence.sh --render`, every dimension included |
| **Human gates** | How many phase gates you approved, and any that came back with changes requested |
| **Not covered** | A list of what was **not** verified: each surviving mutant, each thing deliberately not tested, open follow-ups from the reflection, optional steps that did not run. An honest gap costs less trust than a confident claim with nothing behind it. When the Spec line is present, it also says plainly that a spec PASS proves the universe is valid, not that tests cover it, and lists known Story Complete validator gaps (a hand-kept line that can lag Story Complete's releases) |

Below the one screen, folded under `### Sparkle profile`, is the **sparkle profile**: for each quality dimension the project chose, how far its newest reading is from its target (1.00 means met), and whether that reading is recent, then its gaps, cheapest to close first (re-run a checker, fix the findings a count names, raise a ratio, build a checker; design record § 63). `quality-profile.sh` prints it, counting the task being closed as the newest reading; `/sparkle:go status` shows the same table for the whole project. Nothing adds the rows up into a score.

A script checks the section exists and that `Not covered` is not empty. An empty `Not covered` is itself suspect: re-check the sources before shipping a green-only package.

---

## 22. The `.sparkle/` folder, branches, and where files land

### Sparkle files

| File | Role |
|---|---|
| `product.md`, `standards.md`, `architecture.md`, `technology.md` | Project context. Each fact has **one** home (for example, test commands live only in `standards.md`) |
| `quality.md` | Optional. The quality dimensions the project holds itself to, each with its mode and standard. Quality targets live only here |
| `tasks/<slug>.md` | Per-task: Specification, Test Strategy, Implementation Roadmap, Trust Ledger, Guard & Recovery Log |
| `roadmap/` | Feature files (frontmatter: version, status, and Scout's `tasks:` graph) and one file per version |
| `design/`, `research/`, `reflection/`, `completed/` | Output of design, research, verify and reflect (captures and reflections), and close |
| `sparkle-config.md` | Machine config only. No narrative |

### Branch rules (v2): the core promise

**Sparkle never commits or merges locally into a protected branch.** Every command begins with discovery (fetch plus an index of in-flight branches), refuses to run over uncommitted Sparkle edits, reads state from a branch with `git show <branch>:…`, and routes writes like this:

| Kind of work | Where it goes |
|---|---|
| Feature or task work | `feature/<slug>` or `task/<slug>`, in its own worktree |
| Admin operations (roadmap edits and similar) | The rolling `chore/sparkle-admin` branch and its one rolling PR |
| Finished, completed state | The **metadata branch** (`metadata_branch`) |

A hook (`protected-branch-guard.sh`) blocks a commit on a protected branch as a backstop. It does **not** replace GitHub branch protection, which your repo may or may not have.

### One branch or two

| Shape | Config | For |
|---|---|---|
| **Single branch** (default) | `metadata_branch: main`, `pr_target: main`, a protected branch. Bookkeeping reaches it via PR | Solo and small projects |
| **Multi-stage** | `metadata_branch: dev`, `pr_target: dev`, `protected_branches: [dev, main]`. Features and bookkeeping reach `dev` via PR; your team promotes `dev` to `main` | Teams that promote through a `dev` branch |

### Multiple developers

Owner attribution comes from git: status shows the git author name of the branch's latest commit.

---

## 23. Agent rules and continuous learning

### Your rules

Write standards once instead of repeating them. Add a file to `.sparkle/agent-rules/`:

```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]
paths: []
topics: ["typescript", "frontend"]
priority: medium        # low | medium | high | critical
---

Always use strict null checks. Never use `any` — use `unknown` and narrow it.
```

| Field | Matches |
|---|---|
| `globs` | File patterns |
| `paths` | Folders (`["src/auth/"]`) |
| `topics` | Keywords (`["security"]`) |
| `priority` | Who wins when two rules disagree (higher wins) |

Then run `/sparkle:rules-index`. Any agent touching a matching file loads the rule. The directory **starts empty**. Add a rule only for a convention the model keeps getting wrong. The index warns when too many rules match the same files (context overload), lists rules that match the same token, and **rejects unsafe rules** (instructions that are not about development, and prompt-injection attempts).

### Learned rules

At `/sparkle:close` (from the verify capture, and the reflection when there is one), Sparkle extracts patterns into `.sparkle/agent-rules/_learned/`:

```
.sparkle/agent-rules/_learned/
├── error-handling.md     "Validate API response shape before destructuring"
├── testing-patterns.md   "Mock HTTP at the adapter layer, not inside business logic"
└── api-design.md         "Use cursor-based pagination for endpoints over 100 items"
```

| Property | Meaning |
|---|---|
| **Concise** | One-line directives, linked to the task that produced them |
| **Consolidate-first** | New lessons amend an existing topic file when one fits; files that overlap by more than half are merged. A file over 15 bullets is cut back to 10, keeping every high-stakes bullet first |
| **Priority** | A new rule starts at `low`; one the reflection marked high-stakes starts at `high`. A rule confirmed 3 or more times moves from `low` to `medium` |
| **Self-pruning** | A bullet with a single piece of evidence is removed 90 days after its task closed. High-stakes bullets never expire on time |

You can read, edit, or delete them like any file. Their frontmatter records `derived_from`, `evidence_count`, `last_validated`, and `superseded_by`.

---

## 24. Safety nets: hooks and gate scripts

A **gate script** answers a question with an exit code, never an LLM's opinion. None has an override flag. An unusable argument exits 2 rather than running a weaker check.

### Hooks (registered by the plugin)

| Event | Hook | Does |
|---|---|---|
| Before a shell command | `protected-branch-guard.sh` | Blocks a commit on a protected branch, and anything else that lands one there (merge, revert, cherry-pick, `am`, a pull that would merge) |
| Before a shell command | `secrets-scan-guard.sh` | Blocks a commit or push whose added lines look like a credential |
| Before a shell command | `learned-rules-guard.sh` | Blocks a commit while a learned rule in `.sparkle/agent-rules/_learned/` fails `rules-safety-guard.sh`, staged or in the working tree. The index rebuild only leaves such a rule out of the index; this stops it being committed |
| After a subagent runs | `dispatch-record.sh` | Records the dispatch, and which lenses it carried, so `commit-guard.sh` can show each kept quality step's agent ran and the standards agent got every lens. Never blocks |
| Permission request (reads) | `auto-approve-plugin-reads.sh` | Skips permission prompts for the plugin's own files |
| Session end | session-end log hook | Writes a transcript log and telemetry, **only** when `SPARKLE_SESSION_LOGS=1` |

These are backstops, not replacements for GitHub's own branch protection or secret scanning. They deliberately do not hook file reads, because a hook on the hottest path costs more than it catches and gets disabled.

### Gate scripts (`scripts/`)

| Script | Question it answers |
|---|---|
| `scout-measure.sh` | How many tokens, dependents and covering tests do a task's files have? (Scout's measuring half) |
| `scout-graph-check.sh` | Is Scout's task graph sound? Fields, no loops, every task under its context budget, every step kept or dropped with a reason |
| `scout-ready.sh` | Where does each task stand? (the plan view behind `/sparkle:go`) |
| `scout-misses.sh` | Did a task miss its context budget or Scout's estimate? `/sparkle:close` warns, and later Scout runs read the numbers. It never stops anything |
| `taxonomy-lint.sh` | Is the task file canonical? (T-001 to T-010) |
| `phase-approval-check.sh` | Does every built phase have its Trust Ledger evidence and an approved gate? |
| `step-dropped.sh` | Did Scout's approved graph drop a step, and why? (`/sparkle:verify` and `/sparkle:close` ask it about verify) |
| `capture-facts.sh` | The numbers for verify's capture: Trust Ledger, guard log, fix loops, usage |
| `closeout-usage.sh` | The close-out's usage lines: models, tokens used, Scout's estimate beside them |
| `spec-gate.sh` | Is the Story Complete universe present and valid? (opt-in) |
| `commit-guard.sh` | Did the commit contain what the agents said it did, in the right tree? Did each kept agent run, and did the standards agent get every lens? |
| `worktree-setup.sh` | Create a worktree, as a gate and not free-hand git |
| `investigation-guard.sh` | Did each fix loop investigate before editing, and stay within its fix cap? (I1–I9) |
| `adversarial-guard.sh` | Does every test the verifier kept carry its clean-pass and variant-fail proof? (AV1–AV6) |
| `adversarial-techniques.sh` | Which attacks should the adversarial verifier run on this diff, and why? (not a gate) |
| `api-surface.sh`, `llm-surface.sh` | Does this change touch an API, or an LLM or agent? (decides whether those security lenses load) |
| `quality-registry-check.sh` | Is the quality registry sound? (Q1–Q9) |
| `quality-topology-check.sh` | Is the project's `quality.md` valid against the registry? (QT1–QT8; `/sparkle:doctor` C17). With `--propose --covered`, what should ignite suggest, leaving out what a config file already covers? |
| `quality-lenses.sh` | Which lenses does the standards agent get for this change? |
| `quality-evidence.sh` | Write and check each phase's quality evidence lines (QE1–QE5) |
| `quality-ci.sh` | Write the CI workflow from the topology, and check it has not drifted (QC1–QC7; `/sparkle:doctor` C18) |
| `ci-parity.sh` | Which commands in your GitHub workflows did the build not run? (a report, never a gate) |
| `quality-profile.sh`, `quality-profile-svg.sh` | The sparkle profile, as a table, and as pictures in `.sparkle/.local/profile/`. `--verdict`: does every enforced dimension meet its target with a fresh reading? Exit 1 names each that does not; it can be run as a CI step |
| `pr-body-guard.sh` | Does the PR body match the required shape? (also runs in CI) |
| `rules-safety-guard.sh` | Is a user-supplied rule file safe? |
| `rules-index.sh` | Build the rules index |
| `critique-paste-guard.sh` | Does pasted outside critique use tokens outside the canonical vocabulary? |
| `agent-registry-guard.sh` | Do each agent's declared tools match where it is dispatched? |
| `model-tier-lint.sh` | Do an agent's frontmatter, its table row and its dispatch sites agree on its model? |
| `command-table-check.sh` | Do the plugin's command tables (CLAUDE.md, README, the CLAUDE template) match `commands/*.md`? (plugin development) |
| `version-stamp-check.sh` | Does every doc that says which Sparkle version it covers name the one `plugin.json` ships? (plugin development) |
| `task-model.sh` | What model and effort did Scout set for this task, and does a user setting override them? |
| `reference-guard.sh` | Does every path the plugin's prose points at exist? |
| `glossary-lint.sh`, `glossary-hash.sh` | Naming drift against the C4 glossary |
| `placeholder-scan.sh` | How much of a Sparkle file is still template text? (advisory) |
| `line-cite-check.sh` | Which lasting docs point at a line number (`path:N`) instead of naming a function, heading or section? (advisory; `/sparkle:doctor` C19) |
| `structure-scan.sh`, `futures-ledger.sh` | Structural measurement of a repo, and one reading per closed task |
| `hello-world-check.sh` | Does the whole chain work end to end on a fixture? |

---

## 25. Subagents and model tiers

Sparkle hands each job to a focused **subagent** that receives only the context it needs and reports back. You never talk to them directly. Two benefits: quality (a test-writer is not distracted by implementation), and cost (cheap models for mechanical work, strong models for real judgment).

| Agent | Takes in | Hands back | Model (effort) |
|---|---|---|---|
| Scout | A request and the code it touches | A proposed split into session-sized tasks (read-only) | Opus (medium) |
| Spec Writer | Product context and codebase | A drafted specification, each field confidence-rated | Opus (high) |
| Architecture, User Journey, Algorithm design | A component and its constraints | Two to four options and a justified decision | Opus (high) |
| UI/UX design | A flow to design | Interface options | Sonnet (medium) |
| TDD Agent | One phase's acceptance criteria | Failing tests, then the code that passes them | Set per task by Scout (`scripts/task-model.sh`); Sonnet (medium) if unset |
| Verifier | The built phase | Test, build, lint (and spec) verdict | Haiku |
| Standards Agent | A phase's diff and its lenses | One result per lens, Blockers first | Sonnet (low) |
| Adversarial Verifier | A diff and its tests | Mutation score, survivors, proven edge-case (and fault-injection, contract or characterization) tests | Opus (high) |
| Documentation Agent | The finished phase | Sparkle file updates | Haiku |
| E2E Walker, Synthesizer | A journey and a live app | Findings, then one deduped report | Sonnet |
| E2E Spec Writer | A passing run's vetted telemetry | A framework-agnostic test spec | Haiku |
| UX Walker | A live app URL | A first draft of `ux-patterns.md` | Sonnet |
| C4 Code, Entity and Glossary aggregators, Annotator, Backlink, Verifier | Source folders or finished docs | Per-folder docs, merged lists, cross-references, drift report | Haiku |
| C4 Component, Container, Context | Lower-level docs | Layered architecture docs | Sonnet |
| Research framing, lanes | A research question | Ambiguity map, graded evidence | Sonnet |
| Research synthesis, adversarial, first-principles | The evidence | Verdicts, challenges, assumption audit | Opus (high) |
| Reflection Agent | A finished task | Retrospective and extractable lessons | Sonnet (medium) |

The commands themselves run on your session's model; no command pins one. Tier choices for the agents, and their reasons, are in `context/model-selection-strategy.md`.

**Least privilege.** Each agent gets only the tools its job needs. The Standards Agent, for example, has no Write or Edit tool: it can read and report, not change code. The deterministic gates (commit guard, investigation guard, adversarial guard) use **no model at all**.

---

## 26. Configuration reference

`.sparkle/sparkle-config.md` holds machine config only. Sections:

### `## Sparkle`
Auto-managed by `/sparkle:ignite`: version stamp, initialised date, last updated. Do not edit.

### `## Git & Branching (v2)`

```yaml
metadata_branch: main            # canonical branch for project state
protected_branches: [main]       # Sparkle never commits here; writes go via PR
pr_target: main                  # Sparkle PRs target this (normally = metadata_branch)
close_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Multi-stage (`dev`) shape:

```yaml
metadata_branch: dev
protected_branches: [dev, main]
pr_target: dev
```

### `## Team`
Maps git email → first name. Fills itself in. Safe to edit by hand.

### `## E2E`
Project-wide defaults for the browser walk in `/sparkle:verify`. All optional.

| Key | Values | Default meaning |
|---|---|---|
| `default_sections` | `happy`, `mobile`, `negatives`, `errors`, `all` | Used when `--sections` is not passed (e.g. `happy,mobile`) |
| `default_skip_ux_check` | `true` / `false` | Treat `--skip-ux-check` as on |
| `default_environment` | a name from `e2e-config.md` | Which environment to use |
| `artifact_git_policy` | `ignore` / `commit` | Whether screenshots and GIFs are committed |

### `## Story Complete`

| Key | Effect |
|---|---|
| `universe_path` | Repo-relative path to the universe folder, e.g. `universe/my-product`. Set → the opt-in spec gate turns on (section 27). Empty or absent → off, nothing changes |

### `## Scout`

| Key | Effect |
|---|---|
| `context_budget_sonnet`, `context_budget_opus` | The most context, in tokens, one task may need. Absent means 400000 (40% of a 1M-token window). `scout-graph-check.sh` fails a task whose estimate is over it, and Scout splits it. Read from the copy on your default branch (`origin/HEAD`), never your working tree's, so a change counts once it is merged; with an `origin` remote but no `origin/HEAD`, the gate stops and tells you to run `git remote set-head origin --auto` |

### Environment settings

| Setting | Effect |
|---|---|
| `SPARKLE_SESSION_LOGS=1` | Turns on session logs and telemetry (off by default since 9.3.0). Set it before the work you want `/sparkle:reflect` to read |
| `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` | Plugin install clones over HTTPS, not SSH |
| `bcd <slug>` (shell helper) | `cd` to a task's worktree. Same job as `/sparkle:go cd` |

---

# Part 4 — Using Them Together

## 27. The Story Complete gate in Sparkle

This is the one place the two tools touch today. It is **opt-in**. A project that does not set the key behaves exactly as before.

### What it does

If your project keeps its spec as a Story Complete universe, Sparkle can refuse to build on a broken one. One script, `scripts/spec-gate.sh`, runs `nsm-validate --path <universe_path>` and reports through its **exit code**, never an AI's judgment.

```
                    ┌─────────────────────────────────────────────────────────┐
 /sparkle:build ──► │ ENTRY GATE  (--presence)                                │
                    │ universe folder exists? holds ≥1 node file?             │
                    │ nsm-validate installed?        no ──► STOP, say what to fix
                    └──────────────────────────┬──────────────────────────────┘
                                               ▼
                    TDD ─► affected tests►┌───────────────────────────────────┐
                                          │ STEP 7.4  integration verify      │
                                          │ nsm-validate over the universe    │
                                          │ verifier prints a `spec:` line    │
                                          │ the build session decides         │
                                          └─────────────┬─────────────────────┘
                                                        ▼
                            standards ─► adversarial ─► commit ─► human gate
                                                        │
 /sparkle:task (no-spec path) ── the verifier runs the same check; the commit check
                              confirms the verifier ran (not what it decided).
                              Verifier dropped: /sparkle:task is told to run it itself
```

### Set it up

1. **Install Story Complete's engine** where your PATH can find it (section 3):
   ```bash
   pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@v0.5.0"
   nsm-validate --help
   ```
2. **Keep the universe inside the repo Sparkle is building.** `universe_path` is repo-relative, for example `universe/my-product`.
3. **Set the key** in `.sparkle/sparkle-config.md` (`/sparkle:ignite` offers this when it finds a universes folder; the lines below are the by-hand form):
   ```markdown
   ## Story Complete

   - **universe_path**: universe/my-product
   ```
4. Run `/sparkle:build` as normal. To opt out later, clear the key.

### The five results

The last line the script prints always starts with `spec:`.

| Result | Exit | Meaning | What to do |
|---|---|---|---|
| `spec: n/a (…)` | 0 | No `universe_path` set | Nothing. The gate is off |
| `spec: ready (…)` | 0 | Entry check only: universe present and validator installed | Build proceeds |
| `spec: PASS (…)` | 0 | `nsm-validate` passed. Says "with warnings" if its overall result was WARN | Nothing. The gate stays binary for now |
| `spec: FAIL (…)` | 1 | **The spec has a problem** | Fix the spec (section 9) |
| `spec: ERROR (…)` | 2 | **The setup is wrong**, or there is nothing to validate | Fix the setup: install the tool, fix the path, add nodes |

**FAIL and ERROR both stop the work, and they are kept apart on purpose.** FAIL sends someone to fix the spec. ERROR sends them to fix the setup. Mixing them sends one of the two people to the wrong place.

ERROR covers: validator not installed; folder missing; folder holding no node files; a path outside the project; the validator's own exit 2 ("cannot tell you anything trustworthy"); a crash; and a usage error.

### What the script checks itself

Two things it does not trust `nsm-validate` to catch:

- **The folder exists.** `nsm-validate --path X` exits 1 for a missing folder, which is the "spec problem" code for a "you ran it wrong" problem. Checking first means a 1 from the validator can only mean the spec.
- **The folder holds at least one node file.** An older engine can report `Overall: PASS` over an empty directory. A node file is a `.md` whose name starts with a node prefix (`character`, `location`, `object`, `scene`, `story`, `arc`, `rule`, `condition`, `eval_result`, `universe`). A README next to the nodes does not count.

There is no override flag. Any argument it cannot use exits 2 rather than running a weaker check.

### What a PASS does **not** mean

A spec PASS means the universe is present and internally valid. It does **not** mean your tests cover the universe. Linking tests to scenes is Continuity (section 14). Sparkle does not yet call it. The PR's trust package says this plainly under **Not covered**.

### How the pieces line up

| Concern | Story Complete | Sparkle |
|---|---|---|
| What must be true | Universe nodes | — |
| Is the spec coherent? | `nsm-validate` (Passes 1–4) | Calls it at build entry and at Step 7.4 |
| Are the tests good? | — (Continuity can check coverage) | TDD, mutation testing, adversarial tests |
| How work is sequenced | — | Phases, gates, human approval |
| Test commands, frameworks | **Never** in a node | `standards.md` |
| Evidence for a reviewer | `eval_result` nodes (when Continuity runs) | Trust package in the PR |

---

## 28. A worked example, start to finish

A team is adding "reset a password by email". They keep their spec in `universe/acme` inside the same repo as the code.

### Step 0 — one-time setup

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@v0.5.0"
claude plugin marketplace add marc-gardiner/claude-marketplace
claude plugin install sparkle@marc-gardiner-plugins
claude plugin enable sparkle@marc-gardiner-plugins
```

Restart Claude Code. In the project: `/sparkle:ignite`. Then add the gate to `.sparkle/sparkle-config.md`:

```markdown
## Story Complete

- **universe_path**: universe/acme
```

### Step 1 — specify the behaviour (Story Complete)

Ask Claude (with the authoring skill, or following the runbook) to model the change. In plain words, answer the five scene questions:

1. **Who, where, what?** A returning user, at the "forgot password" moment, using the password-reset capability.
2. **What must be true first?** They have a verified email on their account. *This must be produced by an earlier scene.*
3. **What does success look like?** They get a reset link; the link works once; they can sign in with the new password.
4. **How does it go wrong?** The link was already used; the link has expired.
5. **What changed?** The old password no longer works.

Claude writes the nodes. You run:

```bash
nsm-validate --path universe/acme
```

If it says a precondition is unsatisfiable, a scene is missing upstream (for example, nothing produces "verified email"). Author that scene, or fix the name. If it flags a story as oversized, split it. When it reports `Overall: PASS`, the spec is coherent.

### Step 2 — spec and build (Sparkle)

```
/sparkle:brainstorm Password reset by email, matching universe/acme
```

Approve the design. Sparkle writes the design doc, and Scout splits the work into tasks in the feature's roadmap file; both go through the rolling `chore/sparkle-admin` PR. Say Scout proposes one task, `reset-by-email`, that keeps spec. Brainstorm ends with `Next likely: /sparkle:spec reset-by-email`:

```
/sparkle:spec reset-by-email         # acceptance criteria, tests, phases as vertical slices; you approve
/sparkle:build reset-by-email        # phase 1
```

What happens, in order:

1. **Phase gate.** Taxonomy lint passes, the plan exists, and `spec-gate.sh --presence` says `spec: ready`.
2. The TDD agent writes a failing test for phase 1, then the code. The affected tests run once.
3. **Integration verify** runs the whole suite, build, lint, and `nsm-validate --path universe/acme`. The verifier prints `spec: PASS (…)`.
4. The standards agent checks the diff. The adversarial verifier mutates the diff and proves its edge-case tests catch breaks.
5. A guarded commit. Sparkle shows the **trust ledger**, and you approve phase 1.

Run `/sparkle:build reset-by-email` again for each remaining phase until `BUILD_COMPLETE`.

**If someone edits the spec and breaks it mid-way**, the next phase's Step 7.4 prints `spec: FAIL (…)` and the work stops until the spec is fixed.

### Step 3 — verify, close

```
/sparkle:verify reset-by-email        # drive a real browser through it (after /sparkle:ignite e2e), then write the capture
/sparkle:close reset-by-email         # close-out docs, lessons become learned rules, PR with the trust package
```

The PR has the intent, the story, the verification, and the trust package, including a **Spec** line and a **Not covered** list that says the tests were not checked against the universe. If you also installed section 11's merge gate in this repo, CI validates the universe again on the PR.

### The loop, in one picture

```
  describe ─► model as nodes ─► nsm-validate ─► spec ─► build (gate runs
  behaviour    (Story Complete)   PASS?            (Sparkle)  nsm-validate each
                  ▲                                          phase) ─► close, PR
                  │                                                       │
                  └──── a lesson, or a contradiction found, goes back ◄───┘
                        into the spec by hand
```

---

# Part 5 — Reference

## 29. Troubleshooting

### Story Complete

| Symptom | Cause and fix |
|---|---|
| `nsm-validate: command not found` | Installed but not on PATH, usually from `pip install --user` on Windows. Reinstall with `pipx`, or into a Python whose scripts folder is already on PATH |
| `universes directory not found at …` | Wrong folder, or your layout is not `universes/`. Run `nsm-context root`. Declare the root in `.story-complete.toml` |
| `universes_root '…' does not exist. Refusing to fall back` | You declared a root that is not there (a typo, or a path relative to the wrong place: it is relative to the **config file**, not your shell). Fix the value. Do not delete the config to silence it |
| Hooks installed but nothing is ever validated | Engines before v0.2.0 hardcoded `universes/`, so other layouts matched no files and passed. Upgrade, and confirm with `nsm-context root` |
| Passes on my machine, fails in CI | Different engine versions. Pin the same tag in both |
| Python errors about `tomllib` | Python is older than 3.11 |
| Connection reference does not resolve | The target node does not exist. If only planned, use `foreshadows` |
| Scene precondition unsatisfiable | No earlier scene in a story containing this one produces the outcome. Author the missing scene or fix the reference |
| Object has no scene | Every object needs a scene that uses it. Author the scene before merging the object |
| Contradicts connection unresolved | Section 9. Never just delete the link |
| Circular `follows_from` | Introduce a shared precondition node or invert one link |
| Editor hook finds nothing when I open a subfolder | Use `$CLAUDE_PROJECT_DIR` in the hook command, not a relative path |
| Red X on the PR but it still merges | Branch protection does not require the "Validate universe" check. Tick it in repo settings |
| `--test` shows three `SKIP` | Expected in a spec repo. Those golden fixtures check the engine repo's own universes |

### Sparkle

| Symptom | Cause and fix |
|---|---|
| Command not found after install | Restart Claude Code. Commands register at startup. Check `claude plugin list` |
| `enable` "worked" but nothing is there | `enable` reports success even when nothing installed. Trust `claude plugin list` |
| `Permission denied (publickey)` on install | Set `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` in `~/.claude/settings.json`, re-run |
| A command refuses: "uncommitted Sparkle edits" | Deliberate. Commit or discard edits inside `.sparkle/`, then re-run. Ask Claude if unsure how |
| A task is bigger than Scout said | Sparkle stops rather than growing it. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>` |
| `PHASE GATE FAILED: taxonomy violations` | Run `bash scripts/taxonomy-lint.sh <task-file>` for the report, fix the ERRORs (warnings do not block) |
| `PHASE GATE FAILED: no implementation plan` | Run `/sparkle:spec <slug>` first |
| `PHASE GATE FAILED: required design decisions not complete` | Run `/sparkle:design <slug>`  |
| `PHASE GATE FAILED: … Story Complete universe that cannot be validated` | The project set `universe_path`. Fix what the message names (path, empty universe, or install `nsm-validate`), or clear the key |
| Build stopped with `spec: FAIL` | The spec has a problem. Run `nsm-validate --path <universe_path>` and fix it |
| Build stopped with `spec: ERROR` | The setup is wrong. Install the tool or fix the path |
| `SPARKLE VERSION MISMATCH` | The project's Sparkle files are from an older major version. Run `/sparkle:ignite` |
| I don't know what to run next | `/sparkle:go` |
| Claude crashed or I closed the terminal | Run the command again, or `/sparkle:go` to see where each task stands. `/sparkle:build` picks up at the first unchecked phase |
| `/sparkle:reflect` has no session data | Session logs are off by default. Set `SPARKLE_SESSION_LOGS=1` before the work you want reflected on |
| Something feels off with branches or PRs | `/sparkle:doctor`. Add `--normalize` to fix structural drift via a PR |
| Leftover folders and branches | `/sparkle:go cleanup` |
| E2E run fails to start | Run `/sparkle:ignite e2e` once to record URLs, logins, and test accounts |
| A test run is very slow on Windows | The full suite is slow there. Use the filter argument: `bash tests/run.sh <name>` |

### FAQ

**Can I run several tasks at once?** Yes. Each task has its own branch and worktree. `/sparkle:go status` shows all of them.

**Do I have to use the step-by-step commands?** Mostly, yes. `/sparkle:brainstorm` or `/sparkle:task` turns a request into a task graph, and `/sparkle:go` tells you which command each task needs next.

**Does Sparkle need Story Complete?** No. Leave `universe_path` empty and it is never used.

**Does Story Complete need Sparkle?** No. It is a separate package that works with any builder, or none.

**Can Sparkle check my tests against the spec?** Not yet. See section 30.

**Where do I see what was verified?** After every phase, the trust ledger. At the end, the PR's trust package.

---

## 30. Honest limits and what is planned

### Today

| Area | State |
|---|---|
| Sparkle ↔ Story Complete | The opt-in validity gate (Phase 18a) is shipped in Sparkle 9.2.0. It proves the universe is present and valid. It does **not** prove tests cover it |
| Test coverage against the spec | Story Complete has the Continuity tools. **Not wired into Sparkle.** Sparkle's roadmap item for this (Phase 18b) is blocked |
| No-spec path check | On `/sparkle:task`, the verifier runs the spec gate, or the command is *told* to run it when the verifier was dropped. Nothing enforces acting on the result |
| Story Complete signatures | `nsm-ratify` records them. Checking them is disabled |
| Hosted validation | Shelved. Validation is local plus CI |
| Warn handling in the gate | The gate is binary. A spec WARN passes as "PASS with warnings". A distinct WARN state is on the roadmap |
| Platform | Claude Code only for Sparkle. CI runs the whole suite on Linux, a subset on Windows |
| Model judgment | The gates that run code rest on something that ran. Sizing a task and judging a spec still lean on the model |
| Quality dimensions | A registry of 53 dimensions; a project picks its own in `.sparkle/quality.md` (14 enforced and 3 advised by default). Many dimensions have no checker yet, so they cannot be set to `enforce`. The 2026-09-30 assessment that started this is `docs/quality-dimensions-coverage.md` |

### Planned (not built)

| Item | What it would give you |
|---|---|
| **Seam 1 (Phase 19)** | Context packs derived from the spec's own links (a design target of about 15K tokens, not measured), replacing hand-kept load lists |
| **Seam 4 (Phase 19)** | The spec-writer agent authors typed nodes and the validator rejects malformed ones. Its authoring half is blocked until learning evidence is measured against outside signals |
| **Rule promotion (Phase 19, later)** | A learned rule with enough evidence becomes a `rule.` node the validator enforces. A soft habit hardens into an invariant. Deliberately gated so self-reported evidence is never wired to the validator |
| **Decision maps (Phase 81)** | For large, multi-session work: a shared map of open decisions, each ticketed, with a computed "frontier" of decisions that are open and unblocked. Its first version does not need a universe |
| **The rest of the quality programme (Phase 87)** | Checkers for more dimensions, CI jobs per dimension and scheduled runs, and a release rollup |
| **Continuity Layer 4, execution connectors** | Deferred or planned (Story Complete) |

The full reasoning for how the two relate is in `docs/story-complete-integration-design.md` (Sparkle repo).

---

## 31. Glossary

| Term | Meaning |
|---|---|
| **Adversarial verifier** | Sparkle agent that tries to break the phase's tests with mutation, edge cases and, when the diff calls for them, other attacks |
| **Agent rules** | Standards you write once in `.sparkle/agent-rules/`. Agents load the ones matching the files they touch |
| **Arc** | Story Complete: a sequence of stories (an epic). Optional |
| **Assertion (universe)** | A check on the universe node that Pass 4 evaluates (for example, "every X references a Y") |
| **BLOCK / WARN / INFORM** | Validator severities: wrong / a question / context |
| **Branch** | A separate, safe copy of the project for making changes |
| **C4** | A way to document architecture at four levels: Code, Component, Container, Context |
| **Character** | Story Complete: who inhabits the world. Written as a person |
| **Close** | Sparkle: the last stage. Writes the task's close-out, turns its lessons into rules, and opens its PR |
| **Commit** | A saved checkpoint of changes with a description |
| **Condition** | Story Complete: a named, reusable true/false world state |
| **Continuity** | Story Complete: checking tests (and later architecture and UI) against the spec |
| **Contradicts** | A connection saying two nodes' outcomes cannot both be true. Merge-blocking |
| **Design** | Sparkle: the step that explores an open question and records which option was chosen, and why (`/sparkle:design`, written to `.sparkle/design/`) |
| **Determinism boundary** | Everything deterministic stays out of AI calls. Only registered reasoning modules may call an AI |
| **eval_result** | Story Complete: an immutable record of one scene evaluation run |
| **E2E** | End-to-end testing: a real browser driven through a user journey |
| **Genre** | The universe's declared type. It tunes which checks are strict |
| **Gate script** | A script that answers a question with an exit code, with no override |
| **INVEST** | Story-quality criteria: Independent, Negotiable, Valuable, Estimatable, Small, Testable |
| **Iron Law** | Sparkle: no fix without a root cause first |
| **Lens** | Sparkle: one quality dimension's checklist, pasted into the standards agent's prompt when that dimension applies |
| **Location** | Story Complete: a context or system state, not a screen |
| **Manifest (continuity)** | An extracted list of the tests that exist, with provenance |
| **MCP** | Model Context Protocol: how Claude Code and other tools call external tools |
| **Metadata branch** | The branch holding completed Sparkle state (`main`, or `dev` in a multi-stage project) |
| **Mutation testing** | Making small deliberate breaks in code to check that a test notices |
| **Node** | Story Complete: one markdown file in the universe |
| **NSM** | Narrative State Machine: Story Complete's model of scenes as state transitions |
| **Object** | Story Complete: a capability the product offers |
| **Phase** | Sparkle: one reviewable slice of a build, finished and approved before the next |
| **Phase gate** | The checks a command must clear before it may start |
| **Precondition** | What must be true before a scene can happen |
| **Pull Request (PR)** | A reviewable request to merge a branch into the main project |
| **Quality dimension** | Sparkle: one kind of quality it can check (security, accessibility, latency…). A project picks its own in `.sparkle/quality.md` |
| **Ratification** | Story Complete: a recorded human approval on a node (`{by, on, sha}`) |
| **Steps** | The list of steps a task keeps and the ones it drops, each drop with a reason. A task that drops the specification goes straight to a tested fix; one that keeps it gets the specification first. Scout writes the list; you approve it |
| **Reasoning module** | Story Complete: a registered, bounded AI call |
| **Roadmap** | Sparkle: the running list of planned features and releases |
| **Rule** | Story Complete: a constraint true everywhere (an NFR) |
| **Scene** | Story Complete: one character, one location, one object, one outcome. It is also the test |
| **Self-model** | Story Complete's own universe: the product specified with itself |
| **Slug** | A short readable ID such as `fix-login-button` |
| **Sparkle profile** | How far each chosen quality dimension is from its target, from the newest readings. In the trust package and `/sparkle:go status` |
| **SPIDR** | Mike Cohn's five ways to split a story: Spike, Paths, Interfaces, Data, Rules |
| **Story** | Story Complete: an ordered sequence of scenes forming one journey |
| **Scout** | Sparkle's helper that reads the code a request touches, measures it, and splits the work into session-sized tasks for you to approve |
| **Subagent** | A focused AI helper Sparkle starts for one job |
| **TDD** | Test-driven development: write a failing test, then the code that passes it |
| **Trust ledger / trust package** | The per-phase evidence record, and its one-screen PR summary |
| **Universe** | Story Complete: a folder of nodes describing one product |
| **Vertical slice** | A phase that cuts through every layer, so it produces something usable |
| **World change** | What is true after a scene that was not true before |
| **Worktree** | A separate folder on disk holding one branch's files |

---

## 32. Cheat sheet

### Story Complete

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@v0.5.0"
nsm-validate --universe NAME            # check one universe
nsm-validate --path DIR                 # check a universe at a path
nsm-validate --universe NAME --genre-report
nsm-validate --universe NAME --telemetry-gaps
nsm-validate --test                     # regression corpus
nsm-context root                        # what root did the engine resolve?
nsm-context export --universe NAME      # what's already true; what's unfinished
nsm-serialize --universe NAME --slice gherkin
nsm-ratify NODE_ID [--unsign]
nsm-rename OLD NEW [--dry-run]
```

| Severity | Do |
|---|---|
| BLOCK | Fix it |
| WARN | Answer it |
| INFORM | Read it |

| Exit | Meaning |
|---|---|
| 0 | Pass |
| 1 | A universe failed |
| 2 | Could not tell you anything trustworthy |

**A scene needs:** who/where/what · what must be true · what success is · how it fails · what changed.

### Sparkle

| Want to… | Type |
|---|---|
| Not sure what's next | `/sparkle:go` |
| Set up a project | `/sparkle:ignite` |
| Fix a small thing | `/sparkle:task <description>` |
| Talk an idea into a plan | `/sparkle:brainstorm <idea>` |
| Manage features and releases | `/sparkle:roadmap …` |
| Settle an uncertain choice with evidence | `/sparkle:research <slug>` |
| Plan phases | `/sparkle:spec <slug>` |
| Record a design decision | `/sparkle:design <slug>` |
| Build one phase | `/sparkle:build <slug>` |
| Test as a real user (required) | `/sparkle:verify <slug>` |
| Look back more deeply (optional) | `/sparkle:reflect <slug>` |
| Close out and open the PR | `/sparkle:close <slug>` |
| Map a big codebase | `/sparkle:c4` |
| Refresh the rules index | `/sparkle:rules-index` |
| Check health | `/sparkle:doctor [--normalize]` |
| Set up browser testing | `/sparkle:ignite e2e` |
| Set up UX patterns | `/sparkle:ignite ux --scaffold` |
| See team status / clean up | `/sparkle:go status` / `/sparkle:go cleanup` |

### Both together

```markdown
## Story Complete                 ← in .sparkle/sparkle-config.md
- **universe_path**: universe/my-product
```

| `spec:` line | Meaning | Fix |
|---|---|---|
| `n/a` | Gate off | — |
| `ready` / `PASS` | Good | — |
| `FAIL` | Spec problem | Fix the spec |
| `ERROR` | Setup problem | Install / fix path / add nodes |

### Files worth knowing

| Where | What |
|---|---|
| `.sparkle/tasks/<slug>.md` | A task's plan and trust ledger |
| `.sparkle/sparkle-config.md` | Sparkle's machine config |
| `.sparkle/agent-rules/` | Your rules; `_learned/` for auto-learned ones |
| `universes/<name>/` (or your declared root) | Story Complete nodes |
| `.story-complete.toml` | Where your universes live, if not `universes/` |
| `nsm/meta.schema.yaml` | The schema. Read before authoring |
| `docs/AUTHORING-GUIDE.generated.md` | Every field and rule, at the current schema version |

### Where to read more

| Topic | Document |
|---|---|
| How Sparkle is built | `docs/technical-guide.md` (Sparkle repo) |
| Why Sparkle is built this way | `docs/guiding-principles.md` (Sparkle repo) |
| The two tools' relationship | `docs/story-complete-integration-design.md` (Sparkle repo) |
| Sparkle's basic user guide | `docs/user-guide.md` |
| Story Complete setup | `docs/SETUP.md` (Story Complete repo) |
| Story Complete field reference | `docs/AUTHORING-GUIDE.generated.md` |
| The validator's rule catalogue | `docs/BUSINESS-RULES.md` (Story Complete repo) |
| Closed design decisions | `docs/decisions/` and `docs/PRINCIPLES.md` (Story Complete repo) |
| Continuity manifest format | `docs/CONTINUITY-MANIFEST.md` (Story Complete repo) |
