# Sparkle and Story Complete — User Guide

**Covers:** Sparkle 22.0.0 (Claude Code plugin)
**Updated:** 2026-11-12

This guide explains how Sparkle works, how to set it up, and how to use it with Story Complete, a separate tool that keeps a product spec in a form a machine can check. Part 3 is Sparkle. Part 2 is a short summary of Story Complete: it has its own documentation, which this repo cannot check, so Part 2 says only what Sparkle needs and links to the rest. Where something is planned but not built, the guide says so.

---

## Table of Contents

**Part 1 — The Big Picture**
1. [Two tools, one loop](#1-two-tools-one-loop)

**Part 2 — Story Complete (the spec), in brief**
2. [Story Complete in brief](#2-story-complete-in-brief)

**Part 3 — Sparkle (the build process)**
3. [What Sparkle is](#3-what-sparkle-is)
4. [Install and set up a project](#4-install-and-set-up-sparkle)
5. [Scout, steps and the workflow](#5-scout-steps-and-the-workflow)
6. [Command reference, one by one](#6-sparkle-command-reference)
7. [Inside `/sparkle:build`](#7-inside-sparklebuild)
8. [The trust package](#8-the-trust-package)
9. [The `.sparkle/` folder, branches, and where files land](#9-the-sparkle-folder-branches-and-where-files-land)
10. [Agent rules and continuous learning](#10-agent-rules-and-continuous-learning)
11. [Safety nets: hooks and gate scripts](#11-safety-nets-hooks-and-gate-scripts)
12. [Subagents and model tiers](#12-subagents-and-model-tiers)
13. [Configuration reference](#13-configuration-reference)

**Part 4 — Using Them Together**
14. [The Story Complete gate in Sparkle](#14-the-story-complete-gate-in-sparkle)
15. [A worked example, start to finish](#15-a-worked-example-start-to-finish)

**Part 5 — Reference**
16. [Troubleshooting](#16-troubleshooting)
17. [Honest limits and what is planned](#17-honest-limits-and-what-is-planned)
18. [Glossary](#18-glossary)
19. [Cheat sheet](#19-cheat-sheet)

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
 │ nsm-validate  (4 passes)     │◄────────────┤ every build phase, and a     │
 │        │                     │  "is the    │ task that drops spec, runs   │
 │        ▼                     │   spec      │ nsm-validate before it       │
 │ PASS / FAIL / ERROR          │   valid?"   │ commits; stops on FAIL/ERROR │
 └──────────────────────────────┘             └──────────────────────────────┘
```

**The design rule: layer, don't merge.** They stay two products. The universe holds *what must be true*. Sparkle holds *how the work moves*. A Sparkle phase never becomes a Story Complete node. Test commands and framework details live in Sparkle's project config, never in a universe. (Design record: `docs/story-complete-integration-design.md`.)

**Three ways to use them:**

| You want… | Use… |
|---|---|
| A disciplined build process for any project | Sparkle alone (Part 3) |
| A machine-checked spec, built by whatever tool you like | Story Complete alone (Part 2 and its own docs) |
| Builds that refuse to run on a broken spec | Both (Part 4) |

> **Reading order.** New to both? Read Part 1, skim Part 2, read Part 3, then Part 4. Only need one tool? Jump to its part. Section 19 is a cheat sheet.

---

# Part 2 — Story Complete (the spec), in brief

## 2. Story Complete in brief

Story Complete is a separate product with its own repository, versions and documentation ([README](https://github.com/marc-gardiner/story-complete/blob/main/README.md)). This section is only what you need in order to use it with Sparkle. For anything else, read its docs; the links are in the table at the end of the section.

### The idea

You describe how your product works as a graph of markdown files: characters, locations, objects, scenes, stories and rules, joined by typed links. A validator checks the graph for gaps and contradictions before any code exists. The test of a good spec: if you cannot tell a coherent story about how the product works, the spec has a gap.

The graph works like a state machine. A **scene** is one step (one character does one thing). Its `preconditions` say what must already be true, and its `world_change` says what is true afterwards. A **story** is an ordered path of scenes. A scene whose precondition nothing produces can never happen, so the validator reports it, the way a compiler reports a type error. A scene's expected outcomes are its acceptance criteria and its test: there is no second document.

### What a universe looks like

A **universe** is a folder of nodes for one product. A node is one markdown file named `<type>.<name>.md`. It opens with a JSON header (`id`, `type`, `status`, links to other nodes), and the rest is prose for humans. The types:

| Prefix | What it is |
|---|---|
| `character.` `location.` `object.` | Who is in the world, where things happen, a capability the product offers |
| `scene.` | One interaction: one character, one place, one object, one outcome |
| `story.` `arc.` | An ordered sequence of scenes (a journey); a sequence of stories (an epic) |
| `rule.` `condition.` | A constraint that holds everywhere (a non-functional requirement); a named, reusable true-or-false world state |
| `eval_result.` `universe.` | A record of one evaluation run; the universe's own governance node |

Sparkle recognises exactly these prefixes when it checks that a universe is not empty (section 14).

### The validator

`nsm-validate` runs four passes, in order, and every one is deterministic: same input, same result, no AI call, no network. Pass 1 checks each node's schema, Pass 2 checks that every link points at a real node, Pass 3 checks the graph (can every precondition be produced, no circular `follows_from`, coverage, story-quality checks), and Pass 4 checks the universe node's own assertions.

| Finding | Meaning |
|---|---|
| **BLOCK** | The spec is wrong. No override exists. Fix it |
| **WARN** | A question. Fix it, or record why you are keeping it |
| **INFORM** | Context. Read it |

| Exit code | Meaning |
|---|---|
| 0 | Pass. Warnings do not fail the run |
| 1 | A universe failed validation |
| 2 | The engine could not resolve the root, or could not tell you anything trustworthy |

A `contradicts` link between two nodes blocks both until someone resolves it. That is on purpose: a contradiction is a decision nobody has made yet. Deleting the link only hides it.

### The commands you will meet

| Command | What it does |
|---|---|
| `nsm-validate --path DIR` | Validate the universe at a folder. This is what Sparkle's gate runs. `--universe NAME` finds it by name; `--format json` prints machine-readable output |
| `nsm-context root` | Print the universes folder the engine resolved, or exit 1 and say why |
| `nsm-context export --universe NAME` | Print what is already true in the universe, to write new nodes against |
| `nsm-serialize`, `nsm-ratify`, `nsm-rename`, `nsm-mcp` | Export a universe as JSON; record a human approval on a node; rename a node and every reference to it; the MCP server (Claude Code and other tools can call the engine as tools) |

`nsm-validate --help` lists every flag. Story Complete reads `.story-complete.toml` at the repo root when your universes are not in `universes/` (`universes_root = "universe"`); a declared root that does not exist is a hard error, never a quiet fallback.

### Install it

You need Python 3.11 or newer and Git. Install the engine once, for your user, with `pipx`, so the commands are on your PATH when git hooks and Claude Code run them:

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@<tag>"
nsm-validate --help        # must work from any folder
```

Replace `<tag>` with a release tag from the repository, and use the same tag on your machine and in CI, so a node cannot pass locally and fail at the merge gate. Story Complete's [SETUP](https://github.com/marc-gardiner/story-complete/blob/main/docs/SETUP.md) names the tag it recommends and explains why `pip install --user` often fails on Windows (the commands land off PATH). A release tag can lag behind the repository's main branch. If an older engine reports `PASS` over an empty folder, Sparkle's gate refuses an empty universe itself (section 14).

### Continuity: checking tests against the spec

Story Complete has a second half, **Continuity**: tools that check whether your tests cover what the spec declares. Test Continuity compares a plan taken from the spec with a manifest of the tests that exist. The manifest has to be extracted from the test runner, never written by hand. Sparkle does **not** call these tools yet (section 17).

### Where to read more

| Topic | Document (Story Complete repository) |
|---|---|
| Setup, pinning, hooks and the CI merge gate | [docs/SETUP.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/SETUP.md) and [templates/spec-repo/README.md](https://github.com/marc-gardiner/story-complete/blob/main/templates/spec-repo/README.md) |
| Node format, variables, authoring sessions | [docs/AUTHORING.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/AUTHORING.md) |
| Every field and rule at the current schema version | [docs/AUTHORING-GUIDE.generated.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/AUTHORING-GUIDE.generated.md) |
| What each validator check does | [docs/BUSINESS-RULES.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/BUSINESS-RULES.md) |
| Why it is built this way | [docs/PRINCIPLES.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/PRINCIPLES.md) |
| The MCP server | [docs/MCP.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/MCP.md) |
| Releases and pinning | [docs/VERSIONING.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/VERSIONING.md) |
| Continuity's manifest format | [docs/CONTINUITY-MANIFEST.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/CONTINUITY-MANIFEST.md) |
| A small example universe to start from | [universes/plausible](https://github.com/marc-gardiner/story-complete/tree/main/universes/plausible) |

---

# Part 3 — Sparkle (the build process)

## 3. What Sparkle is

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
- **It has not yet run end to end on a real project.** Its design is checked by tests and scripts, not by a full task lifecycle in the field (ROADMAP.md Phase 15).

### Five ideas to know before you start

**Git, branches, commits.** Git keeps a history of every change. Each saved checkpoint is a **commit**. A **branch** is a safe separate copy where you can change things without touching the main version (`main`). Sparkle makes a branch for every task.

**Pull requests (PRs).** A PR asks to merge a branch back into main, with a written description. **Sparkle never changes protected branches directly.** Everything goes through a PR, even solo.

**The `.sparkle/` folder.** Not code. The project's shared brain: what the project is and how it is built, what is being built, what was decided and why.

**Slugs.** Instead of ticket numbers, everything has a short readable name from the task title, like `fix-login-button`. The slug is the ID in branch names, file names, and commands.

**Worktrees.** A separate folder on disk for one branch's files, so several tasks can be worked on at once without their files colliding.

---

## 4. Install and set up Sparkle

### Install (once per machine)

```bash
# 1. Add the marketplace (one time)
claude plugin marketplace add marc-gardiner/claude-marketplace

# 2. Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# 3. Turn it on (if the install already did, this prints "already enabled", which is fine)
claude plugin enable sparkle@marc-gardiner-plugins
```

Then start a new Claude Code session, or run `/reload-plugins` in an open one ([a shell install loads at the next start](https://code.claude.com/docs/en/plugins/install#install-from-your-shell)), and check:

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
      ├─ new project, or existing code?
      │     ├─ existing → a script lists your docs; two explorers read the code and digest the docs
      │     │             → what was found / not found, and a question per gap
      │     └─ new      → asks for purpose and personas; the rest is recorded as not there yet
      ├─ create the .sparkle/ files, and add a short block (14 lines) to your CLAUDE.md
      ├─ propose .sparkle/quality.md (skipping what your own config files already cover),
      │  then offer the CI workflow (each only on yes)
      ├─ show the first sparkle profile, with those config files listed beside it
      ├─ if it finds a Story Complete universe: offer the spec gate (section 14)
      ├─ run your test suite once and offer to list tests that already fail on the
      │  target branch as Known Failures in profile.md
      └─ end: point you at /sparkle:spec "<your idea>"; on a big existing codebase,
         name /sparkle:c4 as an optional next step, for its own session
```

**What gets created in `.sparkle/`:**

| Path | What it holds |
|---|---|
| `tasks/<slug>.md` | One file per task: plan, trust evidence, guard and recovery log |
| `roadmap/` | One file per feature, plus `versions/` (one file per release) |
| `sparkle-config.md` | Machine config only (section 13) |
| `profile.md` | The project profile: purpose, personas, principles, architecture, layout, testing, stack, commands, known failures, and where each answer came from |
| `quality.md` | Optional: the quality dimensions the project holds itself to (`enforce`, `advise`, `off`, `n/a`). Absent means the defaults |
| `agent-rules/` | Your custom rules plus `_learned/`. Each appears when the first rule is written |
| `design/` | Design decision documents |
| `research/` | Research analyses |
| `reflection/` | Task retrospectives |
| `completed/` | Close-out documents for finished tasks |
| `.local/` | Git-ignored scratch cache. Never a source of truth |

A folder appears when something is first written into it, so a new project does not show all of these. There is **no registry file to keep in sync.** Git is the registry: the task list is `git ls-tree` on the metadata branch, progress is `git log`, and in-flight work is read from branch tips.

**Re-running `/sparkle:ignite`** refreshes the Sparkle files after Sparkle itself updates. It checks the profile with one script run and sends an explorer back only for a source that changed or a question still open.

**Ignite runs on Sonnet at medium effort**, whatever model your session uses, and so do its explorers. It does not run C4 inside itself.

**`/sparkle:ignite` takes no arguments.** The browser-test setup is not part of it: the first time `/sparkle:verify` walks a project, it runs a short interview that fills `.sparkle/e2e-config.md` (base URLs, login strategy, test accounts per role, viewport presets, parallelism cap, screenshot retention), then drafts `.sparkle/ux-patterns.md` from the live app for the UX-conformance check. Hand-writing either file first is equally supported. With nobody to answer (a headless run), verify prints SETUP NEEDED and stops. Both files ride the `chore/sparkle-admin` PR.

---

## 5. Scout, steps and the workflow

Every request goes to **Scout** before anything is built. Scout reads the code the request touches, measures it, and splits the work into session-sized tasks. You approve the list, unless it is a single task that keeps every check (tests first, verifier, standards, adversarial) and keeps `verify`: then there is nothing to approve, so it is saved without a question and you are shown the steps. Each task then lists the steps it keeps and the steps it drops, each drop with a reason. That list decides which command starts it:

| The task | Typically | Path |
|---|---|---|
| **drops `spec`** | At most 3 files, no open design question | `/sparkle:build <slug>` → `/sparkle:verify` → `/sparkle:close` |
| **keeps `spec`** | Anything else | `/sparkle:spec <slug>` (design options inside it, if a decision is open) → `/sparkle:build` → `/sparkle:verify` → `/sparkle:close` |

The steps are `spec`, `build`, `verify` and `close`, plus build's quality steps (`tests-first`, `verifier`, `standards`, `adversarial`). An open design question becomes its own task, ahead of the tasks that need its answer. It keeps only `spec` and `close` ("a decision, no code"), and its close-out still unblocks the tasks waiting on it.

Each task also has a `type`, the kind of change: `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci` or `chore`. It is the first word of the task's branch (`fix/fix-login-button`) and of its PR title. Scout's graph check refuses a task with no type, or one outside that list.

**Success criteria.** A feature spec lists its success criteria in the feature file's `success_criteria:` (`SC-1`, `SC-2`, ...), and each task names the ones it `covers`. Scout's graph check (rules G1 to G17) fails when a criterion has no task, or a task names one that does not exist. A feature with no `success_criteria:` has nothing to cover, and its tasks carry `covers: []`.

**A task that drops `spec` has no phases.** `/sparkle:build` runs its quality steps in one pass: the steps its task keeps (a test-writing agent and one run of the affected tests, then the verifier, the standards agent and the adversarial verifier), then one commit that `scripts/commit-guard.sh` checks. It writes one Trust Ledger block with no phase number. `/sparkle:verify` and `/sparkle:close` are required: verify runs the finished work the way a user would and writes a short capture of how the task went, and close needs that capture, because its close-out document is what unblocks the next task. `/sparkle:reflect` is an optional deeper look.

**A task that turns out bigger than Scout said** is stopped, not quietly grown. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>`.

### The plan is the tracker

Sparkle keeps no record of where a half-finished task stopped. What you track is Scout's plan, and `/sparkle:go` reads where every task stands from git:

| State | How git says so |
|---|---|
| **done** | The task's close-out, `.sparkle/completed/<slug>-closeout.md`, is on the metadata branch. The row also shows the model and tokens used |
| **in progress** | A `<type>/<slug>` branch exists. The row names the branch, who owns it, and the step it is at |
| **ready** | Not started, and every task it waits on is done |
| **blocked** | Not started, and a task it waits on is not done |

Order between tasks is Scout's `blocked_by`. Order inside a task is the build pipeline's step sequence, and a phase starts only once the previous one is approved (`scripts/phase-approval-check.sh`).

**If a run stops part-way,** run the command again. `/sparkle:build` builds the first unchecked phase in `## Implementation Roadmap`. Claude Code's own `/resume` picks a session back up.

**One opening, not fifteen.** Every command runs the same entry sequence, written once in `context/preflight.md`: context line, discovery, version check, clean-tree check, slug, branch sync, checkout, phase gate, rules index. A step that does not apply to a command is not run.

**The version check** stops a command only when the project's Sparkle files are from an older *major* version than the installed plugin; run `/sparkle:ignite` to update them. A minor or patch difference never stops it, and neither does a pre-release stamp (one with a `-` suffix). `/sparkle:ignite` and `/sparkle:doctor` skip the check.

---

## 6. Sparkle command reference

Every command starts with `/sparkle:`. `<angle>` = required, `[square]` = optional.

### `/sparkle:go` — start here

Works out where your work stands and what to run next. If unsure, type this.

```
/sparkle:go                 # read project state, run the next logical step
/sparkle:go status          # what everyone on the team is working on, and the sparkle profile
```

`go` is a query. It reports where work is without moving it, and records nothing. When it dispatches to a mutating command, that command runs its own full opening checks. Guidance comes from the plan view (`scripts/scout-ready.sh`), not a hand-kept routing table.

### `/sparkle:build "<request>"` — small fixes, straight through

```
/sparkle:build "Fix the typo in the welcome email subject line"
/sparkle:build "<request>" [--slug <slug>]
/sparkle:build <slug> --ci-repair
```

Scout sizes the request. If it is one small task that needs no approval, it is saved without a question, you see its steps, and the build carries on at once. Sparkle makes a slug (`fix-typo-welcome-email-subject`), a branch (`fix/fix-typo-welcome-email-subject`) with its worktree, and a task file. Then, in one pass: a test proving the correct behaviour, the fix, a run of the affected tests, and the verifier, standards and adversarial checks (Scout may have dropped any of these, with a reason you approve). It commits, the commit check confirms each kept check's agent ran, and it suggests `/sparkle:verify`. If the work is bigger, or the graph needs your approval, Scout's tasks are saved and shown, and Sparkle names the next command (`/sparkle:spec <slug>` for a task that keeps spec). `--ci-repair` takes a task whose open pull request has a failing check and repairs it: the failing log goes through the same root-cause-first loop, with three attempts per pull request, counted in git (`context/ci-repair.md`).

If the project opted in to the Story Complete gate, the verifier runs it on this path. If Scout dropped the verifier, the build is told to run `spec-gate.sh` itself before committing. Acting on the result is an instruction, not enforced (sections 14 and 17).

### `/sparkle:spec <idea>` — talk an idea into a plan

```
/sparkle:spec I want users to reset their password by email   [--offline]
```

Free text gets a one-question-at-a-time conversation (if it is unclear whether you want to build something or settle a question, it asks that first, as one multiple-choice question). It loads what Sparkle already knows (the project profile, rules including learned ones, the roadmap, the C4 glossary, earlier tasks) and grounds each question in it. It proposes approaches with trade-offs and walks the design section by section. **Nothing is written until you approve the whole design.** Scout then splits the design into tasks.

On approval it writes the feature spec, `.sparkle/design/<feat-slug>-design.md` (purpose, success criteria, approaches, design), and Scout's task graph, with the success criteria, in `.sparkle/roadmap/<feat-slug>.md`. Both are committed together through the rolling `chore/sparkle-admin` PR; no task branch or task PR is opened. It ends by naming the next task: `/sparkle:build <slug>` if that task drops spec, `/sparkle:spec <slug>` if it keeps it. The task spec hands the design document to the **Spec Writer Agent**, so what you agreed in the conversation is not argued again when each task is specified.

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

### `/sparkle:spec --topic` and `--mode` — settle a question with evidence

```
/sparkle:spec <topic-slug> --topic [--mode landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep]
/sparkle:spec <task-slug> --mode architecture     # research the task first, then spec it
```

For genuinely uncertain, higher-stakes choices *before* committing. It is for choosing between approaches, not for recording a choice already made (a decision already made is recorded by the design options stage of `/sparkle:spec`, below).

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

Output: `.sparkle/research/<work-slug>-<artifact>-options-analysis.md`, and a `-handoff.md` if you choose to pass it on to the task spec. The stage lives in `context/spec/research.md`.

### `/sparkle:spec <task-slug>` — break a task into phases (tasks that keep spec)

```
/sparkle:spec <task-slug> [--mode <mode>] [--offline]
```

Give it a task slug from Scout's graph; given a feature slug, it stops and names that feature's next ready task. The Spec Writer Agent reads the project profile and the codebase and drafts a specification: how the feature is invoked, what success looks like, acceptance criteria, and scope boundaries. **Each field gets a confidence rating (HIGH / MEDIUM / LOW).** Low confidence flags exactly what needs a design decision. You approve, change, or flag it. Then Sparkle writes the implementation plan (its phases).

**One phase is the norm.** Scout sized the task to fit one session, so a task usually has a single phase. When it has more, each phase maps to the specification's acceptance criteria, produces something that can be tested and shown, and the last one delivers the whole entry-to-success flow. Each phase is built and approved before the next starts (section 7).

The plan is held to the **canonical taxonomy** (a fixed vocabulary for acceptance-criteria prefixes, work-item types, and section headers). A script, `taxonomy-lint.sh`, checks it (rules T-001 to T-010) and gates both spec and build.

### Design options — settle a design decision (inside `/sparkle:spec`)

There is no design command. When a task's file lists an open design decision (or Scout split out a decision-only task), `/sparkle:spec <slug>` runs the design stage (`context/spec/design-options.md`) before it writes the phases. It runs focused design agents, each in its own context: **Architecture**, **User Journey**, **UI/UX**, and **Algorithm**. It explores two to four options and records which you chose and why, in `.sparkle/design/<slug>-...md`. You approve before any code. Build refuses to start if a required design phase is not complete.

### `/sparkle:build` — one phase, tests first

```
/sparkle:build <slug> [--offline] [--fresh]
```

For a task that keeps `spec`, builds **exactly one phase**, then stops for your approval. Run it again for the next phase until every phase is built. (A task that drops `spec` runs in one pass, above.) `--offline` skips the fetch and shows a "cached refs only" warning. `--fresh` forces a fetch. Section 7 covers the whole pipeline.

One phase at a time is the only mode for a task with phases. Each phase runs the affected tests; the full test suite runs once, at `/sparkle:verify`, or in the last phase when the task drops verify.

### `/sparkle:verify` — run it the way a user would

```
/sparkle:verify <slug | journey-id>
        [--sections csv] [--skip-ux-check] [--max-tabs N] [--persona-override role=email,...]
```

One job: does the finished work hold up for a real user? It is a required stage of every task. A web app gets a browser walk through its documented journey. A project with no journey document gets its real entry point run instead (the command or request recorded under `### Run` in `profile.md`, or one verify finds in `package.json`, `pyproject.toml`, a `Makefile` or the main file), with the task's user-visible acceptance criteria checked against what comes back. It first runs the full test suite once. Either way it writes a report, `.sparkle/e2e/e2e-<slug>.md`, and then a short **capture** of how the task went (below). The lint, type, build and test checks run inside `/sparkle:build`, and the taxonomy lint runs at the end of `/sparkle:spec` (or by hand with `bash scripts/taxonomy-lint.sh <task-file>`). A leading `e2e` word (`/sparkle:verify e2e <slug>`) is ignored, with a one-line notice.

Scout can drop verify for a task (a docs-only change, say) by listing `verify: <reason>` in the task's `dropped` in the graph. Dropping it is something only a human approves: the gate prints `approval  required` and the reason is shown in its own marked row. Close accepts that approved drop in place of a passing report; a `**Verify dropped**` line in the task file no longer counts.

**Checks that need the running app.** Latency has the cadence `verify`: build writes its evidence line `pending`, and verify fills it in (`scripts/latency-apdex.sh --verify` for an API, Core Web Vitals through `scripts/web-vitals.sh` for a UI, then `scripts/quality-evidence.sh --verify`). A line still pending when the task closes reads "not covered".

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

Every finding must carry evidence (screenshot, console, network, DOM, or axe violation). On a PASS, an **E2E spec writer** also produces a framework-agnostic E2E test spec for the next build to implement. Outputs: `.sparkle/e2e/e2e-<slug>.md`, `.sparkle/e2e/spec-<slug>-e2e.md`, and `.sparkle/e2e/artifacts/<run-id>/`. The first walk in a project also runs the E2E setup interview and drafts `.sparkle/ux-patterns.md` (see section 4).

### `/sparkle:reflect` — an optional deeper look back

```
/sparkle:reflect <slug> [--offline]
```

Optional, and run after all build phases. It evaluates the implementation and how well the Claude Code setup worked, summarises session metrics and lists learnings. It does not write rules: `/sparkle:close` turns the capture (and this reflection, when there is one) into terse, topic-scoped rules in `.sparkle/agent-rules/_learned/` (section 10). Output: `.sparkle/reflection/<slug>-reflection.md`.

Session logs and telemetry are written only when `SPARKLE_SESSION_LOGS=1` is set (for example under `env` in `settings.json`; ignite copies no logging script into your project, the plugin's own hook runs it). Also set `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` (for example `30000`): Claude Code gives a session-end hook 1.5 seconds, and a timeout set on a plugin's hook does not raise that ([hooks reference](https://code.claude.com/docs/en/hooks#sessionend)). Turn it on **before** the work you want reflected on: a log is written when each session ends. `/sparkle:reflect` is the only reader.

### `/sparkle:close` — close out and open the PR

```
/sparkle:close <slug> [--offline]
```

Needs the capture from `/sparkle:verify` on the branch (written even when the graph dropped verify). Does six things: writes a close-out document to `.sparkle/completed/`; consolidates learnings into `_learned/`; marks the task COMPLETE; routes bookkeeping; opens (or extends) the task branch's PR to the target branch, titled `<type>(<slug>): …` when the project uses Conventional Commits; and cleans up the worktree. **It never merges into a protected branch locally.** The PR body leads with intent, then the story, then verification, then the trust package (section 8). A script checks the body shape. Read the PR link it prints, and merge when happy.

### `/sparkle:c4` — map a codebase

```
/sparkle:c4 [--refresh] [--scope <path>] [--levels code,component,container,context]
            [--no-glossary] [--no-backlink] [--max-parallel-walkers N] [--exclude <pattern>]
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
 BACKLINK    parent and child cross-references between the docs
   ▼
 VERIFY      independent check: coverage, drift, and an IaC re-walk
```

It is **safe to re-run**: a content-hash manifest means only changed folders are re-walked. Hand-written content inside `USER-MANAGED` marker blocks is kept, and if a regeneration would remove or materially change other hand-curated entries, it writes a proposal and asks you. `--accept-all` and `--reject-all` skip prompts in CI. It also produces a **glossary** of project terms (`c4-glossary.md`) that planning and the naming check use. Build never runs C4 and does not check its docs for drift; re-run `/sparkle:c4` when you want a refresh.

### `/sparkle:doctor` — health check

```
/sparkle:doctor [--normalize] [--dry-run]
```

On demand only, never automatic. Reports green, yellow, or red for each check, with a one-line fix.

It covers the config file, `.gitignore`, the PR command-line tool, orphan branches and worktrees, whether the metadata branch is current, uncommitted Sparkle edits, structure and naming drift, PR labels, files still carrying template text, context weight, glossary staleness, old E2E paths, mutation config, `quality.md` (C17), the generated CI file (C18), and line numbers in docs (C19). `commands/doctor.md` lists every check.

`--normalize` fixes structural drift (wrong place, duplicate, misnamed Sparkle files), through the normal PR process. `--dry-run` previews. It never silently rewrites your project.

### The typical path

```
drops spec     /sparkle:build <slug> (one pass) ─► /sparkle:verify ─► /sparkle:close

keeps spec     /sparkle:build "<request>" (Scout splits it, you approve)
                ─► /sparkle:spec <slug> (design options inside it if a decision is open)
                ─► /sparkle:build (repeat per phase) ─► /sparkle:verify
                ─► /sparkle:close          (/sparkle:reflect is an optional extra before close)

Any idea     /sparkle:spec <idea> ─► (it figures out the path)
```

---

## 7. Inside `/sparkle:build`

`/sparkle:build` runs one phase in your session. The session runs the gates and steps below and hands each step's work to an agent at its own tier; it asks you to approve the phase at the end. On a multi-phase task, a fresh session per phase keeps the context small.

### Before it starts: the phase gate

The build refuses to start unless:

1. **Taxonomy is clean.** `taxonomy-lint.sh` exits clean. Warnings do not block. An unreadable allow-list blocks like an error.
2. **The task has a plan.** The Implementation Roadmap has at least one real phase. (A task that drops `spec` has no Implementation Roadmap and is built in one pass, not through this gate.)
3. **Design is done.** Every design decision the task file lists as required is complete (the design options stage of `/sparkle:spec`).
4. **A universe exists, if the project opted in** (Story Complete; section 14).
5. **Every phase already built is approved.** `scripts/phase-approval-check.sh` finds a Trust Ledger block and an approved gate for each ticked phase.

It also fails fast when a path the plugin's own files point at is missing.

### The pipeline

```
 ┌──────────────────────────────────────────────────────────────────────────┐
 │ 0.5 WORKTREE        worktree + branch (a script creates it, not free-hand)│
 │ 3   TDD AGENT       write failing tests FIRST (RED), then the code (GREEN)│
 │                     in one context. RED gates GREEN                       │
 │ 7   VERIFY          7.0 one run of the affected tests; a failure goes     │
 │                     back to the TDD agent: root cause, then fix.          │
 │                     Then the verifier: build + lint (the full suite is    │
 │                     run once, at /sparkle:verify),                        │
 │                     + the Story Complete spec check if configured (7.4).  │
 │                     One fix budget of 2 for the whole step                │
 │ 8a  STANDARDS AGENT your rules + the lenses pasted into its prompt, one   │
 │                     per quality dimension that applies: security,         │
 │                     architecture, errors, naming, change scope            │
 │ 8b  ADVERSARIAL     attacks the tests: mutation + edge cases, plus fault  │
 │     VERIFIER        injection, contract or characterization tests when    │
 │                     the diff calls for them                               │
 │ 9   DOCUMENTATION   inline comments; the profile's commands, layout,      │
 │                     testing, stack and personas, if the phase changed them│
 │ 10  RECORD          tick the phase; Trust Ledger block + quality evidence │
 │                     lines                                                 │
 │ 11  COMMIT          atomic commit, guarded by a script; pushed, no PR     │
 │ 12  PHASE GATE      show the evidence, ask the human, record the verdict  │
 └──────────────────────────────────────────────────────────────────────────┘
```

| Stage | What it really does |
|---|---|
| **TDD agent** | Tests are written first and must fail. Then the minimum code makes them pass. Only affected tests run, not the whole suite (that runs once, at `/sparkle:verify`) |
| **Affected tests** | One run of the tests the change can affect, right after the TDD agent. A failure goes back to the TDD agent's fix loop, inside Step 7's ceiling of 2 fixes |
| **Integration verify** | Runs build and lint, plus the checks whose cadence is the phase, and runs the **whole** suite only in the last phase of a task that drops `verify`. Returns a structured verdict and makes no gate decision. The build session decides. It also lists any command your GitHub workflows run that it did not (`ci-parity.sh`), as a report that never stops the build |
| **Standards agent** | Read-only (it cannot edit). Checks the diff against `agent-rules/` and each **lens** the session pastes into its prompt: one per quality dimension that applies (security, architecture, error handling, naming and the rest), chosen by `quality-lenses.sh` from your `quality.md`. It reports one result per lens. The commit is refused if a lens was not sent |
| **Adversarial verifier** | **Mutation testing**: it makes small deliberate breaks in the changed code and checks that a test notices. It also writes edge-case tests and must prove each one catches a break. When a script (`adversarial-techniques.sh`) says the diff calls for it, it also injects faults into error handling, breaks the contract at a service boundary, or pins the old behaviour (characterization). A real defect blocks. A mutant that survives is logged, not hidden |
| **Record** | The session writes the phase's Trust Ledger block, and `quality-evidence.sh` adds one line per quality dimension: what checked it, what it measured, the threshold, the result (or why it was skipped or not covered). A dimension whose cadence is `verify` is written `pending` and filled at `/sparkle:verify`; one that runs nightly, weekly or at release reads `skipped — runs <cadence>, not per phase` |
| **Commit** | A script (`commit-guard.sh`) catches anything written to the wrong tree or reported but missing from the commit, and checks each kept agent ran and the standards agent got every lens. A self-healing ladder re-dispatches the responsible agent, and only then asks you |

### The Iron Law of debugging

**No fix without a root cause first.** Any loop that repairs an *unexpected* failure follows four phases in order and edits no source until it has a root cause (or escalates):

1. **Reproduce.** Narrow the failure to the smallest command that fails on demand, and confirm it fails.
2. **Investigate the cause.** Read the failing assertion, the code path it really runs, the logs and the stack trace. Establish what *happened*, not what should have.
3. **Analyse the pattern.** Do several failures share one cause? Check against causes already ruled out.
4. **Hypothesise, then try to break it.** State the cause, name an observation that would prove it *wrong*, and make that observation **before** editing anything.

Only when that observation fails to disprove the cause does a fix begin, and the fix must be the one the cause predicts. A hypothesis is eliminated by an observation, never by a failed patch. Debug lines carry a `[DEBUG-xxxx]` tag so they can all be removed before commit, and captured artifacts are redacted of secrets.

It forbids symptom fixes (changing code until the message disappears), guesswork, and fixing before evidence. A script (`investigation-guard.sh`, rules I1–I9; I9 is the cap of 2 fixes per loop) checks the iteration logs and gates Steps 7, 8a and 8b, and the one-pass path of a task that drops `spec`. It does **not** apply to building something not built yet, nor to a failure whose cause arrives with it (a linter names the rule and line).

### The human gate

After each phase, Sparkle shows the **trust ledger** as returned, never summarised: the verifier result, standards result, mutation score and survivors, what was deliberately not tested. You approve the phase against that evidence. Your verdict is recorded, which becomes data for later learning.

### Resuming and parallel tasks

Crash, closed terminal, network drop: run the command (or `/sparkle:go`) again. `/sparkle:build` picks up at the first unchecked phase, and `/sparkle:go` shows which tasks are in progress and at which step. Several tasks can be in progress at once, since each lives on its own branch and worktree.

---

## 8. The trust package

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

## 9. The `.sparkle/` folder, branches, and where files land

### Sparkle files

| File | Role |
|---|---|
| `profile.md` | Project context. A fact about the project lives in the project's own docs and the profile points at it; commands and known failures live only in the profile |
| `quality.md` | Optional. The quality dimensions the project holds itself to, each with its mode and standard. Quality targets live only here |
| `tasks/<slug>.md` | Per-task: Specification, Test Strategy, Implementation Roadmap, Trust Ledger, Guard & Recovery Log |
| `roadmap/` | Feature files (frontmatter: version, status, and Scout's `tasks:` graph) and one file per version |
| `design/`, `research/`, `reflection/`, `completed/` | Output of design, research, verify and reflect (captures and reflections), and close |
| `sparkle-config.md` | Machine config only. No narrative |

### Branch rules (v2): the core promise

**Sparkle never commits or merges locally into a protected branch.** Every command begins with discovery (fetch plus an index of in-flight branches), refuses to run over uncommitted Sparkle edits, reads state from a branch with `git show <branch>:…`, and routes writes like this:

| Kind of work | Where it goes |
|---|---|
| A task's work | `<type>/<slug>` (`feat/`, `fix/`, `docs/` and so on, from the task's `type` in Scout's graph), in its own worktree |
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

## 10. Agent rules and continuous learning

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

Every command's opening steps rebuild the index when it is stale (`scripts/rules-index.sh`). A script (`agent-rules-select.sh`) picks the rules that match the work, and the build session pastes them into the prompts of the TDD agent and the standards agent; no other agent is handed rules, and neither agent opens a rule file itself. The directory **starts empty**. Add a rule only for a convention the model keeps getting wrong. The index warns when too many rules match the same files (context overload), lists rules that match the same token, and **rejects unsafe rules** (instructions that are not about development, and prompt-injection attempts).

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

You can read, edit, or delete them like any file. Their frontmatter records `derived_from`, `evidence_count`, `last_validated`, `superseded_by` and `kind` (`checkable` when a script could decide whether the rule was followed, otherwise `judgment`). A hook refuses to commit a learned rule that fails the safety scan.

---

## 11. Safety nets: hooks and gate scripts

A **gate script** answers a question with an exit code, never an LLM's opinion. None has an override flag. An unusable argument exits 2 rather than running a weaker check.

### Hooks (registered by the plugin)

| Event | Hook | Does |
|---|---|---|
| Before a shell command | `protected-branch-guard.sh` | Blocks a commit on a protected branch, and anything else that lands one there (merge, revert, cherry-pick, `am`, a pull that would merge) |
| Before a shell command | `secrets-scan-guard.sh` | Blocks a commit or push whose added lines look like a credential |
| Before a shell command | `learned-rules-guard.sh` | Blocks a commit while a learned rule in `.sparkle/agent-rules/_learned/` fails `rules-safety-guard.sh`, staged or in the working tree. The index rebuild only leaves such a rule out of the index; this stops it being committed |
| Before a shell command | `task-commit-guard.sh` | Runs `commit-guard.sh` on a commit of code to a task branch before it is made, and blocks the commit when it fails |
| After a shell command | `test-run-record.sh` | Records each test run's pass or fail and the code it ran on, so `commit-guard.sh` can show the tests failed before they passed. Never blocks |
| After a subagent runs | `dispatch-record.sh` | Records the dispatch, and which lenses and rules it carried, so `commit-guard.sh` can show each kept quality step's agent ran and the standards agent got every lens. Never blocks |
| Permission request (reads) | `auto-approve-plugin-reads.sh` | Skips permission prompts for the plugin's own files |
| Session end | session-end log hook | Writes a transcript log and telemetry, **only** when `SPARKLE_SESSION_LOGS=1` |

These are backstops, not replacements for GitHub's own branch protection or secret scanning. Without `jq` installed, the guards block every `git commit` and `git push`, because they cannot read the command to check it. They deliberately do not hook file reads, because a hook on the hottest path costs more than it catches and gets disabled.

### Gate scripts (`scripts/`)

The scripts a project meets while it works. `CLAUDE.md` § Plugin Structure lists every script in the plugin with its one-line job.

| Script | Question it answers |
|---|---|
| `scout-measure.sh`, `scout-graph-check.sh` | How big are a task's files? Is Scout's task graph sound: fields (including each task's `type`, which names its branch), no loops, every task under its context budget, every step kept or dropped with a reason? |
| `scout-ready.sh` | Where does each task stand? (the plan view behind `/sparkle:go`) |
| `taxonomy-lint.sh` | Is the task file canonical? Gates `/sparkle:spec` and `/sparkle:build` |
| `phase-approval-check.sh` | Does every built phase have its Trust Ledger evidence and an approved gate? |
| `spec-gate.sh` | Is the Story Complete universe present and valid? (opt-in, section 14) |
| `commit-guard.sh` | Did the commit contain what the agents said it did, in the right tree? Did each kept agent run, and did the standards agent get every lens and rule? |
| `investigation-guard.sh`, `adversarial-guard.sh` | Did each fix loop investigate before editing and stay within its cap? Does every test the adversarial verifier kept carry its proof? |
| `quality-topology-check.sh`, `quality-evidence.sh` | Is `quality.md` valid against the registry? What is each phase's evidence line per dimension? |
| `quality-ci.sh` | Write the CI workflow from the quality topology, and check it has not drifted |
| `quality-profile.sh` | The sparkle profile. With `--verdict`: does every enforced dimension meet its target with a fresh reading? Exit 1 names each that does not; it can be a CI step |
| `ci-parity.sh` | Which commands in your GitHub workflows did the build not run? (a report, never a gate) |
| `pr-body-guard.sh` | Does the PR body match the required shape? (also runs in CI) |
| `rules-index.sh`, `agent-rules-select.sh`, `rules-safety-guard.sh` | Build the rules index; pick the rules for a dispatch; is a rule file safe? |

## 12. Subagents and model tiers

Sparkle hands each job to a focused **subagent** that receives only the context it needs and reports back. You never talk to them directly. Two benefits: quality (a test-writer is not distracted by implementation), and cost (cheap models for mechanical work, strong models for real judgment).

| Agent | Takes in | Hands back | Model (effort) |
|---|---|---|---|
| Scout | A request and the code it touches | A proposed split into session-sized tasks (read-only) | Opus (medium) |
| Spec Writer | The project profile and codebase | A drafted specification, each field confidence-rated | Opus (high) |
| Architecture, User Journey, Algorithm design | A component and its constraints | Two to four options and a justified decision | Opus (high) |
| UI/UX design | A flow to design | Interface options | Sonnet (medium) |
| TDD Agent | One phase's acceptance criteria | Failing tests, then the code that passes them | Set per task by Scout (`scripts/task-model.sh`); Sonnet (medium) if unset |
| Verifier | The built phase | Test, build, lint (and spec) verdict | Haiku (medium) |
| Standards Agent | A phase's diff and its lenses | One result per lens, Blockers first | Sonnet (low) |
| Adversarial Verifier | A diff and its tests | Mutation score, survivors, proven edge-case (and fault-injection, contract or characterization) tests | Opus (high) |
| Documentation Agent | The finished phase | Inline comments, profile updates | Haiku (medium) |
| E2E Walker, Synthesizer | A journey and a live app | Findings, then one deduped report | Sonnet (high) |
| E2E Spec Writer | A passing run's vetted telemetry | A framework-agnostic test spec | Haiku (medium) |
| UX Walker | A live app URL | A first draft of `ux-patterns.md` | Sonnet (high) |
| C4 Code, Glossary aggregator, Backlink, Verifier | Source folders or finished docs | Per-folder docs, merged lists, cross-references, drift report | Haiku (medium) |
| C4 Component, Container, Context | Lower-level docs | Layered architecture docs | Sonnet (high) |
| Research framing, lanes | A research question | Ambiguity map, graded evidence | Sonnet (medium; the deep-research probe high) |
| Research synthesis, adversarial, first-principles | The evidence | Verdicts, challenges, assumption audit | Opus (high) |
| Reflection Agent | A finished task | Retrospective and extractable lessons | Sonnet (medium) |

The commands themselves run on your session's model, except `/sparkle:ignite` and `/sparkle:c4`, which set their own (Sonnet, medium effort). Every dispatch names the model and effort it runs at, in the first two letters of its description (for example `SM · …`). Tier choices for the agents, and their reasons, are in `context/model-selection-strategy.md`.

**Least privilege.** Each agent gets only the tools its job needs. The Standards Agent, for example, has no Write or Edit tool: it can read and report, not change code. The deterministic gates (commit guard, investigation guard, adversarial guard) use **no model at all**.

---

## 13. Configuration reference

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

A person can point their own worktrees elsewhere with one path in the git-ignored `.sparkle/.local/worktree_root`; `scripts/worktree-root.sh` is the one place that resolves it.

### `## E2E`
Project-wide defaults for the browser walk in `/sparkle:verify`. All optional. The section is added by `/sparkle:verify`'s first-run setup; until then `/sparkle:verify` uses built-in defaults, or stops with SETUP NEEDED when nobody can be asked.

| Key | Values | Default meaning |
|---|---|---|
| `default_sections` | `happy`, `mobile`, `negatives`, `errors`, `all` | Used when `--sections` is not passed (e.g. `happy,mobile`) |
| `default_skip_ux_check` | `true` / `false` | Treat `--skip-ux-check` as on |
| `default_environment` | a name from `e2e-config.md` | Which environment to use |
| `artifact_git_policy` | `ignore` / `commit` | Whether screenshots and GIFs are committed |

### `## Story Complete`

| Key | Effect |
|---|---|
| `universe_path` | Repo-relative path to the universe folder, e.g. `universe/my-product`. Set → the opt-in spec gate turns on (section 14). Empty or absent → off, nothing changes |

### `## Scout`

| Key | Effect |
|---|---|
| `context_budget_sonnet`, `context_budget_opus` | The most context, in tokens, one task may need. Absent means 400000 (40% of a 1M-token window). `scout-graph-check.sh` fails a task whose estimate is over it, and Scout splits it. Read from the copy on your default branch (`origin/HEAD`), never your working tree's, so a change counts once it is merged; with an `origin` remote but no `origin/HEAD`, the gate stops and tells you to run `git remote set-head origin --auto` |

### Environment settings

| Setting | Effect |
|---|---|
| `SPARKLE_SESSION_LOGS=1` | Turns on session logs and telemetry (off by default since 9.3.0). Set it before the work you want `/sparkle:reflect` to read |
| `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` | Plugin install clones over HTTPS, not SSH |

---

# Part 4 — Using Them Together

## 14. The Story Complete gate in Sparkle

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
 /sparkle:build (task drops spec) ── the verifier runs the same check; the commit check
                              confirms the verifier ran (not what it decided).
                              Verifier dropped: the build is told to run it itself
```

### Set it up

1. **Install Story Complete's engine** where your PATH can find it (section 2):
   ```bash
   pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@<tag>"
   nsm-validate --help
   ```
   If it is missing, the gate stops with `spec: ERROR` and prints this install line.
2. **Keep the universe inside the repo Sparkle is building.** `universe_path` is repo-relative, for example `universe/my-product`.
3. **Set the key** in `.sparkle/sparkle-config.md`. `/sparkle:ignite` offers this when it finds a universes folder (by `nsm-context root`, a `.story-complete.toml`, or a `universes/` folder): it asks which universe to gate on, writes the key, and confirms it with `spec-gate.sh --presence`, showing the `spec:` line. If nobody can be asked, it writes nothing and tells you how to set the key. The by-hand form:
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
| `spec: FAIL (…)` | 1 | **The spec has a problem** | Fix the spec |
| `spec: ERROR (…)` | 2 | **The setup is wrong**, or there is nothing to validate | Fix the setup: install the tool, fix the path, add nodes |

**FAIL and ERROR both stop the work, and they are kept apart on purpose.** FAIL sends someone to fix the spec. ERROR sends them to fix the setup. Mixing them sends one of the two people to the wrong place.

ERROR covers: validator not installed; folder missing; folder holding no node files; a path outside the project; the validator's own exit 2 ("cannot tell you anything trustworthy"); a crash; and a usage error.

### What the script checks itself

Two things it does not trust `nsm-validate` to catch:

- **The folder exists.** `nsm-validate --path X` exits 1 for a missing folder, which is the "spec problem" code for a "you ran it wrong" problem. Checking first means a 1 from the validator can only mean the spec.
- **The folder holds at least one node file.** An older engine can report `Overall: PASS` over an empty directory. A node file is a `.md` whose name starts with a node prefix (`character`, `location`, `object`, `scene`, `story`, `arc`, `rule`, `condition`, `eval_result`, `universe`). A README next to the nodes does not count.

There is no override flag. Any argument it cannot use exits 2 rather than running a weaker check.

### What a PASS does **not** mean

A spec PASS means the universe is present and internally valid. It does **not** mean your tests cover the universe. Linking tests to scenes is Continuity (section 2). Sparkle does not yet call it. The PR's trust package says this plainly under **Not covered**.

### How the pieces line up

| Concern | Story Complete | Sparkle |
|---|---|---|
| What must be true | Universe nodes | — |
| Is the spec coherent? | `nsm-validate` (Passes 1–4) | Calls it at build entry and at Step 7.4 |
| Are the tests good? | — (Continuity can check coverage) | TDD, mutation testing, adversarial tests |
| How work is sequenced | — | Phases, gates, human approval |
| Test commands, frameworks | **Never** in a node | `profile.md` |
| Evidence for a reviewer | `eval_result` nodes (when Continuity runs) | Trust package in the PR |

---

## 15. A worked example, start to finish

A team is adding "reset a password by email". They keep their spec in `universe/acme` inside the same repo as the code.

### Step 0 — one-time setup

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@<tag>"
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
/sparkle:spec Password reset by email, matching universe/acme
```

Approve the design. Sparkle writes the design doc, and Scout splits the work into tasks in the feature's roadmap file; both go through the rolling `chore/sparkle-admin` PR. Say Scout proposes one task, `reset-by-email`, that keeps spec. The feature spec ends by naming the next command (`Next likely: /sparkle:spec reset-by-email` for a task that keeps spec):

```
/sparkle:spec reset-by-email         # acceptance criteria, tests and phases; you approve
/sparkle:build reset-by-email        # phase 1
```

What happens, in order:

1. **Phase gate.** Taxonomy lint passes, the plan exists, and `spec-gate.sh --presence` says `spec: ready`.
2. The TDD agent writes a failing test for phase 1, then the code. The affected tests run once.
3. **Integration verify** runs the affected tests again, build, lint, and `nsm-validate --path universe/acme` (the whole suite runs once, at `/sparkle:verify`). The verifier prints `spec: PASS (…)`.
4. The standards agent checks the diff. The adversarial verifier mutates the diff and proves its edge-case tests catch breaks.
5. A guarded commit. Sparkle shows the **trust ledger**, and you approve phase 1.

Run `/sparkle:build reset-by-email` again for each remaining phase.

**If someone edits the spec and breaks it mid-way**, the next phase's Step 7.4 prints `spec: FAIL (…)` and the work stops until the spec is fixed.

### Step 3 — verify, close

```
/sparkle:verify reset-by-email        # drive a real browser through it (the first walk asks the E2E setup questions), then write the capture
/sparkle:close reset-by-email         # close-out docs, lessons become learned rules, PR with the trust package
```

The PR has the intent, the story, the verification, and the trust package, including a **Spec** line and a **Not covered** list that says the tests were not checked against the universe. If you also set up Story Complete's own CI merge gate in this repo (see its spec-repo template, section 2), CI validates the universe again on the PR.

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

## 16. Troubleshooting

### Story Complete (as it shows up in Sparkle)

| Symptom | Cause and fix |
|---|---|
| `nsm-validate: command not found` (or `spec: ERROR … not installed`) | Installed but not on PATH, usually from `pip install --user` on Windows. Reinstall with `pipx` (section 2) |
| `universes directory not found`, or a root that does not exist | Wrong folder, or your layout is not `universes/`. Run `nsm-context root`, and declare the root in `.story-complete.toml` |
| Passes on my machine, fails in CI | Different engine versions. Pin the same tag in both |
| Python errors about `tomllib` | Python is older than 3.11 |
| Validator output names an unresolved `contradicts` link | Resolve the conflict between the two nodes; deleting the link only hides it. Story Complete's [authoring docs](https://github.com/marc-gardiner/story-complete/blob/main/docs/AUTHORING.md) cover how |
| Red X on the PR but it still merges | Branch protection does not require Story Complete's validate check. Tick it in the repo's settings |

For anything else in the validator's output, see the checks in [docs/BUSINESS-RULES.md](https://github.com/marc-gardiner/story-complete/blob/main/docs/BUSINESS-RULES.md).

### Sparkle

| Symptom | Cause and fix |
|---|---|
| Command not found after install | Start a new session or run `/reload-plugins`. Check `claude plugin list` |
| `enable` "worked" but nothing is there | `enable` reports success even when nothing installed. Trust `claude plugin list` |
| `Permission denied (publickey)` on install | Set `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` in `~/.claude/settings.json`, re-run |
| A command refuses: "uncommitted Sparkle edits" | Deliberate. Commit or discard edits inside `.sparkle/`, then re-run. Ask Claude if unsure how |
| A task is bigger than Scout said | Sparkle stops rather than growing it. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>` |
| `PHASE GATE FAILED: taxonomy violations` | Run `bash scripts/taxonomy-lint.sh <task-file>` for the report, fix the ERRORs (warnings do not block) |
| `PHASE GATE FAILED: no implementation plan` | Run `/sparkle:spec <slug>` first |
| `PHASE GATE FAILED: required design decisions not complete` | Run `/sparkle:spec <slug>` (its design options stage)  |
| `PHASE GATE FAILED: … Story Complete universe that cannot be validated` | The project set `universe_path`. Fix what the message names (path, empty universe, or install `nsm-validate`), or clear the key |
| Build stopped with `spec: FAIL` | The spec has a problem. Run `nsm-validate --path <universe_path>` and fix it |
| Build stopped with `spec: ERROR` | The setup is wrong. Install the tool or fix the path |
| `SPARKLE VERSION MISMATCH` | The project's Sparkle files are from an older major version. Run `/sparkle:ignite` |
| I don't know what to run next | `/sparkle:go` |
| Claude crashed or I closed the terminal | Run the command again, or `/sparkle:go` to see where each task stands. `/sparkle:build` picks up at the first unchecked phase |
| `/sparkle:reflect` has no session data | Session logs are off by default. Set `SPARKLE_SESSION_LOGS=1` before the work you want reflected on |
| Something feels off with branches or PRs | `/sparkle:doctor`. Add `--normalize` to fix structural drift via a PR |
| Leftover folders and branches | `git worktree prune`, then `git branch -d <branch>` |
| E2E run fails to start | Run `/sparkle:verify` and answer its setup questions once to record URLs, logins, and test accounts (headless runs print SETUP NEEDED) |
| A test run is very slow on Windows | The full suite is slow there (verify runs it once per task). Use the filter argument (`bash tests/run.sh <name>`), or run the matching files in a Linux container with `bash tests/pr-checks.sh --filter <name>` |

### FAQ

**Can I run several tasks at once?** Yes. Each task has its own branch and worktree. `/sparkle:go status` shows all of them.

**Do I have to use the step-by-step commands?** Mostly, yes. `/sparkle:spec <idea>` or `/sparkle:build "<request>"` turns a request into a task graph, and `/sparkle:go` tells you which command each task needs next.

**Does Sparkle need Story Complete?** No. Leave `universe_path` empty and it is never used.

**Does Story Complete need Sparkle?** No. It is a separate package that works with any builder, or none.

**Can Sparkle check my tests against the spec?** Not yet. See section 17.

**Where do I see what was verified?** After every phase, the trust ledger. At the end, the PR's trust package.

---

## 17. Honest limits and what is planned

### Today

| Area | State |
|---|---|
| Sparkle and Story Complete | The opt-in validity gate (ROADMAP.md Phase 18a) is built: `spec-gate.sh`, the verifier's `spec:` line, the build entry check, and ignite's offer. It proves the universe is present and valid. It does **not** prove tests cover it |
| Test coverage against the spec | Story Complete has the Continuity tools. They are **not wired into Sparkle** (Phase 18b is open) |
| One-pass check (task drops spec) | In `/sparkle:build`, the verifier runs the spec gate, or the command is *told* to run it when the verifier was dropped. Nothing enforces acting on the result |
| Warn handling in the gate | The gate is binary. A spec WARN passes as "PASS with warnings". A distinct WARN state is planned (Phase 77) |
| First real run | Sparkle has not yet run end to end on a real project. The first run is planned on Story Complete itself, with the gate on (Phase 15) |
| Platform | Claude Code only |
| Model judgment | The gates that run code rest on something that ran. Sizing a task and judging a spec still lean on the model |
| Quality dimensions | A registry of 53 dimensions; a project picks its own in `.sparkle/quality.md` (14 enforced and 3 advised by default). `docs/quality-dimensions-coverage.md` says which have a checker |

### Planned (not built)

| Item | What it would give you |
|---|---|
| **Test Continuity (Phase 18b)** | The gate also calls Story Complete's Continuity tools, so a phase cannot pass with tests that do not cover the scenes it was built from |
| **Seam 1 (Phase 19)** | Context packs derived from the spec's own links, replacing hand-kept load lists |
| **Seam 4 (Phase 19)** | The spec-writer agent authors typed nodes through Story Complete's tools, and the validator rejects malformed ones. Its authoring half is blocked until learning evidence is measured against outside signals (Phase 22) |
| **Rule promotion (Phase 19, later)** | A learned rule with enough evidence becomes a `rule.` node the validator enforces. Deliberately gated so self-reported evidence is never wired to the validator |
| **Decision maps (Phase 81)** | For large, multi-session work: a shared map of open decisions with a computed "frontier" of decisions that are open and unblocked. Scout's task graph already has `blocked_by` links, so the first step is to decide whether it is a new file type or Scout's graph with decision-shaped tasks |
| **The rest of the quality programme (Phase 87)** | The items its section of ROADMAP.md still lists |

The reasoning for how the two relate, and what is built against what is open, is in `docs/story-complete-integration-design.md`.

---

## 18. Glossary

| Term | Meaning |
|---|---|
| **Adversarial verifier** | Sparkle agent that tries to break the phase's tests with mutation, edge cases and, when the diff calls for them, other attacks |
| **Agent rules** | Standards you write once in `.sparkle/agent-rules/`. The TDD and standards agents are handed the ones matching the files they touch |
| **Arc** | Story Complete: a sequence of stories (an epic). Optional |
| **Assertion (universe)** | A check on the universe node that Pass 4 evaluates (for example, "every X references a Y") |
| **BLOCK / WARN / INFORM** | Validator severities: wrong / a question / context |
| **Branch** | A separate, safe copy of the project for making changes |
| **C4** | A way to document architecture at four levels: Code, Component, Container, Context |
| **Character** | Story Complete: who inhabits the world. Written as a person |
| **Close** | Sparkle: the last stage. Writes the task's close-out, turns its lessons into rules, and opens its PR |
| **Commit** | A saved checkpoint of changes with a description |
| **Condition** | Story Complete: a named, reusable true/false world state |
| **Continuity** | Story Complete: checking tests against the spec (it has other arms; see its docs). Not wired into Sparkle yet |
| **Known Failures** | A list in `profile.md` of tests that already fail on the target branch. The verifier reports them without failing the phase |
| **Contradicts** | A connection saying two nodes' outcomes cannot both be true. Blocks both until resolved |
| **Design** | Sparkle: the step that explores an open question and records which option was chosen, and why (the design options stage of `/sparkle:spec`, written to `.sparkle/design/`) |
| **eval_result** | Story Complete: an immutable record of one scene evaluation run |
| **E2E** | End-to-end testing: a real browser driven through a user journey |
| **Gate script** | A script that answers a question with an exit code, with no override |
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
| **Steps** | The list of steps a task keeps and the ones it drops, each drop with a reason. A task that drops the specification goes straight to a tested fix; one that keeps it gets the specification first. Scout writes the list; you approve it |
| **Roadmap** | Sparkle: the running list of planned features and releases |
| **Rule** | Story Complete: a constraint true everywhere (an NFR) |
| **Scene** | Story Complete: one character, one location, one object, one outcome. It is also the test |
| **Slug** | A short readable ID such as `fix-login-button` |
| **Sparkle profile** | How far each chosen quality dimension is from its target, from the newest readings. In the trust package and `/sparkle:go status` |
| **Story** | Story Complete: an ordered sequence of scenes forming one journey |
| **Scout** | Sparkle's helper that reads the code a request touches, measures it, and splits the work into session-sized tasks for you to approve |
| **Subagent** | A focused AI helper Sparkle starts for one job |
| **TDD** | Test-driven development: write a failing test, then the code that passes it |
| **Trust ledger / trust package** | The per-phase evidence record, and its one-screen PR summary |
| **Universe** | Story Complete: a folder of nodes describing one product |
| **World change** | What is true after a scene that was not true before |
| **Worktree** | A separate folder on disk holding one branch's files |

---

## 19. Cheat sheet

### Story Complete

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@<tag>"
nsm-validate --path DIR                 # check a universe at a path (what Sparkle's gate runs)
nsm-validate --universe NAME            # check one universe by name
nsm-validate --help                     # every flag
nsm-context root                        # what universes folder did the engine resolve?
nsm-context export --universe NAME      # what's already true; what's unfinished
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

### Sparkle

| Want to… | Type |
|---|---|
| Not sure what's next | `/sparkle:go` |
| Set up a project | `/sparkle:ignite` |
| Fix a small thing | `/sparkle:build "<description>"` |
| Talk an idea into a plan | `/sparkle:spec <idea>` |
| Manage features and releases | `/sparkle:roadmap …` |
| Settle an uncertain choice with evidence | `/sparkle:spec <topic-slug> --topic` or `/sparkle:spec <slug> --mode <mode>` |
| Plan phases, or record a design decision | `/sparkle:spec <slug>` |
| Build one phase (or a whole small task) | `/sparkle:build <slug>` |
| Test as a real user (required) | `/sparkle:verify <slug>` |
| Look back more deeply (optional) | `/sparkle:reflect <slug>` |
| Close out and open the PR | `/sparkle:close <slug>` |
| Map a big codebase | `/sparkle:c4` |
| Check health | `/sparkle:doctor [--normalize]` |
| Set up browser testing and UX patterns | `/sparkle:verify` (it asks the first time) |
| See team status | `/sparkle:go status` |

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

### Where to read more

| Topic | Document |
|---|---|
| How Sparkle is built | `docs/technical-guide.md` |
| Why Sparkle is built this way | `docs/guiding-principles.md` |
| The two tools' relationship | `docs/story-complete-integration-design.md` |
| A shorter Sparkle user guide | `docs/user-guide.md` |
| Story Complete setup, authoring, checks and design decisions | The links at the end of section 2 |
