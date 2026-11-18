# Sparkle

Sparkle is a Claude Code plugin for building real software with AI coding agents. It takes habits good engineers already trust, such as tests before code, small steps a person reviews, and decisions written down. Then it turns them into checks the agent cannot skip.

You know how agent sessions fail. The context overflows past a handful of files. Tests get skipped when the model feels sure. A decision from day one is gone by day three. These are design problems, not prompting problems. A sign that says "please knock" is a request. A lock on the door is a rule. Sparkle builds locks, and keeps the sign too: a prompt line makes a mistake rare, and the lock behind it makes the mistake close to impossible.

## What you get

- **Rules that hold.** A script or hook blocks a commit to a protected branch, a commit that carries a credential, and a skipped workflow step. The model cannot forget them, because the script exits with an error.
- **Proof that tests ran first.** A hook records every test run. Sparkle refuses to commit a task unless a failing run came before a passing one, and the last run passed on the code you commit.
- **Evidence in the PR.** Each pull request carries a "trust package": the test results, the mutation score (how many deliberate bugs the tests caught), and one line for each quality check your project chose. A reviewer reads proof, not "tests pass".
- **A crash costs one command.** Run `/sparkle:go`. It reads git and tells you which tasks are done, in progress, ready or blocked.
- **Lessons that carry over.** Finished tasks propose rules for the next task. You read them on one rolling pull request, and a rule applies only after you merge it.
- **Cost kept low.** Each agent runs on the cheapest model that does its job well. Cost claims come from measured runs ([how](benchmark/README.md)).

Sparkle is about doing software engineering well, not about doing more of it faster.

## How a task moves

You describe the work. A helper called Scout (it reads the code your request touches and measures it) splits the work into small tasks. You approve the list. Then each task runs through the same steps.

```
request ──► Scout splits it ──► you approve the task list ──► one task at a time:

  small task (no open decision):  /sparkle:build <slug> ──► /sparkle:verify ──► /sparkle:close
  larger task:                    /sparkle:spec <slug>  ──► /sparkle:build ──► /sparkle:verify ──► /sparkle:close
```

