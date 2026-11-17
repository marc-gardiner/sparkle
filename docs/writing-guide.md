# Writing guide

How to write the docs people read: `README.md` and `docs/`. It builds on the
[Google developer documentation style guide](https://developers.google.com/style). It adds ideas
from [Diataxis](https://diataxis.fr/) (what each doc is for) and the
[plain language guidelines](https://digital.gov/guides/plain-language) (word choice).

This guide is for text a person reads. It is not for `commands/`, `agents/` or `context/`. Those are
prompts for a model, which needs exact rules and full conditions, and rewriting them in friendly
prose could drop one. Two places in `commands/` are for people and follow this guide. One is each
command's `description:` line, which the slash menu shows. The other is any text a command prints
for you to read: usage errors, status, the `Next likely:` line and the PR body.

## Who you write for

A developer who has not read Sparkle's code. Explain things the way you would to a junior
developer: say what the code does, what input breaks it, what happens, and why the fix works. Do
not talk down. Marc's own voice guide is for text written as him; this one is for documentation, so
it asks for the same flat, direct tone but does not copy his phrasing.

## The rules

1. **Say what the reader does, with "you".** Write "You run `/sparkle:go`", not "the user invokes
   it".
2. **Active voice, present tense.** Name who does what. Write "Sparkle checks the graph", not
   "graph validation is performed".
3. **One idea per sentence. Aim for 20 words or fewer, and never go over 25.**
4. **Use common words.** Write "use", not "utilize"; "check", not "verify", unless `verify` is the
   command name. <!-- style-ok -->
5. **Explain a term the first time you use it, in one clause.** After that, use it the same way
   every time. A glossary is the fallback, not the first fix.
6. **Lead with the point.** The first sentence of a page and of each section says what it is for
   and what you get.
7. **Give every command one worked example:** what you type, what you see, what to do next.
8. **Put the condition before the instruction.** Write "If the build fails, run X".
9. **Use a numbered list for steps in order and bullets for the rest.**
10. **A picture or an example beats three paragraphs.** If a section has more than about 100
    words of prose and no code block, table, list or diagram, add one or cut the prose.
11. **One kind of doc per file.** A tutorial teaches, a how-to guide does a task, a reference lists
    facts, an explanation says why. Do not teach inside a reference, and do not list every flag
    inside a tutorial.
12. **Use sentence-case headings, descriptive link text and code font for commands and paths.**
    Write "See the user guide", not "click here".
13. **Say what a thing is for before how it works.**
14. **End a long top-level section with a takeaway.** When a section runs past about 40 lines,
    close it with one short line that starts "The takeaway:" and says what to remember. A reader
    who skimmed the section still leaves with the point. This is advice. `docs-style-check.sh`
    does not check it.

## Say this, not this

| Not this | This |
|---|---|
| Scout measures each task's files in tokens, and scout-graph-check.sh refuses a graph with a missing field, a loop, a task over its context budget, or a step a task drops without a reason. | Before you build, Sparkle splits your request into small tasks. A script measures how much of the AI's memory each task needs. It rejects the plan if a task is too big, if tasks depend on each other in a loop, or if a field is missing. |
| Where the plugin's correctness depends on a specific host's mechanics, that dependency is documented in exactly one file, and every other file points there. | Some parts of Sparkle only work because of how Claude Code behaves. Write that down in one file. Every other file links to it. |
| The user invokes the command, and graph validation is performed. | You run the command. Sparkle checks the graph. |
| Utilize the registry in order to simply leverage the lens. | Use the registry to apply the lens. |

## What each doc is for

| Doc | Kind |
|---|---|
| `README.md`, `docs/user-guide.md` | Tutorial and how-to |
| `docs/technical-guide.md`, `docs/guiding-principles.md` | Explanation |
| The command tables and flag lists | Reference |
| The design records (`docs/*-design.md`) | Explanation for maintainers. They keep their own, longer style; the style check skips them. |

## Examples

Every command gets a short block like this one in the user guide:

````markdown
```
/sparkle:doctor
yellow  config-valid  sparkle-config.md has no worktree_root   fix: add the line ...
```

Yellow is a small problem with a one-line fix. Fix it, then run the command again.
````

## Terms to explain

These are Sparkle's own words. The first time a doc uses one, give it a short explanation. The
list lives in `docs/style-jargon.txt`, and the style check reads it.

| Term | One clause |
|---|---|
| Scout | The helper that reads your request and splits it into small tasks |
| Slug | A short name for a task, such as `fix-login-button` |
| Lens | One quality question the standards check asks of a change |
| Seam | A place where Sparkle depends on one vendor's behaviour |
| Trust package | The evidence section of a PR |
| Worktree | A separate folder holding one branch's files |

## The check

`scripts/docs-style-check.sh` reads `README.md` and `docs/*.md` and reports six things: sentences
over 25 words, listed terms with no explanation, filler words (utilize, leverage, in order to,
simply, just, obviously, please note, it should be noted), commands with no usage example,
paragraphs over 100 words with no code block, table or list, and Title Case headings. It prints
what it finds and exits 0. A baseline, `docs/style-baseline.tsv`, holds today's counts, and the
script reports any file that does worse than its row. Add `<!-- style-ok -->` to a paragraph that
has a good reason to break a rule.

A short sentence can still be unclear, so passing the check does not make a doc plain. Read it
aloud once.
