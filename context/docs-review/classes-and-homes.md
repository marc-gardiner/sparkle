# Docs Review: Classes and Homes

Two tables the `/sparkle:docs-review` session uses to turn a finding into a decision. A finding gets exactly one class, and the fact it carries gets exactly one home. The flow is in `${CLAUDE_PLUGIN_ROOT}/context/docs-review/flow.md`; the decision loop that applies them is in `${CLAUDE_PLUGIN_ROOT}/context/docs-review/decision-loop.md`.

## Classes

Give every finding exactly one class. The report's `class` column holds the name as written here.

| Class | Meaning |
|---|---|
| **Wrong claim** | A doc says one thing and the file that decides it shows another: a flag, a default, an exit code, how many things the code holds, what a script does |
| **Duplicate** | The same fact lives in two or more places |
| **Stale snapshot** | A dated measurement or census that no longer matches, often saying so itself |
| **History in a forward doc** | Narrative of how something was found or done, in a doc meant for open work |
| **Router carrying narrative** | An index or register whose entries have become paragraphs |
| **Summary of another doc** | A digest that already disagrees with its source |
| **Lesson filed under its instance** | A transferable rule buried in the story that taught it |
| **Open item buried in history** | A live decision or task hidden inside a record |
| **Wrong pointer or contradiction** | A dead link, a moved doc, a count that does not match the list beside it, or two docs that disagree with each other |
| **Auto-loaded bloat** | Duplicate or history inside a file loaded every session |
| **Deliberate twin** | Two copies for different audiences: keep, and mark each as the other's twin |

**Wrong claim or wrong pointer.** A claim about the code, decided by a code file, is a Wrong claim. A path that resolves to nothing, a heading that is gone, a count that does not match the list under it, or two docs that disagree with each other is a Wrong pointer or contradiction. A count compared with the code is a Wrong claim; a count compared with its own list is a Wrong pointer or contradiction. When both fit, take Wrong claim.

**A deliberate twin is a finding only until it is recognised.** Two copies written for different audiences may stay when each names the other and says which wins. Record the finding as Deliberate twin, with the decision "keep, and mark each as the other's twin" when they do not yet name each other.

## Severity

Severity is `taxonomy://FINDING_SEVERITY` (`${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md` § Severity and INFO). It is the finder's judgment. For a docs review:

| Severity | A finding is this when |
|---|---|
| Blocker | A reader who follows the doc does the wrong thing (a wrong command, flag, path or default), or a file loaded every session carries a contradiction |
| Major | Two docs disagree, a copy already disagrees with its source, or a snapshot says it is stale |
| Minor | A duplicate that still agrees, history in a forward doc, bloat that holds no wrong fact |

## Homes

Each finding's content goes to one home, by kind. Preserve every decision, date and rationale: remove only the repetition and the attribution.

| Content | Home |
|---|---|
| What happened, when, with numbers | The changelog (or the project's history doc) |
| A rule the event taught | The lessons file, filed under its mechanism |
| A live question, task or owed fix | The roadmap or open-concerns doc |
| A ruling that must not be re-litigated | The rulings register |
| What a thing is | One or two sentences where it is defined |
| Nothing (pure repetition) | Delete, leaving a pointer |

The project's own docs name which file is each of these homes (read its `CLAUDE.md` and contributing doc). When the project has no such place, ask before creating a new document. Prefer a new section or a new row in a doc that exists.

## Which scan line starts which class

`scripts/docs-review-scan.sh` prints each of these as a measured line. Reading one gives a finding with basis `measured`; the class is a first guess that the session confirms by reading the place.

| Scan line | Usual class |
|---|---|
| `overlap:` | Duplicate (or Summary of another doc, or Deliberate twin: read both places before choosing) |
| `status:` | History in a forward doc |
| `count:` | Wrong pointer or contradiction |
| `index:` | Router carrying narrative |
| `snapshot:` | Stale snapshot |
| `unresolved:` | Wrong pointer or contradiction |
| `loaded:` | Not a finding by itself. A finding on a loaded file (`overlap:`, `status:`, `snapshot:` or `count:`) becomes Auto-loaded bloat when the repeated or historical text is what makes it large |

A verbatim shared run is only the cheapest duplication to find. Paraphrased duplication, a lesson filed under its instance and an open item buried in history are found by reading, and carry basis `read`.