The steps form a loop. Each stage commits a file the next stage reads, git holds the state, and the chain of commits is the audit trail ([how](docs/technical-guide.md#the-loop)). You sit above it: you approve the plan before and read the trust package after.

A slug is a short name for a task, such as `fix-blank-name-greeting`. If you are not sure what to type next, type `/sparkle:go`. The examples in the docs use one tiny project, `hello-world`, a Python greeting program you can find in [`benchmark/fixtures/hello-world/`](benchmark/fixtures/hello-world/).

## Quick start

You need Claude Code, Git and the `gh` command-line tool, signed in to GitHub. You also need `jq` and bash. Without `jq`, Sparkle blocks every `git commit` and `git push` from Claude Code, so install it first.

1. Install the plugin:

   ```bash
   claude plugin marketplace add marc-gardiner/claude-marketplace
   claude plugin install sparkle@marc-gardiner-plugins
   claude plugin enable sparkle@marc-gardiner-plugins
   ```

2. Start a new Claude Code session, then run `claude plugin list`. You want `sparkle@marc-gardiner-plugins` shown as enabled.
3. In your project, run `/sparkle:ignite`. It writes the `.sparkle/` folder and opens a setup PR. Merge that PR before your first task.
4. Start your first task:

   ```
   /sparkle:build "Fix hello.py so a blank name greets World"
   ```

   You see a one-row task table, then the tests, the fix and the checks. The last line reads `Next likely: /sparkle:verify fix-blank-name-greeting`. Run that command next.

If the install fails with `Permission denied (publickey)`, or you want the full walk-through, see the [user guide](docs/user-guide.md#installing-sparkle). To update later, run `claude plugin marketplace update marc-gardiner-plugins`, then `claude plugin update sparkle@marc-gardiner-plugins`, then `/sparkle:ignite` in each project ([CLI reference](https://code.claude.com/docs/en/plugins/cli-reference#plugin-update)).

## Commands

Each command has a worked example in the [user guide](docs/user-guide.md#command-reference): what you type, what you see and what to do next. You type `/sparkle:ignite`, `/sparkle:c4`, `/sparkle:doctor`, `/sparkle:bug-hunt` and `/sparkle:docs-review` yourself. Claude does not start those five on its own.

| Command | Purpose | Tasks |
|---------|---------|-------|
| `/sparkle:go` | Start here. Works out where your work stands and what to run next. | All |
| `/sparkle:ignite` | Set up Sparkle in this project — its files, git config, optional CI | - |
| `/sparkle:roadmap` | Track what you're building and when — features, versions, releases | All |
| `/sparkle:spec` | Shape work before it is built: an idea into a feature spec, a question into graded evidence, or one task into its spec | keep spec |
| `/sparkle:build` | Write the failing tests, then the code that passes them. Takes a task slug, or a request that Scout sizes first | All |
| `/sparkle:c4` | Map the codebase as C4 architecture docs, built up from the code. Safe to re-run. | Optional, in its own session, on large brownfield codebases |
| `/sparkle:verify` | Run the finished work the way a user would — a browser for a web app, the real command for anything else | All |
| `/sparkle:reflect` | Look back at finished work and record what the next task should do differently | All |
| `/sparkle:close` | Close out the finished task, promote what it taught, and open the PR | All |
| `/sparkle:bug-hunt` | Hunt the whole repo for bugs and prove each with a failing test. Writes the fix plan, never the fix | - |
| `/sparkle:docs-review` | Check the docs against the code and each other, then fix them one decision at a time | - |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found | - |

`/sparkle:bug-hunt` and `/sparkle:docs-review` look at the whole repo, not one task, and run in a project with no `.sparkle/` folder. The hunt proves each bug with a test that fails today and writes a fix plan. The review fixes your docs one decision at a time.

A command stops with a usage message if you give it a `--` flag it does not list. This catches a misspelled flag before it is read as part of your request.

## Where to read next

| You want to | Read |
|---|---|
| Use Sparkle, with no engineering background assumed | [`docs/user-guide.md`](docs/user-guide.md) |
| See the whole pipeline on one page | [`docs/field-guide.html`](docs/field-guide.html), opened in a browser |
| Learn how Sparkle is built, with diagrams | [`docs/technical-guide.md`](docs/technical-guide.md) |
| Learn how Sparkle decides work is good | [`docs/quality-in-plain-words.md`](docs/quality-in-plain-words.md) |
| Write your own agent rules | [`docs/agent-rules-examples.md`](docs/agent-rules-examples.md) |
| See every call Sparkle makes over the network | [`docs/network-calls.md`](docs/network-calls.md) |
| Contribute | [`docs/guiding-principles.md`](docs/guiding-principles.md), [`docs/writing-guide.md`](docs/writing-guide.md) and [`CLAUDE.md`](CLAUDE.md#development) |
| See what Sparkle chose not to do | [`docs/not-doing.md`](docs/not-doing.md) |

## Honest limits

A discipline that hides where it is weak is not one. Sparkle does not do the following.

- **It works with Claude Code only.** The plugin loader, hooks and marketplace are Claude Code's own. [`CLAUDE.md`](CLAUDE.md#claude-code-coupling-the-vendor-seam) names the dependency.
- **Tests first does not prove the tests are good.** It proves they exist and failed before the code. The adversarial verifier's mutation checks close part of that gap. [`docs/quality-engineering-strategy.md`](docs/quality-engineering-strategy.md) covers the rest.
- **Judging a spec leans on model opinion.** Gates around running code rest on something that ran: tests, build, lint and commit checks. Scout's size numbers are measured. Deciding what to build is still mostly judgment.
- **The full test suite runs on Linux only.** Before each pull request it runs on Linux in Docker, plus a subset on Windows. A Windows-only break elsewhere can stay hidden until someone starts the full Windows run.
- **It supports three stacks.** They are .NET/C#, TypeScript or JavaScript on Node and Bun, and Python. The per-language tables also hold rows for Go, Rust, Ruby, PHP, Java, Kotlin and Swift as a starting point. Those rows are untested, and `/sparkle:ignite` says so when your main language is one of them.

## Contributing

1. Fork the repository.
2. Create a branch named `type/short-description`, such as `feat/my-feature`.
3. Change the files, following [`docs/writing-guide.md`](docs/writing-guide.md) for docs.
4. Run the tests your change touches with `bash tests/pr-checks.sh --filter <pattern>`. They run in a Linux container ([`tests/README.md`](tests/README.md)). [`CLAUDE.md`](CLAUDE.md#development) covers the PR body check and the version bump.
5. Open a pull request that says what changed, what you tested and what could break.

## License

Sparkle is released under the [MIT License](LICENSE). Copyright (c) 2026 Marc Gardiner.

This distribution bundles one third-party component under a different license:

| Component | Version | License | Location |
|---|---|---|---|
| [axe-core](https://github.com/dequelabs/axe-core) (Deque Systems) | 4.10.2 | [MPL-2.0](https://www.mozilla.org/en-US/MPL/2.0/) | `vendor/axe.min.js` |

MPL-2.0 is file-level copyleft: it covers `vendor/axe.min.js` alone and does not extend to the rest of Sparkle. The file is redistributed unmodified with its original copyright notice. See [NOTICE](NOTICE) and [`vendor/README.md`](vendor/README.md).

## Support

- Issues: https://github.com/marc-gardiner/sparkle/issues
- Discussions: https://github.com/marc-gardiner/sparkle/discussions
