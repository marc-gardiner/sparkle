# Sparkle user guide

**Covers:** Sparkle 24.7.0 (Claude Code plugin)

This guide shows you how to build software with Sparkle, step by step. You do not need to know Git. Each command has a worked example: what you type, what you see and what to do next.

Sparkle is a plugin for Claude Code. One of its helpers, Scout (it splits your request into small tasks), does this first. Sparkle adds a structured way of working and replaces none of Claude Code, Git or GitHub. Those three must already work on your machine.

To learn how Sparkle is built, read the [technical guide](technical-guide.md).

Every example here uses one small project, `hello-world`: a Python command-line program (`hello.py`, tested with `pytest`) that prints a greeting. It is the project Sparkle's own benchmark builds, and a copy lives in [`benchmark/fixtures/hello-world/`](../benchmark/fixtures/hello-world/). Your project will have other file names. The steps stay the same.

---

## Contents

- [What Sparkle does](#what-sparkle-does)
- [Ideas to know first](#ideas-to-know-first)
- [Installing Sparkle](#installing-sparkle)
- [Setting up a project](#setting-up-a-project)
- [Your first task](#your-first-task)
- [A bigger example: a real feature](#a-bigger-example-a-real-feature)
- [Running Scout's plan](#running-scouts-plan)
- [Command reference](#command-reference)
- [What runs behind the scenes](#what-runs-behind-the-scenes)
- [Teaching Sparkle your own rules](#teaching-sparkle-your-own-rules)
- [The checks that cannot be skipped](#the-checks-that-cannot-be-skipped)
- [Troubleshooting and FAQ](#troubleshooting-and-faq)
- [Story Complete (optional)](#story-complete-optional)
- [Glossary](#glossary)

---

## What Sparkle does

An AI assistant that builds a feature on request forgets earlier decisions, loses track of what is done, and writes code with no tests. Sparkle fixes this with three ideas.

- **It writes things down.** Plans, decisions and progress go into a `.sparkle/` folder in your project. Every helper reads that folder, so tomorrow's session starts from the full picture.
- **It proves the work.** Sparkle writes a test that describes "working" before it writes the code. A hook records every test run and refuses a commit unless a failing run came before a passing one. This is called test-driven development (TDD).
- **It matches effort to size.** A typo fix and a payment system should not get the same process. A helper called Scout measures the work and splits it into small tasks first.

The result is work that stays organized, tested and reviewable. A person approves it at set points.

---

## Ideas to know first

Six words come up all the time. Here is what each means.

### Git, branches and commits

Git keeps a history of every change to your project. Each saved checkpoint is a **commit**. A **branch** is a separate copy of the project where changes cannot touch the main version, which is usually called `main`.

Sparkle makes one branch for each task. The first word says the kind of change: `fix/fix-blank-name-greeting` fixes a bug, `feat/hello-world-greeting-arg` adds something, and `docs` branches change documentation. Scout picks that word, and the pull request title starts with it.

### Pull requests

A **pull request** (PR) asks to merge one branch into the main version, with a written description of what changed and why. A person reviews it before the change becomes permanent. Sparkle never commits to the main branch directly, even when you work alone. That way every change to `main` has a PR someone can read first.

Three kinds of PR appear:

- A task PR carries a task's code and its task file.
- One long-lived PR on `sparkle/admin` collects Sparkle's own bookkeeping, such as Scout's task list and roadmap edits. It stays open until you merge it.
- One long-lived PR on `sparkle/learning` collects the rules Sparkle learned from finished tasks. See [Teaching Sparkle your own rules](#teaching-sparkle-your-own-rules).

### The `.sparkle/` folder

`.sparkle/` is the project's shared memory. It holds what the project is, what you are building, what was decided and what is finished. Every command reads it first and updates it as it works.

### Scout and its task list

Scout is the helper that splits your request into tasks. It reads the code the work would touch and counts how big those files are. Each task is small enough for Claude to finish in one session. If a task needs a decision first, such as "how should this screen work?", that decision becomes its own task at the front.

You see the list as a table and approve it, or change it first. Each task lists the steps it keeps and the steps it drops. That decides how much process it gets.

| The task | What it looks like | Process it gets |
|---|---|---|
| **Drops the specification** | Nothing to decide, and either a small change (at most 3 files) or a bug fix whose failing test already exists (Scout names it in `repro:`) | A tested fix in one pass |
| **Keeps the specification** | Anything bigger, or anything that needs a decision | A specification first, then the build |

You never guess the size. Scout measures it.

Scout also reads which files `/sparkle:close` has marked as strained: a file that has grown past the size limit, or that the last few tasks all changed. If a task in the list changes one, Scout either puts a small clean-up task ahead of it or says in one line why not. The approval then shows a `STRUCTURE` table of those files. It is a reading, never a block: you can approve the list as it stands. A project with no finished tasks yet sees nothing new.

### Slugs

A **slug** is a short, readable name for a task, such as `fix-blank-name-greeting`. It is the task's ID everywhere: in branch names, in file names and in the commands you type.

### Worktrees

A **worktree** is a separate folder on disk that holds one branch's files. Sparkle builds each task in its own worktree, so the files you have open are never touched.

The takeaway: Sparkle works in branches, one for each task, and Scout sizes each task, so you never have to guess how much process a change needs.

---

## Installing Sparkle

Run these in your terminal. You can also ask Claude Code to run them.

```bash
# First, add the marketplace Sparkle is published through (once, ever)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Second, install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Third, enable it (if the install already did, "already enabled" is fine)
claude plugin enable sparkle@marc-gardiner-plugins
```

Start a new Claude Code session, or run `/reload-plugins` in one that is open. A plugin installed from your shell loads at the next start ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#install-from-your-shell)). Then check it worked:

```bash
claude plugin list
```

You want `sparkle@marc-gardiner-plugins` in the list, with a `Status` line that shows it is enabled ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#install-a-plugin)).

**You also need these tools.** Python 3, the `gh` command-line tool signed in to GitHub (run `gh auth login`), `jq` and bash. `jq` reads the JSON that Claude Code sends to Sparkle's hooks. Without it, Sparkle blocks every `git commit` and `git push` from Claude Code until you install it. `/sparkle:doctor` check `jq-installed` tells you how.

**If either the add or the install fails with `git@github.com: Permission denied (publickey)`**, Claude Code is downloading over SSH with a key that cannot reach Sparkle's private repository. Your `gh auth login` works over HTTPS. Tell Claude Code to use HTTPS by adding this to `~/.claude/settings.json`, then re-run the failed step ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#add-a-private-marketplace)):

```json
{ "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }
```

**Two more notes.** Check `claude plugin list`, not what the enable command prints. On Claude Code 2.1.317, `enable` reported success for a plugin that was never installed. Also use the full name `sparkle@marc-gardiner-plugins`, because a bare `sparkle` has failed with "not found in any editable settings scope".

To update later, run these two commands, then run `/sparkle:ignite` once in each project ([CLI reference](https://code.claude.com/docs/en/plugins/cli-reference#plugin-update)):

```bash
claude plugin marketplace update marc-gardiner-plugins
claude plugin update sparkle@marc-gardiner-plugins
```

The takeaway: install from the marketplace, check with `claude plugin list`, and install `jq` first, or every commit is blocked.

---

## Setting up a project

Open Claude Code inside your project folder and run the setup command. It is a one-time step for each project.

```
/sparkle:ignite
```

You type this one yourself, because it writes files and git settings in your project. Claude does not start it on its own. It takes no arguments. Run it on Sonnet (`/model sonnet` first): it is recommended there, not forced, and it says so in one line when your session is on another model. A command cannot keep its model past the first agent that reports back, so the switch is yours to make.

Ignite does the following:

- Works out whether the project is new or already has code. On existing code, two helpers read it. One reads the code for commands, layout, tests and stack. The other reads your docs for purpose, principles and architecture. Ignite lists each place your docs disagree with the code in `doc-drift.md`, so the mismatch survives the PR merge.
- Writes `.sparkle/profile.md`, one file that holds what it found. For each thing it cannot find, you choose: point it at a file, tell it now, or say it does not exist. Anything left open becomes one roadmap item, `profile-gaps.md`.
- Writes `sparkle-config.md`, which holds the version stamp and your git settings.
- Adds a short block to your `CLAUDE.md`. The block points every session at `/sparkle:go` and states three git rules. Running ignite again replaces only that block.
- Proposes which kinds of quality your project should be held to, and offers a CI workflow. It writes each only if you say yes.
- Prints a `permissions.deny` block you can paste into your Claude Code settings. It keeps `.env` and `secrets/` out of the model's reach, and ignite writes no settings file itself.
- Commits everything. On a project with protected branches, that means a `sparkle/ignite` branch and a PR.

**Merge the setup PR before your first task.** Sparkle reads its files from your main branch, so no other command sees them until you merge.

You see output like this when ignite finishes:

```
hello-world · ignite done

Project: hello-world
Type: Brownfield
Repository: Poly-repo

Files created/updated:
  Sparkle (.sparkle/):
    - profile.md              - Project profile: purpose, principles, layout, testing, commands
    - roadmap/profile-gaps.md - Open profile questions, one bullet each
    - roadmap/quality-gaps.md - Quality checks that need something first, one bullet each
    - quality.md              - Quality topology [written]
  Git:
    - Init PR: https://github.com/acme/hello-world/pull/41   sparkle:ignite

Before you start:
  Merge the init PR first: https://github.com/acme/hello-world/pull/41

  Start with your idea, shaped into a spec and tasks:
    /sparkle:spec "<your idea>"

Next likely: /sparkle:spec "<your idea>"
```

What to do next: merge the init PR, then run the command on the last line.

### What "quality" means for your project

Passing tests is one kind of quality. Sparkle knows 53 kinds, called quality dimensions: security, accessibility, error handling, page speed and more. Ignite looks at your project and sorts the checks that fit it into three groups:

- **Ready.** The check needs nothing from you. Ignite proposes it in `.sparkle/quality.md`, marked `advise` (reported, never blocks) or `enforce` (a PR fails when it is below target). You pick which.
- **Needs setup.** The check fits, but first needs something from the project, such as a coverage command or a list of allowed licences. Ignite asks for it. If you skip it, ignite tracks the check in `.sparkle/roadmap/quality-gaps.md`, one bullet each. Write `dismissed: <reason>` under a bullet and ignite stops asking about it.
- **Cannot check yet.** Sparkle has no checker for it. Ignite prints only a count.

If you never write the file, Sparkle uses its defaults: 14 dimensions enforced and 4 advised. An advised check reports and never blocks. One of the four is `testability`. It counts the source files a change touches that no test names.

If your project already has a coverage setting, Dependabot or a linter, ignite shows that file beside the matching dimension as a hint. A config file shows a tool is set up. It never counts as a reading.

For a large existing codebase, ignite ends by suggesting `/sparkle:c4` in a session of its own. See the `/sparkle:c4` example below.

The takeaway: run `/sparkle:ignite` once for each project and merge its PR before your first task.

---

## Your first task

This walk-through follows a quick fix from start to finish.

### Describe the task

```
/sparkle:build "Fix hello.py so a blank name greets World"
```

Scout reads the code, finds the one file involved, `hello.py`, and shows a one-row table: one task, `fix-blank-name-greeting`. Today `python hello.py ""` prints `Hello, !`, and the task fixes that. The table names the step it skips, the specification, and why. It is one task and every quality step stays in, so there is nothing for you to approve. Sparkle saves the task without asking and shows you the table. Say so if you want a step changed.

Then Sparkle does the following:

- Creates a branch and a worktree: `fix/fix-blank-name-greeting`.
- Writes a task file that says what is being done.
- Writes a test in `test_hello.py` that says `greet("")` returns `Hello, World!`, and runs it. It must fail, because a test that never failed proves nothing about the fix. Then Sparkle fixes the code and runs it again. It must pass.
- Runs the checks a bigger task gets: a verifier (the affected tests, the build and lint), a standards check and an adversarial verifier that tries to break the change. Scout can skip one of these, but only in a marked row you approve.
- Runs the affected tests once more on their own, then commits. A hook runs the commit check before the commit is made, and blocks the commit if a kept step did not run.

You see the result of each quality step, then the last line:

```
Next likely: /sparkle:verify fix-blank-name-greeting
```

What to do next: run the command on the last line.

### Verify

```
/sparkle:verify fix-blank-name-greeting
```

First verify runs your full test suite once, here `pytest`. Build ran only the tests the change could affect, so this is the first run of everything. A failing test stops verify, unless it is listed in `Known Failures` in `.sparkle/profile.md`. Then verify runs the fix the way a real user would: a browser for a web app, the project's real command for anything else. For `hello-world` that is `python hello.py ""`, and it should print `Hello, World!`. At the end it writes a short note on how the task went.

```
full suite: PASS (3/3)
✓ E2E PASS — fix-blank-name-greeting (run 20261112-0931)

Counts: Blocker=0 Major=0 Minor=0

Report: .sparkle/e2e/e2e-fix-blank-name-greeting.md

Next likely: /sparkle:close   (in a fresh session: earlier steps' context adds cost)
```

What to do next: run `/sparkle:close`. If the result is `FAIL`, run `/sparkle:build <slug>` to fix the blockers, then verify again.

### Close

```
/sparkle:close fix-blank-name-greeting
```

Close writes a summary of the finished task and opens a pull request. It prints the link. Read the PR and merge it, or ask a teammate to. That loop covers small work: describe, build, verify, close.

The takeaway: a small task is four commands: build, verify, close, and a merge you do yourself.

---

## A bigger example: a real feature

Bigger work needs planning. You can talk it through, or drive each stage yourself.

### Option A: talk about it

```
/sparkle:spec I want hello.py to shout its greeting and repeat it
```

Sparkle starts a conversation. It asks its questions in numbered rounds, and each question has a recommended answer, so replying "yes" accepts it. A question that depends on an earlier answer waits for the next round. Sparkle looks up facts in your code and profile instead of asking you for them. It proposes two or three approaches with trade-offs, and walks you through the design section by section. Nothing is written to disk until you approve the whole design.

```
Round 1 (each answer is my recommendation; reply "yes" to accept)
1. Should --times accept 0 or a negative number?  Recommended: no, reject anything below 1.
2. Should --shout change the name too?  Recommended: yes, the whole greeting is upper case.
```

After you approve, Sparkle writes the feature spec: its purpose, its numbered success criteria (`SC-1`, `SC-2`) and its design. Scout then splits the feature into tasks for you to approve.

```
hello-world-greeting · feature spec done

Feature:   hello-world-greeting (Shouted greeting)
Criteria:  SC-1 … SC-2, each covered by a task
Graph:     roadmap/hello-world-greeting.md — 1 task(s), on sparkle/admin
Next task: hello-world-greeting-arg

Next likely: /sparkle:spec hello-world-greeting-arg     (the task keeps spec)
```

What to do next: run the command on the last line. This route is the easier start when you have no strong opinion yet.

### Option B: step by step

Use this when you already know roughly what you want.

**1. Add the feature to the roadmap.**

```
/sparkle:roadmap feature create Shouted greeting
```

Scout splits the feature into tasks and shows the list to approve. Sparkle records the feature and its tasks on `sparkle/admin`. `/sparkle:roadmap view` shows the running list at any time.

**2. Specify the first task.**

```
/sparkle:spec hello-world-greeting-arg
```

Sparkle reads what it knows about your product and code, then drafts a specification: what triggers the feature, what success looks like and which command-line flag is involved. You approve it, ask for changes, or flag a decision that is still open.

**3. Settle the open decision, if there is one.** There is no separate design command. When a task is a decision Scout split out, `/sparkle:spec` runs a design options stage inside the same run. Sparkle writes the options for the question at hand: structure, user journey, screen design or algorithm. You approve one written design before any code is touched. A task that is only a decision keeps only `spec` and `close`. It builds no code, and its close-out frees the tasks that wait on it.

To settle a question with outside evidence first, run `/sparkle:spec <slug> --mode architecture`, or another mode. Use `/sparkle:spec <topic> --topic` for a question with no task yet.

**4. Build it.**

```
/sparkle:build hello-world-greeting-arg
```

Each run of `/sparkle:build` completes one phase, then stops. A phase writes tests first, writes code to pass them, checks the code, and records the evidence. You review the evidence and approve the phase. Scout sized each task to one session, so most tasks have a single phase. If a plan has more, run the command again for the next phase. The `hello-world` task has two: phase 1 adds `--shout` (SC-1) and phase 2 adds `--times N` (SC-2). You approve after each, because a phase you approved is one you can trust when the next one builds on it.

**5. Test it like a real user.**

```
/sparkle:verify hello-world-greeting-arg
```

`hello-world` is a command-line program, so Sparkle runs the real command, `python hello.py Ada --shout --times 2`. It checks that `HELLO, ADA!` prints twice, and it reports what is broken or confusing, ranked by severity.

A web app gets a browser instead. Sparkle clicks and types like a user and checks accessibility. The first browser run in a project asks a few questions, such as your site's URL, login and test personas, and writes `.sparkle/e2e-config.md`. It also drafts `.sparkle/ux-patterns.md` from the screens it sees. The draft comes from what the helper saw, so correct it by hand. With nobody to ask, verify prints a `SETUP NEEDED` block and stops.

Checks that need the running app, such as response time, are measured here. Build writes them as `pending`, and verify fills them in.

**6. Close it.**

```
/sparkle:close hello-world-greeting-arg
```

Close writes the summary, opens the PR, and proposes what the task taught as learned rules on the learning PR. When the task PR merges, the tasks that waited on it become ready. Run `/sparkle:go` to see the next one.

The takeaway: for bigger work, shape it with `/sparkle:spec`, then run each task through build, verify and close, one phase at a time.

---

## Running Scout's plan

Scout's plan lists tasks and says how many may run at once. You can change that number.

**One task at a time (the default).** Run `/sparkle:go`, start the first ready task, close it, then run `/sparkle:go` again. This works on every plan and every setup, including an IDE session. You see every phase gate yourself.

**A fresh session for each command.** Start `/sparkle:spec`, `/sparkle:build`, `/sparkle:verify` and `/sparkle:close` each in a new session. One long session carries every earlier step's context into the next, and that is where most of a run's cost goes. Sparkle prints one line when a command starts in a session that already ran one. It also prints one line when the session's model is not the one recommended for the command: the task's model in Scout's plan for build, verify and close, Opus for spec. Switch with `/model`. Neither line stops the command.

Close opens the task's PR. Until you merge it, `/sparkle:go` shows the task as `closed` (PR open), and any task that waits on it stays blocked. Close's report and `/sparkle:go status` list the PRs under "Merge next", in the order to merge them: the one that unblocks the most tasks comes first.

**How many at once: `max_parallel`.** The plan file has a `max_parallel: N` line beside the task list. It is the most tasks Sparkle suggests building at the same time. Leave it out, or set it to 1, and Sparkle suggests one at a time. Scout picks the number and shows it, with its reason, when you approve the plan. A task is risky when it has many callers, callers with no tests, a long session or an open design question. Scout leaves risky tasks out of the count and tells you to run each one alone. It picks a number above 1 only when two or more safe tasks can run side by side. A plan with `max_parallel` above 1 always asks for your approval. To change it, edit the line in `.sparkle/roadmap/<feature>.md` and use a whole number from 1 up.

**Several tasks at once (optional).** If `max_parallel` is 2 or more, `/sparkle:go` prints a `together` line when two or more ready tasks can be built at the same time. A line never lists more tasks than `max_parallel` leaves room for once the tasks already in progress are counted. With 1 there is no line. The tasks on a line cannot collide when they merge, so they can run side by side. Two tasks collide when they list the same file. They also collide when both list a dependency file, such as `package.json` or a lockfile. Each of those tasks rewrites the same dependency list. The same goes for two tasks that list a file under a `migrations` folder, because each takes the next migration number. A task that collides with another ready task is left off the line. Run that one afterwards. Sparkle warns you about two such tasks when nothing in the plan puts one before the other.

To run tasks side by side, start one headless session for each task, each in its own worktree. Headless means `claude -p`, which runs a prompt without a terminal chat ([docs](https://code.claude.com/docs/en/headless)). A worktree gives each session its own files on its own branch ([docs](https://code.claude.com/docs/en/common-workflows#run-parallel-sessions-with-worktrees)). For two ready tasks, `add-login-form` and `add-footer-links`:

```bash
git worktree add ../wt-login-form -b feat/add-login-form
git worktree add ../wt-footer-links -b feat/add-footer-links
(cd ../wt-login-form && claude -p "/sparkle:build add-login-form") &
(cd ../wt-footer-links && claude -p "/sparkle:build add-footer-links") &
```

Slash commands work inside `claude -p` ([docs](https://code.claude.com/docs/en/headless#create-a-commit)). Leave out `--bare`, because it skips installed plugins and Sparkle would not load ([docs](https://code.claude.com/docs/en/headless#start-faster-with-bare-mode)). A headless session cannot ask you a question, so use it only for tasks that drop `spec` and build in one pass. Run `/sparkle:verify` and `/sparkle:close` for each task yourself afterwards.

**What it costs.** Each session is a full session. It loads its own context and runs its own build agents, and all of it counts toward your usage limits. Side by side finishes sooner but uses the same tokens, and it spends your limits faster. If your limits are tight, or you want to watch each step, stay with one at a time.

---

## Command reference

Every command starts with `/sparkle:`. Arguments in `<angle brackets>` are required, and `[square brackets]` are optional. A `--` flag a command does not list stops it with a usage message. Each example below shows what you type, what you see and what to do next.

### /sparkle:go

Start here. With no argument it reads git and tells you where your work stands. If you are on a task branch, it runs the next step for you. If you are not, it shows team status. Given a request in quotes, it hands it to Scout, the same as `/sparkle:build "<request>"`.

```
/sparkle:go status
```

```
[hello-world · main · 2 in-flight by team]

In-flight features:
  feat/hello-world-greeting-arg  @you  build phase 2/2   updated 12m ago  checks: failing: tests
  fix/fix-blank-name-greeting    @you  close             updated 2h ago   checks: passing

Merge next:
  1. https://github.com/acme/hello-world/pull/55 → main   learning PR: learned rules take effect

Sparkle profile:
  <a table of your quality dimensions: how close each is to its target, and how fresh the reading is>

Next likely: /sparkle:build hello-world-greeting-arg (pick up where you left off)
```

What to do next: run the command on the last line. When an open PR has a failing check, go also prints `repair: /sparkle:build <slug> --ci-repair`. That command makes up to three attempts to fix the check, and it runs only when you say yes. Plain `/sparkle:go` skips the profile table, which is slow to build.

The sparkle profile ends with the gaps, cheapest to close first. For one yes-or-no answer, run `scripts/quality-profile.sh --verdict`. It says whether every `enforce` dimension meets its target with a fresh reading, and it works as a step in your GitHub workflow.

In the task list, a task is `done` when its close-out is on the metadata branch (the branch that holds Sparkle's state, `main` by default). It is `in-progress` while its branch exists, `closed` once its PR is open, `ready` when everything it waits on is done, and `blocked` otherwise.

### /sparkle:ignite

Sets up Sparkle in a project. It takes no arguments, and you type it yourself. See [Setting up a project](#setting-up-a-project) for the full example.

```
/sparkle:ignite
```

What to do next: merge the init PR, then run `/sparkle:spec "<your idea>"`. Run ignite again after you update Sparkle, to refresh the files.

### /sparkle:roadmap

Manages the running list of features, their tasks and releases.

```
/sparkle:roadmap feature create Shouted greeting
```

```
FEATURE CREATED: hello-world-greeting
Version: next | Priority: medium | Tasks: 1 (next: hello-world-greeting-arg)
Commit: roadmap(hello-world-greeting): Scout graph — 1 task(s) (sparkle/admin)
Admin PR: https://github.com/acme/hello-world/pull/52

Next likely: /sparkle:spec hello-world-greeting-arg
```

What to do next: run the command on the last line. The other subcommands:

```
/sparkle:roadmap view                               # the whole roadmap
/sparkle:roadmap view v1.0.0                        # one release
/sparkle:roadmap feature scout [feat-slug]          # re-split a feature whose task list is out of date
/sparkle:roadmap feature update [feat-slug]         # edit a feature's description or priority
/sparkle:roadmap feature move [feat-slug] [version] # move a feature to another release
/sparkle:roadmap version create [name]              # start a release, such as v1.0.0
/sparkle:roadmap version activate [name]            # lock the feature list and set a target date
/sparkle:roadmap version release [name]             # mark a release as shipped (locked for good)
```

### /sparkle:spec

The front door for shaping work. It takes an idea, a question or a task slug.

```
/sparkle:spec hello-world-greeting-arg
```

```
Please review the specification in .sparkle/tasks/hello-world-greeting-arg.md:

Key fields to validate:
  - Invocation Method: the `--shout` and `--times N` flags on `python hello.py`
  - Done when: `python hello.py Ada --shout --times 2` prints HELLO, ADA! twice
  - Acceptance Criteria: 4 criteria defined
  - Covers: SC-1, SC-2
  - Open decisions: None

Options:
  [A] Approve — specification is concrete, proceed to codebase analysis
  [B] Adjust — I'll make changes, then approve
  [C] Options needed — lay out the options for an open decision first
```

What to do next: choose A, then run `/sparkle:build hello-world-greeting-arg`. The specification also names its seams under test, the places where the code meets the outside, such as `greet()` and the command-line arguments. The tests are written there.

The other forms:

```
/sparkle:spec "<idea>"                         # talk an idea into a feature spec, then Scout's task list
/sparkle:spec "<question>"                     # settle a question with graded outside evidence
/sparkle:spec <topic-slug> --topic             # research a free topic
/sparkle:spec <task-slug> --mode architecture  # research the task first, then specify it
/sparkle:spec <feat-slug>                      # specify the feature's next ready task, or rework its spec
```

A research mode gathers evidence and grades each option: adopt, borrow, trap or defer. The modes are `landscape`, `architecture`, `build-vs-buy`, `evaluation`, `implementation-scope` and `deep`.

### /sparkle:build

Writes the failing tests, then the code that passes them. It takes a task slug, or a request that Scout sizes first.

```
/sparkle:build "Add --shout and --times flags to hello.py"
```

```
Scout: 1 task
  hello-world-greeting-arg   keeps spec
Approve this graph? [yes / edit]

Next likely: /sparkle:spec hello-world-greeting-arg
```

What to do next: approve the graph, then run the command on the last line. A bigger request gets a longer table, with any design question first. Each task is its own session. A task that keeps `spec` builds one phase per run and stops for you to approve it. A task that drops `spec` runs all its checks in one pass.

Before a commit, a hook runs the commit check (`commit-guard.sh`). It refuses the commit in two cases. One is a kept step with no record of running. The other is test runs that do not show a failing run before a passing one. `/sparkle:build <slug> --ci-repair` fixes a failing PR check, with up to three attempts.

### /sparkle:verify

Runs the finished work the way a user would. See [Your first task](#your-first-task) for a full example.

```
/sparkle:verify hello-world-greeting-arg
```

```
full suite: PASS (6/6)
✓ E2E PASS — hello-world-greeting-arg (run 20261112-1405)

Counts: Blocker=0 Major=0 Minor=0

Report: .sparkle/e2e/e2e-hello-world-greeting-arg.md

Next likely: /sparkle:close   (in a fresh session: earlier steps' context adds cost)
```

What to do next: read the report, then run `/sparkle:close`. On a `FAIL`, run `/sparkle:build <slug>` and verify again. Verify is required for every task, unless Scout's task list dropped it for a reason you approved, such as a docs-only change. Pass a journey id instead of a slug to run one user journey with no task.

### /sparkle:reflect

Optional. It writes a deeper look back at a finished task, beyond the short note verify already wrote. Run it after the build phases are done, before or after close.

```
/sparkle:reflect hello-world-greeting-arg
```

```
hello-world-greeting-arg · reflect done

Reflection: .sparkle/reflection/hello-world-greeting-arg-reflection.md
Task Quality: Good
Commit: 3f9a1c2 on feat/hello-world-greeting-arg
Learning PR: https://github.com/acme/hello-world/pull/55 → main   (1 rule(s) added, 0 changed, 0 merged or retired)

Next likely: /sparkle:close hello-world-greeting-arg   (in a fresh session: earlier steps' context adds cost)
```

What to do next: run the command on the last line. Reflect writes the reflection in your session with no helper agent, then proposes its lessons as rules on the learning PR.

### /sparkle:close

Closes the finished task, promotes what it taught and opens the PR.

```
/sparkle:close hello-world-greeting-arg
```

```
hello-world-greeting-arg · close done

Merge next:
  1. https://github.com/acme/hello-world/pull/54 → main
  2. Learning PR: https://github.com/acme/hello-world/pull/55 → main   (1 rule(s) added, 0 changed, 0 merged or retired)

Next likely: merge the PR(s), then /sparkle:build or /sparkle:spec for the next item, in a fresh session: earlier steps' context adds cost
```

What to do next: merge the PRs in the order Merge next lists them. Read the learning PR too. A learned rule takes effect only after you merge that PR. The close-out also lists a warning if the task went over its size budget. If the build found a document that disagrees with the code, close adds that line to `.sparkle/roadmap/doc-drift.md`, so the mismatch outlives the PR. It never fails the close.

### /sparkle:c4

Maps the codebase as C4 architecture documents (a standard way to draw software at four zoom levels: context, container, component and code). It is optional and useful mostly for large existing projects. Run it in a session of its own, because it is a long job that dispatches many helpers. You type it yourself, and it is safe to run again.

```
/sparkle:c4
```

```
C4 BUILD PLAN — run 20261112-1012

Hash strategy: git-tree
Scope: full

Code level:
  - new        : 1 directories
  - dirty      : 0 directories
  - up-to-date : 0 directories (skipped)

Higher levels:
  - Component: will rebuild
  - Container: will rebuild
  - Context  : will rebuild
```

The run then writes `.sparkle/c4/`. When a rewrite would remove or change existing entries, it asks you to accept, reject or defer each file. What to do next: when it finishes, read `.sparkle/c4/c4-context.md`, then plan with `/sparkle:spec <slug>`. Other forms:

```
/sparkle:c4                         # refresh only what changed
/sparkle:c4 --refresh               # rebuild every level
/sparkle:c4 --refresh-from container   # rebuild container and context, keep code and component
/sparkle:c4 --dry-run               # print the plan, dispatch nothing
/sparkle:c4 --scope <folder>        # map one folder only
```

### /sparkle:bug-hunt

Hunts the whole repo for bugs, not one task's changes. Sparkle splits the repo into areas small enough for one session and sends one helper to each area. The helper reads for the check nobody wrote, and writes a test for each bug it can prove. You type it yourself, and it works in a project with no `.sparkle/` folder. It never fixes anything: it finds bugs, proves them and writes a fix plan.

The example below pretends `hello-world` has grown a `billing/` and a `reports/` folder, because a hunt needs more code than the greeting program holds. First look at the plan:

```
/sparkle:bug-hunt 5 --plan
```

```
BUG HUNT PLAN
  ceiling: 5 (a ceiling on effort, not a target: the hunt reports what it finds)
  scope: the whole repo
  can a test run be recorded: yes (pytest)
  last hunt: none

  area       tokens   decision
  billing    38,400   sweep first (creates and refunds charges)
  reports    21,900   sweep
  .           4,100   skip: dormant, covered by tests

Nothing ran and nothing was written.
```

Then run it for real:

```
/sparkle:bug-hunt 5
```

```
Hunting 2 areas, 3 helpers at a time...
Proof run, gate on:  2 tests failed, as they must
Proof run, gate off: 31 passed, repro tests skipped
bug-hunt-guard: VERDICT: PASS (0 blocking)

Found 2 verified and 1 code-read: 1 Blocker, 1 Major, 1 Minor
  BUG-1  Blocker  billing/refund.py — a refund larger than the charge is accepted
  BUG-2  Major    reports/totals.py — a report skips the last day of a month

Decision for you: should a refund above the charge be an error or capped?
  Measured: 14 refunds in the last 90 days were above their charge.

Run the repro tests yourself: HELLO_WORLD_BUGHUNT=1 pytest
Not swept: . (dormant)

PR: https://github.com/acme/hello-world/pull/61 (the tests and the fix plan; no production code changed)
Merge the hunt PR first: the fix task is cut from the PR target, and the document is on the hunt branch until then.

Next likely: /sparkle:build "Fix the bugs in .sparkle/bug-hunt/bug-hunt-2026-11-17.md: put its decision items in one design task first, name each bug's test in repro:, and follow its fix order"
```

Your numbers will differ, and the output above is cut short. Three things in it matter:

- **Verified** means a test failed on the real code with its gate on, in a run Sparkle recorded. The normal suite also passed with the gate off. **Code-read** means a helper read the code and judged it, with no proof. The two are never added together.
- The repro tests are skipped unless you set the gate variable (`HELLO_WORLD_BUGHUNT=1`), so merging them never turns your build red.
- `scripts/bug-hunt-guard.sh` checks the record. The hunt is not done until it exits 0.

What to do next: merge the hunt PR, then run the `/sparkle:build` line on the last row. Scout puts each decision in one design task first and copies each bug's test into the fix task's `repro:` line. A fix task turns today's skipped test into tomorrow's regression test. Other forms:

```
/sparkle:bug-hunt                     # the whole repo, no ceiling
/sparkle:bug-hunt 10 src/billing      # at most 10 findings, in one folder
/sparkle:bug-hunt --no-mutation       # skip the mutation run that points the helpers at weak tests
```

### /sparkle:docs-review

Checks your docs against the code and against each other, then fixes them one decision at a time. A helper that cannot edit anything reads each doc and opens the file that decides each claim ("the tests run with `npm test`": is that what `package.json` says?). A script also measures the docs: their sizes, the files loaded into every session, text copied between docs, and broken links. You type it yourself, and it works in a project with no `.sparkle/` folder.

```
/sparkle:docs-review docs/
```

```
DOCS REVIEW 2026-11-17: 9 docs, 61 KB

  class                          docs                       size    basis
  Wrong claim                    docs/setup.md              6 KB    read
  History in a forward doc       docs/roadmap.md            14 KB   measured
  Duplicate                      README.md, docs/setup.md   2 KB    measured

Loaded every session: CLAUDE.md (3 KB)
Not checked: docs/changelog.md (history doc)

Decision 1 of 3 (☕ 10 min): docs/setup.md says the tests run with `npm test`;
package.json shows `pytest`. Like a street sign pointing at a road that moved.
  a) Change the line to `pytest` (recommended)
  b) Skip
```

Answer `a`. Sparkle edits the doc and commits that one change on its own branch. It then runs the measuring script again and checks the fix added no broken link. Then it asks decision 2. A decision too big for one turn, such as moving a whole section, is printed as a `/sparkle:build` request instead.

```
Done. Scan before: 5 finding(s). Scan after: 2 finding(s).
PR: https://github.com/acme/hello-world/pull/62

Next likely: merge the docs-review PR
```

What to do next: read the PR and merge it. Nothing in your docs changes until you say yes to a decision, and a removed fact always moves to its one home first. If `/sparkle:close` earlier saved doc mismatches in `.sparkle/roadmap/doc-drift.md`, the review starts from those and marks each one it fixes. To see only the measurements, with no helper, branch or edit:

```
/sparkle:docs-review --scan-only
```

### /sparkle:doctor

Checks your git and Sparkle setup and gives a one-line fix for each problem. You type it yourself.

```
/sparkle:doctor
```

```
SPARKLE DOCTOR

  config-valid ........................ GREEN
  pr-labels ........................... YELLOW  3 of 5 sparkle:* labels missing — run /sparkle:doctor --normalize
  jq-installed ........................ RED     jq: missing — install jq; until then git commit and git push from Claude Code are blocked

DOCTOR: 1 green, 1 yellow, 1 red
```

The output above is cut short. The real report lists every check. Green means fine. Yellow is a small problem with a fix. Red will cause trouble, so fix it before running other commands. Info means the check does not apply to your project.

What to do next: fix each red line, then each yellow line, then run doctor again. For drift in file names or places, run `/sparkle:doctor --normalize`. It writes its fixes through the rolling admin PR and never rewrites your project silently. `--dry-run` shows what it would change.

### The typical path

Start with `/sparkle:go`. It reads git and tells you what comes next. On a task's branch it runs that step for you.

```
A new request:  /sparkle:go "<your request>"
                → Scout's task list → you approve it

Then, any time:  /sparkle:go
                 (on a task's branch it runs the step the task is at; elsewhere it shows status and the next task)
```

The commands `/sparkle:go` points at also run directly, as shortcuts:

```
Any new idea:  /sparkle:spec "<your idea>"
               (or /sparkle:roadmap feature create; or /sparkle:build "<request>" for a quick fix)
               → Scout's task list → you approve it

Then one task at a time (/sparkle:go names the next one):

  task that drops spec:  /sparkle:build <slug> → /sparkle:verify → /sparkle:close
  task that keeps spec:  /sparkle:spec <slug> → /sparkle:build → /sparkle:verify → /sparkle:close

  Optional, between verify and close: /sparkle:reflect <slug>
```

`/sparkle:go "<your request>"` sends your request to Scout without reading it, the same as `/sparkle:build "<your request>"`. A single word that is not `status` stops with a usage message instead, so a typo does not start a Scout run. Most commands also end with a `Next likely:` line.

---

## What runs behind the scenes

When you run `/sparkle:build`, Sparkle does not do everything in one long thread. It hands each job to a focused **subagent**: a smaller AI helper that gets only the information its job needs, then reports back. You never talk to these helpers directly.

This helps in two ways you notice:

- **Quality.** A helper whose only job is to write tests is not distracted by implementation details. It works like a fresh pair of eyes in a code review.
- **Cost.** Cheaper, faster models do mechanical jobs. Stronger models make the judgment calls.

There are 19 helpers. The commands that look like one step often run several.

| Group | Helpers | What they do |
|---|---|---|
| Planning | Scout, spec writer | Scout splits a request into tasks. The spec writer drafts a task's specification. |
| Build | TDD agent, verifier, standards agent, adversarial verifier | Write tests then code, run the tests, check the code against your rules and the quality checks you chose, and try to break the tests. |
| Research | Lane agent, challenge agent, synthesis agent | Used by `/sparkle:spec` research modes. They gather evidence, challenge the best option and grade each one. |
| Browser run | E2E runner, E2E synthesizer | Drive a browser in `/sparkle:verify`, then merge the findings into one report. |
| Mapping | C4 code, component, container, backlink, glossary and verifier agents | Used by `/sparkle:c4`. They build the map from the code upward. |
| Sweeps | Bug hunter, docs checker | The bug hunter reads one area of the repo for bugs and writes a failing test for each (`/sparkle:bug-hunt`). The docs checker reads one group of docs and compares each claim to the code, and changes nothing (`/sparkle:docs-review`). |

Two jobs do not use a helper. `/sparkle:spec` works through a design question itself, in the lens for its kind: structure, user journey, screen design or algorithm. `/sparkle:reflect` writes the reflection itself. The research stage also uses Claude Code's built-in read-only Explore agent to look at your code.

---

## Teaching Sparkle your own rules

If your project has standards every AI-written change should follow, write them down once. Create a file in `.sparkle/agent-rules/`, such as `.sparkle/agent-rules/typescript.md`:

```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]
priority: medium  # low | medium | high | critical
---

Use strict null checks. Do not use `any`; use `unknown` and narrow it.
```

The `globs` field says which files the rule applies to. Here that is any TypeScript file. You can also target a folder (`paths: ["src/auth/"]`) or a topic (`topics: ["security"]`). If two rules conflict, the higher priority wins.

Sparkle rebuilds the rules index at the start of the next command when it is out of date. After that, every helper that touches a matching file follows your rule. [`agent-rules-examples.md`](agent-rules-examples.md) has ready-made examples.

Sparkle also learns on its own. At `/sparkle:close`, from the note `/sparkle:verify` wrote, and at `/sparkle:reflect`, it looks for lessons worth keeping. It proposes them as short, low-priority rules in `.sparkle/agent-rules/_learned/`.

The rules go on one rolling pull request, `sparkle/learning`, never on the task's own PR. The PR names every rule added, changed, merged or removed. Read them there. **A rule takes effect only when you merge that PR.** After that, each task picks it up at its next Sparkle command when the rule's globs, paths or topics match. Every learned rule must have a glob, a path or a topic, because without one no task would ever get it.

A rule that three tasks confirm moves up to medium priority. A lesson never seen again is removed 90 days after its task closed, unless it was marked high-stakes. This keeps one-off lessons from piling up. You can inspect, edit or delete these files like any other.

---

## The checks that cannot be skipped

Sparkle's hooks are small scripts that Claude Code runs before or after a command. They enforce rules the model cannot forget. A hook that crashes blocks the command ([Claude Code docs](https://code.claude.com/docs/en/hooks#block-the-action-when-a-hook-fails)).

| Hook | What it does |
|---|---|
| Protected branch | Blocks a commit on a protected branch. |
| Secrets scan | Blocks a commit or push whose added lines look like a credential. |
| Learned rules | Blocks a commit while a learned rule fails the safety scan. |
| Task commit | Runs the commit check before a commit of code on a task branch, and blocks it on a failure. |
| Test record | Records every test run, pass or fail, with a hash of the code it ran on. The commit check reads these records. |
| Dispatch record | Records each helper that ran. The commit check reads these too. |

The hooks need `jq`. Without it, `git commit` and `git push` are blocked and the message says how to install it. A hook that blocks is a good sign, not a bug. It means a rule held.

---

## Troubleshooting and FAQ

**A command halted with "Uncommitted Sparkle changes".**
Sparkle will not run while unsaved changes sit in `.sparkle/`. This is a safety rule: it keeps a command's own writes from mixing with edits you have not saved. Commit or discard those changes, then run the command again. If you are not sure how, ask Claude: "I got an uncommitted Sparkle changes error. Can you help me commit or stash this?"

**A command stopped with `[UNKNOWN FLAG]`.**
You gave a `--` flag the command does not list. A misspelled flag would otherwise be read as part of your request. The `Fix:` line shows the flags the command takes. Fix the flag and run the command again.

**A command stopped with `[SPARKLE VERSION MISMATCH]`.**
Your project's `.sparkle/` files are older than the oldest format this plugin reads (the format floor in `context/preflight.md`). Run `/sparkle:ignite` once in the project, then run your command again. A new plugin version stops a command only when it changed the format of `.sparkle/` files. If the message says `[SPARKLE VERSION UNKNOWN]`, the project has no version stamp yet, and ignite fixes that too. If a setup PR is already open, the `Fix:` line says to merge it first.

**Git commits are blocked and the message mentions `jq`.**
Install `jq`. Sparkle's guards read their input with it, and they block `git commit` and `git push` when it is missing. Run `/sparkle:doctor` to confirm: check `jq-installed` should turn green.

**A task turned out bigger than Scout said.**
Sparkle stops and says so, rather than quietly growing the task. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>`. Finished tasks stay as they are, and you approve the new list.

**I do not know what to run next.**
Type `/sparkle:go`. It reads your project's state and tells you.

**Can I have more than one task going at once?**
Yes. Every task lives on its own branch, so several can be in progress without interfering. `/sparkle:go status` shows everything in flight. The plan's `max_parallel` line says how many Scout suggests at once. See [Running Scout's plan](#running-scouts-plan).

**What if Claude Code crashes or I close the terminal mid-task?**
Nothing that was committed is lost. Sparkle keeps no record of where a run stopped, so run the command again. `/sparkle:build` builds the first phase not yet ticked. `/sparkle:go` shows which tasks are done, in progress, ready or blocked, read from git. Claude Code's own `/resume` also picks up the session.

**Where do I see what Sparkle verified?**
At the end of each phase, `/sparkle:build` shows the phase's evidence before it asks you to approve. That includes one line for each quality dimension your project chose: what checked it, what it measured and the result. The PR that `/sparkle:close` opens collects it all in a **trust package**: the evidence section of the PR. It lists what was not covered. The sparkle profile is not in it: `/sparkle:go status` shows where the whole project stands.

**A test already fails on my main branch. Will it block every task?**
Not if you list it. `.sparkle/profile.md` has a `Known Failures` section with one row for each test: its id, what fails, since when and why. `/sparkle:ignite` offers to add rows for tests that fail on your target branch. The verifier reports a listed failure as known instead of failing the phase. It also tells you when a listed test starts passing, so you can remove the row. A failure that is not listed still fails the phase.

**A Sparkle command shows no description in Claude Code's skill list.**
Nothing is wrong. Claude Code gives skill descriptions a budget of 1% of the model's context window. When your skills overflow it, Claude Code drops the descriptions of the ones you use least ([Claude Code docs](https://code.claude.com/docs/en/skills), "Skill descriptions are cut short"). The command still works when you type it. To keep more descriptions, raise the budget with the `skillListingBudgetFraction` setting or the `SLASH_COMMAND_TOOL_CHAR_BUDGET` environment variable.

**Claude never starts `/sparkle:ignite`, `/sparkle:c4`, `/sparkle:doctor`, `/sparkle:bug-hunt` or `/sparkle:docs-review` for me.**
That is on purpose. These five set `disable-model-invocation`, so only you can start them. The model does not see their descriptions. The other seven commands stay available, because `/sparkle:go` runs the next step's command for you.

**My context status line is empty.**
The status line reads the JSON that Claude Code sends it on stdin, with `jq`. An empty line means no JSON arrived or `jq` is not on the PATH of the shell Claude Code uses. Check with `jq --version` in that shell. The setup is in `tools/context-status-line/README.md`.

**Where do a task's files live on my disk?**
In a worktree under `~/sparkle-wt/<repo-slug>/`. `git worktree list` shows the path. To keep worktrees elsewhere, put one path in `.sparkle/.local/worktree_root`. That file is gitignored, so it is yours alone. After a PR merges, the next Sparkle command removes the worktree and branch it finds merged.

**Do I have to use the step-by-step commands?**
No. `/sparkle:spec <idea>` works for anything: it settles the design with you, then Scout splits it into tasks. Use the explicit commands when you want direct control over one stage.

**Does Sparkle call anything over the network?**
A few things: your git remote, GitHub, and package and vulnerability data. [`network-calls.md`](network-calls.md) lists each call, when it runs, what it sends and where.

The takeaway: a command that stops is usually protecting something. Read its message, fix what it names, and run the command again.

---

## Story Complete (optional)

Story Complete is a separate tool. It keeps your product spec as a folder of markdown files that a program can check for gaps. Sparkle works without it. If your project uses it, Sparkle can refuse to build on a broken spec. Story Complete has its own repository and docs ([README](https://github.com/marc-gardiner/story-complete/blob/main/README.md)); this section covers only what you need to use it with Sparkle.

### The idea

You describe how the product works as a graph of files: characters, locations, objects, scenes, stories and rules, joined by links. A **scene** is one step (one character does one thing). A **story** is an ordered path of scenes. A scene whose precondition nothing produces can never happen, and the validator reports it, the way a compiler reports a type error.

A **universe** is the folder of these files for one product. Each node is one file named `<type>.<name>.md`, opening with a JSON header (`id`, `type`, `status`, links). The type prefixes are `character.`, `location.`, `object.`, `scene.`, `story.`, `arc.`, `rule.`, `condition.`, `eval_result.` and `universe.`.

### The validator

`nsm-validate` checks the schema, the links, the graph and the universe's own assertions. The same input always gives the same result, with no AI call and no network.

| Finding | Meaning |
|---|---|
| **BLOCK** | The spec is wrong. Fix it. |
| **WARN** | A question. Fix it, or record why you keep it. |
| **INFORM** | Context. Read it. |

Its exit code is 0 for a pass, 1 when a universe fails validation and 2 when the engine could not tell you anything trustworthy.

### Install it

You need Python 3.11 or newer and Git. Install the engine once with `pipx`, so the commands are on your PATH when hooks and Claude Code run them:

```bash
pipx install "story-complete @ git+https://github.com/marc-gardiner/story-complete@<tag>"
nsm-validate --help        # must work from any folder
```

Replace `<tag>` with a release tag from the Story Complete repository. Use the same tag on your machine and in CI, so a node cannot pass locally and fail at the merge gate. Its [SETUP guide](https://github.com/marc-gardiner/story-complete/blob/main/docs/SETUP.md) names the tag it recommends and explains why `pip install --user` often fails on Windows.

### Turn the gate on

The gate is opt-in. Add one key to `.sparkle/sparkle-config.md`, with the universe folder relative to the repo:

```markdown
## Story Complete

- **universe_path**: universe/my-product
```

`/sparkle:ignite` offers to write this when it finds a universes folder. To turn the gate off, clear the key.

With the key set, `scripts/spec-gate.sh` runs `nsm-validate --path <universe_path>` at three points: when `/sparkle:build` starts, in the verifier's spec check of each phase, and before the commit of a task that drops `spec`. It reports through its exit code, never an AI's judgment. Its last line always starts with `spec:`.

| Result | Exit | Meaning | What you do |
|---|---|---|---|
| `spec: n/a (…)` | 0 | No `universe_path` set | Nothing. The gate is off. |
| `spec: ready (…)` | 0 | Entry check: universe present, validator installed | Build goes on. |
| `spec: PASS (…)` | 0 | `nsm-validate` passed (it says "with warnings" when it warned) | Nothing. |
| `spec: FAIL (…)` | 1 | The spec has a problem | Fix the spec. |
| `spec: ERROR (…)` | 2 | The setup is wrong, or there is nothing to validate | Install the tool, fix the path, or add nodes. |

FAIL and ERROR both stop the work, and they stay apart on purpose. FAIL sends you to fix the spec. ERROR sends you to fix the setup. The script also checks two things itself: the folder exists, and it holds at least one node file. An older engine can report a pass over an empty folder. A README next to the nodes does not count. There is no override flag.

A pass means the universe is present and internally valid. It does not mean your tests cover it. Story Complete's Continuity tools check that, and Sparkle does not call them yet. The PR's trust package says so under **Not covered**.

### Try it

A team adds "a shouted greeting" to `hello-world` and keeps its spec in `universe/hello-world`. They write the scene nodes, then run:

```bash
nsm-validate --path universe/hello-world
```

If it says a precondition is unsatisfiable, a scene is missing upstream: nothing produces "name given". Author that scene or fix the name, and run it again. When it prints `Overall: PASS`, the spec is coherent. Then:

```
/sparkle:spec Shouted greeting, matching universe/hello-world
/sparkle:build hello-world-greeting-arg
```

Each phase prints `spec: PASS (…)` from the gate. If someone breaks the spec halfway, the next phase prints `spec: FAIL (…)` and the work stops until the spec is fixed. Finish with `/sparkle:verify` and `/sparkle:close` as usual.

### Story Complete problems

| Symptom | Cause and fix |
|---|---|
| `nsm-validate: command not found`, or `spec: ERROR … not installed` | Installed but not on PATH, usually from `pip install --user` on Windows. Reinstall with `pipx`. |
| `universes directory not found` | Wrong folder, or your layout is not `universes/`. Run `nsm-context root`, and declare the root in `.story-complete.toml`. |
| Passes on my machine, fails in CI | Different engine versions. Pin the same tag in both. |
| Python errors about `tomllib` | Python is older than 3.11. |
| An unresolved `contradicts` link | Resolve the conflict between the two nodes. Deleting the link only hides it. |

For every other validator message, see Story Complete's [BUSINESS-RULES](https://github.com/marc-gardiner/story-complete/blob/main/docs/BUSINESS-RULES.md) and [AUTHORING](https://github.com/marc-gardiner/story-complete/blob/main/docs/AUTHORING.md) docs.

The takeaway: Story Complete is optional. With `universe_path` set, a broken spec stops the build until you fix the spec or the setup.

---

## Glossary

| Term | Meaning |
|---|---|
| **Agent or subagent** | A focused AI helper Sparkle starts for one job, such as writing tests or reviewing code. You do not talk to these directly. |
| **Branch** | A separate copy of the project for making changes without touching the main version. |
| **Close-out** | The document `/sparkle:close` writes when a task is finished. A task is done when its close-out is on the metadata branch. |
| **Commit** | A saved checkpoint of changes, with a short description. |
| **E2E (end-to-end) test** | A test that uses a feature the way a person would. Here, a helper drives a browser. |
| **Feature** | A planned piece of work on the roadmap. Scout splits it into tasks. |
| **Hook** | A small script Claude Code runs before or after a command. Sparkle's hooks block unsafe commits and record test runs. |
| **Metadata branch** | The branch that holds Sparkle's state. It is `main` unless you set another in `sparkle-config.md`. |
| **Phase** | One reviewable chunk of a build. A larger task splits into phases, and each is checked before the next begins. |
| **Pull request (PR)** | A reviewable request to merge a branch into the main project. A `sparkle:*` label marks Sparkle's own. |
| **Quality dimension** | One kind of quality Sparkle can check, such as security or accessibility. Your project picks its own in `.sparkle/quality.md`. |
| **Roadmap** | The running list of planned features, grouped into releases. |
| **Scout** | The helper that reads the code a request touches, measures it and splits the work into session-sized tasks for you to approve. |
| **Slug** | A short, readable name for a task or feature, such as `fix-blank-name-greeting`. |
| **Sparkle profile** | A table of your chosen quality dimensions that shows how close each one is to its target. `/sparkle:go status` shows it. |
| **Steps** | The steps a task keeps and the ones it drops, each drop with a reason. Scout writes the list and you approve it. |
| **TDD (test-driven development)** | Writing a test that defines "working" before writing the code that makes it pass. |
| **Trust package** | The section of a PR that `/sparkle:close` fills with each phase's evidence and a list of what was not checked. |
| **Worktree** | A separate folder on disk that holds one branch's files, so several tasks can run without their files colliding. |
