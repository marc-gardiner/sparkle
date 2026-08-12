<!--
  Full convention: context/pr-conventions.md § 1 (universal).
  Sections below are the ones a HUMAN (or agent) writes. Risk class, file
  groups and breaking-change status are derived from the diff — do not type
  them by hand; scripts/pr-body-guard.sh checks them against the repository.

  DELETE any section that does not apply. Never leave it with "None" or "N/A"
  — an empty section trains the reader to skip it, including on the PR where
  it matters.
-->

**<additive|mutating>** · <one-line consequence> · **<N min to skim, ~M to review>**

<!--
  2-3 sentences. Release-note register: what is different about how this
  behaves or what it can now do, and why that matters — to someone who was not
  in the room and has ten seconds. Not a restatement of the diff. If it is
  genuinely internal plumbing, say so plainly.
-->

## Start here

<!--
  Review order, not a file list. Group by commit where the history supports it.
  Each entry: what it is, roughly how long, why it is here. End by telling the
  reviewer what they can SKIP and what makes skipping it safe.
-->

1. **[<what> →](<commit or file link>)** · <n files, ~n min> — <why start here>
2. **[<what> →](<link>)** · <n files, ~n min> — <why>
3. **Stop.** <what needs no reading, and the fact that makes it safe to skip>

## Scrutinize

<!--
  1-3 places where being wrong actually costs something. Point at a
  `path/file.ts:120` or a named function — not a whole file. Say WHY: what
  breaks, who it reaches, what it silently corrupts. This section saves the
  most reviewer time of anything here. Delete it only if no such place exists.
-->

- **`path/to/file.ts:120`** — <what goes wrong if this is wrong, and how far it reaches>

## Decisions

<!--
  Up to 3 non-obvious choices. Name the alternative, and say what happens if
  the reviewer disagrees. A decision with no stated consequence is a note.
  Delete if the change made no real choices.
-->

- **<the choice>.** <the alternative and why it lost.> → Disagree, and <what changes>.

## Proof

<!-- Each row: a claim, and the exact command or artifact that settles it. -->

| | Claim | Check it yourself |
|---|---|---|
| ✅ | <claim> | `<command>` → <result> |

## Limits

<!--
  What this does NOT prove. Largest untested claim first. This section builds
  more trust than any other and is the one most often left out.
-->

-

## Rollout & Security

<!--
  Delete unless this is breaking, needs a migration, changes config/env/flags,
  or touches scripts, hooks, permissions, auth, or secret handling.
-->

- **Breaking / migration:**
- **Config, env, flags:**
- **Rollback:**

<details>
<summary><b>Story</b></summary>

<!--
  Chronological, oldest first — the order the work actually happened. One
  bullet per beat that mattered, each opening with a glyph from
  context/pr-conventions.md § 1.6.1, paired with its word:
    🎯 Goal      — what this was actually asked to do, before any code
    🔍 Found     — a constraint, existing convention, or conflict hit mid-work
    🔀 Pivot     — direction changed once new information came in, and why
    💡 Decided   — a choice made in the moment with a real alternative
    📌 Deferred  — something explicitly punted, and where it's tracked
  Skip beats that didn't happen.
-->

- 🎯 **Goal** — <what kicked this off>

</details>
