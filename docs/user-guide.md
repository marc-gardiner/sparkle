# Sparkle User Guide

**Covers:** Sparkle 22.0.0 (Claude Code plugin)

A complete guide to using Sparkle — written for people who have never written code or used Git before. If you already know what a "branch" or a "pull request" is, you can skim the plain-language boxes and move faster.

This guide assumes Claude Code, Git, and GitHub already work on your machine (someone set them up, or you followed their setup guides already). Sparkle is a *plugin* for Claude Code — it adds a structured way of working, but it doesn't replace any of those tools.

Want to know how Sparkle itself is built, rather than how to use it — the task lifecycle, the subagent tiers, where Sparkle writes land? See [`docs/technical-guide.md`](technical-guide.md).

---

## Table of Contents

1. [What Sparkle Actually Does](#1-what-sparkle-actually-does)
2. [Five Ideas Worth Understanding Before You Start](#2-five-ideas-worth-understanding-before-you-start)
3. [Installing Sparkle](#3-installing-sparkle)
4. [Setting Up a Project](#4-setting-up-a-project)
5. [The Only Command You Need to Memorize](#5-the-only-command-you-need-to-memorize)
6. [Your First Task, Start to Finish](#6-your-first-task-start-to-finish)
7. [A Bigger Example: Building a Real Feature](#7-a-bigger-example-building-a-real-feature)
8. [Complete Command Reference](#8-complete-command-reference)
9. [What's Happening Behind the Scenes (Subagents)](#9-whats-happening-behind-the-scenes-subagents)
10. [Teaching Sparkle Your Own Rules](#10-teaching-sparkle-your-own-rules)
11. [Checking on Project Health](#11-checking-on-project-health)
12. [Troubleshooting and FAQ](#12-troubleshooting-and-faq)
13. [Story Complete (optional)](#13-story-complete-optional)
14. [Glossary](#14-glossary)

---

## 1. What Sparkle Actually Does

Building software with an AI assistant sounds simple — just ask it to build the thing. In practice, that breaks down fast: the assistant forgets earlier decisions, loses track of what's already done, writes code with no tests to prove it works, and it's hard to tell what changed and why.

Sparkle is a structured process layered on top of Claude Code that fixes this. Three ideas do most of the work:

- **It writes things down.** Every decision, plan, and piece of progress gets written to a folder of files in your project (the `.sparkle/` folder). Every AI helper reads from and writes to the same folder, so picking a task back up tomorrow — or having a teammate pick it up — starts from the full picture, not a blank slate.
- **It proves the work, not just claims it.** Before any code gets written, a test is written that describes what "working" looks like. The code isn't considered done until that test passes. This is called **Test-Driven Development (TDD)**, and Sparkle enforces it — there's no "I'll add tests later."
- **It matches effort to the size of the job.** A one-line typo fix and a new payment system shouldn't go through the same process. Before anything is built, a helper called **Scout** reads the code the work touches, measures it, and splits it into tasks small enough to finish in one sitting. Small tasks take a short path; bigger ones get a specification first.

The result: the work Claude does for you (or a small team) stays organized, tested, and reviewable, and a person approves it at set points along the way.

---

## 2. Five Ideas Worth Understanding Before You Start

You don't need to become a developer to use Sparkle, but five words will come up constantly. Here's what each means, in plain terms — no prior knowledge assumed.

### Git, branches, and commits

**Git** is the tool that keeps a history of every change ever made to your project — like an infinite "undo" log with checkpoints. Each checkpoint is called a **commit**.

A **branch** is a separate, safe copy of the project where changes can be made without touching the version everyone else is using. Think of it as a sandbox: you can experiment, break things, and fix them, and the "real" version (usually called `main`) is untouched until you deliberately bring your changes back in. Sparkle creates a new branch automatically for every task, named after the task, with a first word that says what kind of change it is: `fix/fix-login-button` for a bug fix, `feat/reset-request-form` for something new, `docs/...` for documentation. Scout picks that word for each task (its *type*), and the pull request's title starts with the same word.

### Pull Requests (PRs)

A **Pull Request** is a formal request to merge one branch's changes back into the main version, with a written description of what changed and why. It's the moment a human looks over the work before it becomes permanent. **Sparkle never sneaks changes directly into the main branch** — everything goes through a PR first, even if you're working solo. This is a safety net: it's much easier to review a clear, described diff than to review live edits happening in real time.

Two kinds of PR will show up. A task's PR carries its code and its task file. Sparkle's own bookkeeping (Scout's task list, roadmap edits) goes on one long-lived branch, `chore/sparkle-admin`, with a single PR that stays open and collects changes until you choose to merge it. A hook blocks any direct commit to a protected branch.

### The `.sparkle/` folder

When you set Sparkle up in a project, it creates a `.sparkle/` folder. This isn't code — it's the project's shared brain: what the project is and how it is built, what's being built, what decisions were made and why, what's finished, and what's next. Every command and every AI helper reads this folder before doing anything, and updates it as it works.

### Scout and its task list

Before anything is built, **Scout** looks at what you asked for. It reads the actual code the work would touch, counts how big those files are, and splits the work into a short list of tasks — each one small enough for Claude to finish in one session without running out of room to think. If something needs a decision first ("how should this screen work?"), that decision becomes its own task, at the front of the list.

You see the list as a table and approve it — or change it first. Sparkle saves it, so tomorrow (or a teammate) can pick up the next task without starting over. Each task lists the steps it keeps and the ones it drops, and that decides how much process it gets:

| The task | What it looks like | How much process it gets |
|---|---|---|
| **drops the specification** | A typo, a broken link, a small fix — at most 3 files, nothing to decide | Minimal — jump straight to a tested fix |
| **keeps the specification** | Anything bigger, or anything that needs a decision | A specification (with a decision step inside it when one is open), then build |

You never have to guess the size yourself — Scout measures it.

### Slugs

Instead of ticket numbers (`TASK-4521`), Sparkle names everything with a **slug**: a short, readable, URL-safe nickname derived from the task's title, like `fix-login-button` or `newsletter-distribution-system`. The slug is the ID everywhere — in branch names, in file names, in every command you type.

---

## 3. Installing Sparkle

Run these in your terminal (or ask Claude Code to run them for you — that works too):

```bash
# Step 1: Add the marketplace Sparkle is published through (one-time, ever)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (if the install already did, this prints "already enabled" -- that is fine)
claude plugin enable sparkle@marc-gardiner-plugins
```

Then **start a new Claude Code session**, or run `/reload-plugins` in one that is already open — a plugin installed from your shell loads at the next start ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#install-from-your-shell)). Confirm it worked with:

```bash
claude plugin list
```

You're looking for `sparkle@marc-gardiner-plugins` in the list, with a `Status` line showing it is enabled ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#install-a-plugin)).

**If Step 1 or Step 2 fails with `git@github.com: Permission denied (publickey)`** — Claude Code downloads from GitHub over SSH whenever an SSH key on your machine signs in to GitHub, and that key may not have access to Sparkle's private repository, even if your regular login (`gh auth login`) works fine over HTTPS. Tell Claude Code to always use HTTPS by adding this to `~/.claude/settings.json`, then re-run the step that failed ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#add-a-private-marketplace)):

```json
{ "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }
```

**Two more notes:** check `claude plugin list`, not what Step 3 prints. On Claude Code 2.1.317, `enable` reported success for a plugin that was never installed, and printed a failure ("already enabled") for one that was fine. And use the full name `sparkle@marc-gardiner-plugins`: a shortened `sparkle` has failed with *"not found in any editable settings scope"*, while the full name always works.

---

## 4. Setting Up a Project

Once installed, open Claude Code inside your project folder and run:

```
/sparkle:ignite
```

This is a one-time setup step per project. It will:

- Work out whether your project is brand new or already has code in it. If it has code, two AI helpers go through it: one reads the code (commands, layout, how tests are written, the tech stack), the other reads your existing docs (what the project is, its principles, its architecture). It lists any place where those docs disagree with the code, in the setup PR and in one roadmap item, `doc-drift.md`, so they are not lost when the PR merges
- Create `.sparkle/profile.md`, one file holding what it found: the project's purpose, personas, principles, architecture, layout, testing, stack, commands and known failures. Where your own docs already say something, the profile holds a short digest that points at the doc, and notes which version of it was read, so Sparkle can tell later when it has changed. It shows you what it found and what it did not, and for each thing it did not find you choose: point it at a file, tell it now, or say it does not exist. Anything left open becomes one roadmap item, `profile-gaps.md`. It also writes `sparkle-config.md` (the version stamp and your git settings: which branches are protected, where task PRs go, where worktrees live). Other folders (`tasks/`, `roadmap/`, `design/`, `completed/`, ...) appear when Sparkle first writes into them
- Add a short block (14 lines, between `<!-- sparkle:begin -->` and `<!-- sparkle:end -->`) to your project's `CLAUDE.md`. It points every Claude Code session at `/sparkle:go` and states three git rules. Running ignite again replaces only that block
- Suggest which kinds of quality the project should be held to, and offer a GitHub workflow that runs your tests on every Pull Request. It writes each one only if you say yes (see below)
- Offer, when it applies: the Story Complete spec gate (see [§12](#12-troubleshooting-and-faq)), and a "Known Failures" list for tests that already fail on your main branch
- Commit all of it. On a project with protected branches that means a `chore/sparkle-init` branch and a pull request

**Merge that setup PR before you start your first task.** Until it is merged, other commands cannot see the `.sparkle/` files, because Sparkle reads them from your main branch.

Ignite copies no scripts or hooks into your project.

**What "quality" means for your project.** Passing tests is one kind of quality. Sparkle knows 53 kinds, called *quality dimensions*: security, accessibility, how errors are handled, how fast a page loads, and so on. `/sparkle:ignite` looks at what your project is (does it have a web page? an API? does it call an AI model?) and suggests a short list in `.sparkle/quality.md`, each one marked `enforce` (must pass), `advise` (reported, never blocks), `off`, or `n/a` with a reason. You read it and say yes or no. If you never make the file, Sparkle uses its defaults: 14 dimensions enforced and 3 advised, the checks it has always run.

If your project already has tools of its own (a test-coverage setting, Dependabot, a code linter), ignite notices them and does not suggest those again. Its last step shows your first **sparkle profile** (see [§5](#5-the-only-command-you-need-to-memorize)), with that list of tools beside it. On a new setup every row says no reading yet, because no task has been checked. That is expected.

For a large existing codebase, `/sparkle:ignite` ends by suggesting you run `/sparkle:c4` (see [§8](#8-complete-command-reference)), in a session of its own and not inside ignite, to build a detailed map of the system. This makes later planning much more accurate, at the cost of some upfront time.

Ignite runs on Claude's Sonnet model at medium effort, whatever model your session uses, because setup is reading and asking, not deep design.

After the setup PR is merged, you're ready to give Sparkle its first task. Ignite's last message points you at `/sparkle:spec "<your idea>"`, which talks an idea into a plan. For a fix you can say in one sentence, `/sparkle:build "<request>"` is the quicker way, and the walk-through below uses one.

---

## 5. The Only Command You Need to Memorize

Everything in Sparkle can be driven by explicit commands (`/sparkle:spec`, `/sparkle:build`, etc.), but you don't need to remember the sequence. One command figures out what to do next by looking at the state of your project:

```
/sparkle:go
```

Run it with no arguments and it will:

- Tell you what's currently in progress, by whom (shown by their git author name), and how far along it is
- If you're in the middle of a task, run the next logical step for you automatically
- If nothing is in progress, show you a status summary and suggest what to start next

It also has one subcommand:

```
/sparkle:go status        # show what everyone is working on, what is ready to start, and the sparkle profile
```

The **sparkle profile** in `/sparkle:go status` is a table of the quality dimensions your project chose: for each one, how close the latest check came to its target, and whether that reading is recent. It ends with the gaps, cheapest to close first: a check that only needs running again, then findings to fix (fewest first), then a share to raise, then a dimension nothing can check yet. If you want one yes-or-no answer (does every `enforce` dimension meet its target, with a recent reading?), `scripts/quality-profile.sh --verdict` gives it, and can be run as a step in your GitHub workflow.

When a task has an open PR, `/sparkle:go` also shows what its checks say (`checks: passing`, `failing: <names>`, or `pending`). If a check is failing it offers a repair, `/sparkle:build <slug> --ci-repair`, which makes up to three attempts to fix the failing check and runs only when you say yes.

**Rule of thumb:** if you're not sure what to type next, type `/sparkle:go`.

---

## 6. Your First Task, Start to Finish

Let's walk through the simplest possible case — a quick fix — end to end.

### Step 1: Describe the task

```
/sparkle:build "Fix the typo in the welcome email subject line"
```

Scout reads the code, finds the one file involved, and shows you a one-row table: one task, `fix-typo-welcome-email-subject`, with the step it skips (the specification) and why. Because it's a single task and every check stays in, there is nothing for you to approve: Sparkle saves it without asking, shows you that table so you can see what will run, and carries straight on (say so if you want a step changed):

- Creates a branch and a worktree for it: `fix/fix-typo-welcome-email-subject`
- Writes a task file describing what's being done
- Writes a test proving the correct subject line, fixes the code, and confirms the test now passes
- Then runs the same checks a bigger task gets: a verifier (the affected tests, build, lint), a standards check, and an adversarial verifier that tries to break the change. Scout can skip one of these for a task, and says why in a marked row you approve (a task that skips one is not saved silently). Verify works the same way: Scout can drop it for a task with nothing to run, such as a docs-only change, only with a reason you approve. A task that skips the specification also skips the phase-by-phase approval, not the checks. It runs once, in one pass, inside `/sparkle:build`

### Step 2: Verify

Sparkle prints what changed and a suggested next step, something like:

```
Next likely: /sparkle:verify fix-typo-welcome-email-subject
```

```
/sparkle:verify fix-typo-welcome-email-subject
```

Before anything else it runs your full test suite once (build only ran the tests the change could affect). Then it runs the finished fix the way a real user would: a browser for a web app, the project's real command or request for anything else. It checks what comes back against what the task promised, and at the end it writes a short note of how the task went (what was hard, what to do differently next time). Every task goes through verify, unless Scout's task list dropped it with a reason you approved, such as a docs-only change with nothing to run.

### Step 3: Close it

```
/sparkle:close fix-typo-welcome-email-subject
```

This writes a short summary of the completed task, saves what the task taught as learned rules, and — this is the important part — **opens a Pull Request** so the change can be reviewed and merged into the main project. Sparkle prints you the PR link. Go look at it, and merge it when you're happy (or ask a teammate to).

That's the entire loop for small work: describe it, let Sparkle build it, verify, close.

---

## 7. A Bigger Example: Building a Real Feature

Now the full path — for anything that needs actual planning. There are two ways to start this: the conversational way (recommended if you're new) or the explicit step-by-step way.

### Option A — Just talk about it (`/sparkle:spec`)

```
/sparkle:spec I want users to be able to reset their password by email
```

This starts a back-and-forth conversation. Sparkle asks one question at a time (never a wall of questions at once), grounds every question in what it already knows about your product, proposes a couple of different approaches with trade-offs, and walks you through the design section by section, asking for your approval as it goes. Nothing gets written to disk until you approve the whole design.

Once you approve, it writes the feature spec (purpose, success criteria and design) down and hands it to Scout, which splits it into tasks for you to approve — for password reset, maybe "the reset request form", "the email and reset link", and "the new-password screen". It saves both and tells you which task to start first.

This is the easier on-ramp if you don't yet have a strong opinion about how the feature should work.

### Option B — Step by step (more control)

If you already know roughly what you want and prefer to drive each stage yourself:

**1. Add it to the roadmap.**

```
/sparkle:roadmap feature create Password Reset via Email
```

Scout splits the feature into tasks and shows you the list to approve — say `reset-request-form`, `reset-email-link`, and `new-password-screen`, each with what it waits on. Sparkle records the feature and its tasks (on the `chore/sparkle-admin` branch, see [§2](#2-five-ideas-worth-understanding-before-you-start)). This is your project's running list of "things we plan to build" — visible any time with `/sparkle:roadmap view`. Each step below is for one task; `/sparkle:go` always tells you which task is ready next.

**2. Specify the first task.**

```
/sparkle:spec reset-request-form
```

Sparkle reads everything it knows about your product and codebase, then drafts a specification — what triggers this feature, what "success" looks like, exactly which button/page/message is involved. You review it: approve as-is, request changes, or flag that a design decision is still open.

**3. Settle the open decision, if there is one.**

There is no separate design command. When the task is a decision Scout split out, or the plan found something still unclear, `/sparkle:spec` runs a **design options** stage inside the same run: specialized design helpers (for the on-screen experience, the overall structure, tricky logic) write the options down, and you approve a written design before any code is touched. A task that is only a decision keeps just `spec` and `close`: it builds no code, and its close-out is what frees the tasks waiting on it. To settle a question with outside evidence first, run `/sparkle:spec <slug> --mode architecture` (or another mode), or `/sparkle:spec <topic> --topic` for a question with no task yet.

**4. Build it.**

```
/sparkle:build reset-request-form
```

Each call to `/sparkle:build` completes exactly **one phase** — writes tests first, writes code to pass them, checks the code for quality, updates Sparkle files — and then stops so you can check the phase's evidence (tests, mutation score, what was left untested) and approve it before continuing. Because Scout already sized each task to one session, most tasks are a single phase. If a plan does have more than one, run it again for the next:

```
/sparkle:build reset-request-form
```

...and keep going until, after the last phase, it points you to `/sparkle:verify`. One phase at a time is the only mode.

**5. Test it like a real user (required).**

```
/sparkle:verify reset-request-form
```

Sparkle drives an actual browser through the feature — clicking, typing, checking what appears on screen — playing the role of a real user, including checking accessibility. It reports anything broken or confusing, categorized by severity. On a full pass, it also writes a test spec (plain steps, not test code) that you can turn into an automated regression test. (The first time you run it in a project, verify asks you a few questions — your site's URL, login, test personas — and writes `.sparkle/e2e-config.md`; with nobody to ask, it prints a SETUP NEEDED block and stops.) A project that is not a web app gets its real command or request run instead, and the result checked against the task's acceptance criteria. The first run of a project also drafts `.sparkle/ux-patterns.md` from the screens it sees (a starting point for you to correct), so later runs can flag UI that breaks the pattern. Checks that need the running app, such as response time (latency), are measured here, not at build: build writes them as `pending`, verify fills them in, and one still pending when the task closes counts as not covered. Either way, verify ends by writing a short note of how the task went, which `/sparkle:close` uses.

**6. Close it.**

```
/sparkle:close reset-request-form
```

Writes the final summary, marks the task complete, folds any reusable lessons from verify's note into a "learned rules" file so future tasks benefit automatically — you don't have to re-explain the same correction twice — and opens the Pull Request. Review it, merge it. That summary is also what tells Scout's list the task is done, so, once the PR merges, the tasks that were waiting on it become ready — run `/sparkle:go` to see the next one.

### Running Scout's plan

Scout's plan lists tasks. It does not say how many run at once. You choose that when you run it.

**One task at a time (the default).** Run `/sparkle:go`, start the first ready task, close it, then run `/sparkle:go` again. This works on every plan and every setup, including an IDE session. You see every phase gate yourself.

Close opens the task's pull request. Until you merge it, `/sparkle:go` shows that task as `closed, PR open`, and any task that waits on it stays blocked. Close's report names those tasks as "Waiting on this merge", so you know which PR to merge first.

**Several tasks at once (optional).** `/sparkle:go` prints a `together` line when two or more ready tasks share no file. Those tasks cannot collide when they merge, so they can run side by side. A task that shares a file with another ready task is left off the line. Run that one after the other.

To run tasks side by side, start one headless session per task, each in its own worktree. Headless means `claude -p`, which runs a prompt without a terminal chat ([docs](https://code.claude.com/docs/en/headless)). A worktree is a separate checkout on its own branch, so the sessions never edit the same files ([docs](https://code.claude.com/docs/en/common-workflows#run-parallel-sessions-with-worktrees)). For two ready tasks, `add-login-form` and `add-footer-links`:

```bash
git worktree add ../wt-login-form -b feat/add-login-form
git worktree add ../wt-footer-links -b feat/add-footer-links
(cd ../wt-login-form && claude -p "/sparkle:build add-login-form") &
(cd ../wt-footer-links && claude -p "/sparkle:build add-footer-links") &
```

Slash commands work inside `claude -p` ([docs](https://code.claude.com/docs/en/headless#create-a-commit)). Leave out `--bare`: it skips installed plugins, so Sparkle would not load ([docs](https://code.claude.com/docs/en/headless#start-faster-with-bare-mode)). A headless session cannot ask you a question, so keep this for tasks that drop `spec` and build in one pass. Run `/sparkle:verify` and `/sparkle:close` for each task yourself afterwards.

**What it costs.** Each session is a full session. It loads its own context and runs its own build agents, and all of it counts toward your usage limits. Running side by side finishes sooner, but it does not use fewer tokens, and it spends your limits faster. If your plan has tight limits, or you want to watch each step, stay with one at a time.

---

## 8. Complete Command Reference

Every command starts with `/sparkle:`. Arguments in `<angle brackets>` are required; `[square brackets]` are optional.

### Getting started & everyday use

| Command | What it does |
|---|---|
| `/sparkle:go` | The entry point. With no argument, figures out what to do next. See [§5](#5-the-only-command-you-need-to-memorize). |
| `/sparkle:ignite` | One-time setup: creates the `.sparkle/` folder for a project. It takes no arguments. Run it again to refresh the files after Sparkle itself is updated, or to move them to a new major version. |
| `/sparkle:doctor` | A health check — reports problems with your git/GitHub setup and how to fix them. `--normalize` fixes file drift; `--dry-run` shows what it would change. See [§11](#11-checking-on-project-health). |

### Planning & design

| Command | What it does |
|---|---|
| `/sparkle:roadmap [subcommand]` | Manage the running list of features, their tasks, and releases (see table below). |
| `/sparkle:spec <idea \| question \| task-slug>` | The front door for shaping work. A task slug gets its specification (acceptance criteria, tests, phases). Free text is talked into a feature spec, then split by Scout; if it is unclear, one question asks whether you want to build something or settle a question. Its modes: `--topic` researches a question with no task yet; `--mode <landscape\|architecture\|build-vs-buy\|evaluation\|implementation-scope\|deep>` gathers graded evidence (adopt / borrow / trap / defer) before a choice; an open design decision gets its options written and approved here too. |

**`/sparkle:roadmap` subcommands:**

```
/sparkle:roadmap view                              # see the whole roadmap
/sparkle:roadmap view v1.0.0                        # see one release
/sparkle:roadmap feature create [name]              # add a new feature; Scout splits it into tasks
/sparkle:roadmap feature scout [feat-slug]          # re-split a feature whose task list is out of date
/sparkle:roadmap feature update [feat-slug]         # edit a feature's description/priority
/sparkle:roadmap feature move [feat-slug] [version] # reassign a feature to a different release
/sparkle:roadmap version create [name]              # start a new release, e.g. v1.0.0
/sparkle:roadmap version activate [name]            # lock in the feature list, set a target date
/sparkle:roadmap version release [name]              # mark a release as shipped (permanently locked)
```

### Building

| Command | What it does |
|---|---|
| `/sparkle:build <slug>` | Build a task. A task that keeps the specification builds one phase per run, and stops after each for you to approve it on its evidence. A task that drops it runs its checks in one pass. |
| `/sparkle:build "<request>"` | Scout sizes a new request first. One small task that needs no approval is built at once; anything else is saved and shown, and you are told which command comes next. `--ci-repair` fixes a failing PR check. |

### Verifying & documentation

| Command | What it does |
|---|---|
| `/sparkle:verify <slug>` | Run the finished work the way a user would, and write the short note of how it went that `/sparkle:close` needs: a real browser for a web app (checking functionality and accessibility), the project's real command or request for anything else. Required for every task. |
| `/sparkle:c4` | Builds a detailed, navigable map of a codebase's structure — useful mainly for large, pre-existing projects so planning has accurate ground truth to work from. |

To map a codebase, run it with no argument. Run it again later and it re-walks only what changed:

```
/sparkle:c4
/sparkle:c4 --scope apps/api    # map one folder only
```

### Wrapping up

| Command | What it does |
|---|---|
| `/sparkle:close <slug>` | Close out a verified task: write its summary, fold what it taught into the learned rules, and open the Pull Request that gets it reviewed and merged. |
| `/sparkle:reflect <slug>` | Optional. A deeper retrospective on a finished task, beyond the short note verify already wrote; `/sparkle:close` reads it too when it exists. |

### The typical path

```
Any new idea:  /sparkle:spec "<your idea>"  (or /sparkle:roadmap feature create; /sparkle:build "<request>" for a quick fix you can state in a sentence)
                → Scout's task list → you approve it

Then, one task at a time (/sparkle:go names the next one):

  task that drops spec:  /sparkle:build <slug> (one pass) → /sparkle:verify → /sparkle:close

  task that keeps spec:  /sparkle:spec <slug> (decision options inside it, if flagged)
                → /sparkle:build → /sparkle:verify → /sparkle:close

  Optional, between verify and close: /sparkle:reflect <slug> for a deeper look back.
```

---

## 9. What's Happening Behind the Scenes (Subagents)

When you run a command like `/sparkle:build`, Sparkle doesn't do everything in one continuous thread of thought. It hands off specific jobs to focused **subagents** — smaller, specialized AI helpers that get only the information they need for their one job, then report back. You never talk to these directly; think of them as a small internal team Sparkle manages for you.

This matters for two reasons you'll actually notice:

- **Quality.** A helper whose only job is "write the tests" doesn't get distracted by implementation details, and vice versa — the same way a fresh pair of eyes on a code review catches things the original author missed.
- **Cost and speed.** Sparkle also assigns cheaper, faster AI models to mechanical jobs (routing, formatting, running checks) and reserves the more powerful, more expensive models for genuine judgment calls (architecture decisions, tricky designs, hard debugging). You get speed where it doesn't matter and depth where it does.

Roughly, the helpers group into:

| Group | What they do |
|---|---|
| **Build team** | Writes tests then code (in that order — this is the TDD rule from [§1](#1-what-sparkle-actually-does)), runs the tests and fixes failures, checks the code against your rules and the quality dimensions your project chose, tries to break the tests to prove they catch mistakes, and updates Sparkle files with what changed. |
| **Design team** | Explores structural, interface, user-journey, and algorithm decisions and drafts specifications, all during `/sparkle:spec`. |
| **Research team** | Used by `/sparkle:spec`'s research modes — gathers evidence from documentation, real-world usage, and expert discussion before you commit to a risky approach, and stress-tests the strongest candidates before recommending one. |
| **Testing team** | Drives the browser during `/sparkle:verify`, checks for accessibility problems, and (on success) writes a test spec you can turn into an automated regression test. |
| **Mapping team** | Used by `/sparkle:c4` — reads through the whole codebase directory by directory and builds up an increasingly high-level map of how the system fits together. |
| **Wrap-up team** | Reviews finished work after all phases are done and extracts lessons for `/sparkle:reflect`, the optional deeper look after `/sparkle:verify`. |

---

## 10. Teaching Sparkle Your Own Rules

If your project has standards you want every AI-written piece of code to follow — "always validate this a certain way," "never use that library," "this module has special security requirements" — you can write those down once instead of repeating them in every conversation.

Create a file in `.sparkle/agent-rules/`, for example `.sparkle/agent-rules/typescript.md`:

```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]
priority: medium  # low | medium | high | critical
---

Always use strict null checks. Never use `any` — use `unknown` and narrow it.
```

The `globs` field says which files this rule applies to (here: any TypeScript file). You can also target rules by folder (`paths: ["src/auth/"]`) or by topic keyword (`topics: ["security"]`). Higher-priority rules win if two rules conflict.

Sparkle rebuilds the rules index by itself at the start of the next command when it is out of date. From then on, any AI helper touching a matching file automatically follows your rule — no need to repeat it.

**Sparkle also learns on its own.** At `/sparkle:close` (from the note `/sparkle:verify` wrote), and at `/sparkle:reflect` if you run it, it looks for patterns worth remembering ("this kind of mistake happened, and here's the fix"). It proposes them as low-priority rules for `.sparkle/agent-rules/_learned/` on one rolling pull request, `chore/sparkle-learning`, never on the task's own PR. Read the rules there. A rule takes effect when you merge that PR, and each task picks it up at its next Sparkle command. A rule that three tasks confirm moves up to medium. A lesson that is never seen again is removed after 90 days (unless it was marked high-stakes), and you can always inspect, edit, or delete them like any other file. The learning PR names every rule added, changed, merged or removed, so you can review it.

---

## 11. Checking on Project Health

If something feels off — commands behaving strangely, a task stuck, Pull Requests not opening — run:

```
/sparkle:doctor
```

It checks your project's Git and GitHub setup end-to-end, plus your Sparkle files (including `.sparkle/profile.md`, where it flags a profile that breaks its own format as yellow and notes sources that changed since it was written or questions still open as info, and `.sparkle/quality.md` and the GitHub workflow made from it, if you have them), and reports each check as green (fine), yellow (a minor problem, with a one-line fix), red (something that will actively cause problems — fix before continuing), or info (not applicable to your project, or advice only; never a failure). Nothing here requires deep git knowledge; every yellow/red line tells you exactly what to run to fix it.

If it finds structural drift (files in the wrong place, duplicate/misnamed Sparkle files), you can have it fix that automatically:

```
/sparkle:doctor --normalize
```

This writes its fixes through the normal Pull Request process — it never silently rewrites your project.

---

## 12. Troubleshooting and FAQ

**"Uncommitted Sparkle changes" halted a command.**
Sparkle refuses to run when there are unsaved changes sitting in the `.sparkle/` folder — this is a deliberate safety rule, not a bug. Save (commit) or discard those changes first, then re-run the command. If you're not sure how, ask Claude directly: "I got an 'uncommitted Sparkle changes' error, can you help me commit or stash this?"

**A command stopped with `SPARKLE VERSION MISMATCH` ("This project's Sparkle files predate the current major release").**
Sparkle was updated to a new major version (say 18.x to 19.x), and your project's `.sparkle/` files still carry the old version stamp. Run `/sparkle:ignite` once in the project to bring them up to date, then re-run your command. Minor and patch updates never stop a command. If the message is `SPARKLE VERSION UNKNOWN` instead, the project has no version stamp yet; `/sparkle:ignite` fixes that too.

**A task turned out bigger than Scout said.**
It happens — a file nobody expected, a decision nobody named. Sparkle stops and says so rather than quietly growing the task. Re-split the feature with `/sparkle:roadmap feature scout <feat-slug>`; tasks already finished stay as they are, and you approve the new list.

**I don't know what to run next.**
Type `/sparkle:go`. It's designed exactly for this — it reads the state of your project and tells you.

**Can I have more than one task going at once?**
Yes. Every task lives on its own branch, so multiple tasks (yours, or a teammate's) can be in progress simultaneously without interfering. `/sparkle:go status` shows everything currently in flight.

**What if Claude Code crashes or I close the terminal mid-task?**
Nothing that was committed is lost. Sparkle keeps no record of where a run stopped, so run the command again. `/sparkle:build` builds the first phase not yet ticked, and `/sparkle:go` shows which tasks are done, in progress, ready or blocked, read from git. Claude Code's own `/resume` also picks the session back up.

**Where do I see what Sparkle verified?**
At the end of every phase, `/sparkle:build` shows that phase's evidence before asking you to approve it. That evidence includes one line for each quality dimension your project chose: what checked it, what it measured, and the result. When the work is finished, the Pull Request that `/sparkle:close` opens collects it all in a trust package, including a list of what was not covered and the sparkle profile. The diff is there too if you want it; the link is printed for you.

**My project describes what it should do as a Story Complete universe. Can Sparkle check the work against it?**
Yes, if you turn it on. `/sparkle:ignite` offers to: it looks for your universes folder, asks which universe to check against, and writes the choice for you. To do it by hand, put the folder that holds your universe in `.sparkle/sparkle-config.md`, under `## Story Complete`, as `universe_path` (for example `universe/my-product`). From then on `/sparkle:build` won't start until that folder exists and Story Complete's `nsm-validate` tool is installed, and every build phase runs `nsm-validate` before it commits. a task that drops spec (built in one pass) is asked to run it too, but that isn't enforced yet. If the universe itself has a problem, Sparkle stops and says so. If the check couldn't run at all (the tool isn't installed, or the folder is empty or wrong), it stops with a different message that tells you what to fix or install. What it does not check yet is whether your tests actually cover the universe's scenes; that comes later.

**A test already fails on my main branch. Will it block every task?**
Not if you list it. `.sparkle/profile.md` has a `Known Failures` section: one row per test (its id, what fails, since when, why it is known). `/sparkle:ignite` offers to add rows for tests that fail on your target branch too. The build verifier reports a listed failure as known instead of failing the phase, and tells you when a listed test starts passing, so its row can go. A failure that is not listed still fails the phase.

**A Sparkle command shows no description in Claude Code's skill list.**
Nothing is wrong with the command. Claude Code gives the list of skill descriptions a budget of 1% of the model's context window, and when your skills overflow it, it drops the descriptions of the ones you use least ([Claude Code docs](https://code.claude.com/docs/en/skills), "Skill descriptions are cut short"). The command still works when you type it. To keep more descriptions, raise the budget with the `skillListingBudgetFraction` setting or the `SLASH_COMMAND_TOOL_CHAR_BUDGET` environment variable, or turn skills you do not use down to name-only in `skillOverrides`.

**Where do a task's files live on my disk?**
A task is built in a separate folder (a *worktree*) under `~/sparkle-wt/<repo-slug>/`, so it does not touch the files you have open. `git worktree list` shows the path. To keep worktrees somewhere else, put one path in `.sparkle/.local/worktree_root`; that file is gitignored, so it is yours alone. Every task, small ones too, is built on its own `<type>/<slug>` branch in a worktree. After a PR is merged, the next Sparkle command removes the worktree and branch it finds merged.

**Do I have to use the step-by-step commands, or can I always just talk to it?**
`/sparkle:spec <idea>` works for anything — it settles the design with you, then Scout splits it into tasks, the same as the manual route does. Use the explicit commands when you want more direct control over any one stage.

---

## 13. Story Complete (optional)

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

With the key set, `scripts/spec-gate.sh` runs `nsm-validate --path <universe_path>` at three points: when `/sparkle:build` starts, at Step 7.4 of each phase, and before the commit of a task that drops `spec`. It reports through its exit code, never an AI's judgment. Its last line always starts with `spec:`.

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

A team adds "reset a password by email" and keeps its spec in `universe/acme`. They write the scene nodes, then run:

```bash
nsm-validate --path universe/acme
```

If it says a precondition is unsatisfiable, a scene is missing upstream: nothing produces "verified email". Author that scene or fix the name, and run it again. When it prints `Overall: PASS`, the spec is coherent. Then:

```
/sparkle:spec Password reset by email, matching universe/acme
/sparkle:build reset-by-email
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

---

## 14. Glossary

| Term | Meaning |
|---|---|
| **Agent / subagent** | A focused AI helper Sparkle spins up for one specific job (writing tests, reviewing code, designing a screen). Managed automatically — you don't talk to these directly. |
| **Branch** | A separate, safe copy of the project for making changes without affecting the main version. |
| **Commit** | A saved checkpoint of changes, with a short description of what changed. |
| **Feature** | A planned piece of work tracked on the roadmap. Scout splits it into tasks. |
| **Steps** | The steps a task keeps and the ones it drops, each drop with a reason. A task that drops the specification goes straight to a tested fix; one that keeps it gets the specification first. Scout writes the list; you approve it. |
| **Scout** | The helper that reads the code a request touches, measures it, and splits the work into session-sized tasks for you to approve (see [§2](#2-five-ideas-worth-understanding-before-you-start)). |
| **`.sparkle/` folder** | The `.sparkle/` folder — the project's shared, persistent record of context, decisions, and progress. |
| **Phase** | One reviewable chunk of a multi-step build. Bigger features are split into several phases, each completed and checked before the next begins. |
| **Pull Request (PR)** | A formal, reviewable request to merge a branch's changes into the main project. Its title follows your project's own commit style (for a task, `<type>(<slug>): …`, such as `fix(login-form): …`), and a `sparkle:*` label marks it as Sparkle's. |
| **Quality dimension** | One kind of quality Sparkle can check, such as security or accessibility. Your project picks which ones it is held to in `.sparkle/quality.md`. |
| **Roadmap** | The running list of planned features, grouped into versions/releases. |
| **Close** | The final step for a task (`/sparkle:close`): write a summary, mark it complete, and open the Pull Request. With the default settings it never merges. |
| **Slug** | A short, readable, URL-safe identifier for a task or feature, e.g. `fix-login-button`. |
| **Sparkle profile** | A table of your chosen quality dimensions showing how close each one is to its target. Shown by `/sparkle:go status` and in every Pull Request's trust package. |
| **Trust package** | The section of a Pull Request that `/sparkle:close` fills with the evidence each phase recorded, and a list of what was not checked. |
| **TDD (Test-Driven Development)** | Writing a test that defines "working" before writing the code that makes it pass. |
| **E2E (End-to-End Testing)** | Testing a feature the way a real person would use it — in this case, an AI helper actually driving a browser. |
| **Worktree** | A separate folder on disk holding one branch's files, so several tasks can be worked on at once without their files colliding. |
