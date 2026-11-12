# WCAG success criteria for axe-core findings

**Target: WCAG 2.2 AA** — [W3C Recommendation, 12 December 2024](https://www.w3.org/TR/WCAG22/).
**Scanner: axe-core 4.10.2**, vendored at `vendor/axe.min.js`.

The E2E synthesizer reads this file to name the WCAG success criterion behind each
accessibility finding. axe tags every rule it runs (the tag table in its
[API docs](https://github.com/dequelabs/axe-core/blob/v4.10.2/doc/API.md)): a level
tag (`wcag2a`, `wcag2aa`, `wcag21a`, `wcag21aa`, `wcag22aa`, `wcag2aaa`, `wcag2a-obsolete`) and one
tag per criterion, the number without its dots (`wcag143` is 1.4.3, `wcag1412` is 1.4.12). A rule
with neither is a `best-practice` rule: axe's own advice, not a WCAG requirement.

`tests/context/wcag-criteria.test.sh` holds this table to the vendored axe: every criterion tag it
can emit has one row, and axe's level for each rule agrees with the levels below. Refreshing
`vendor/axe.min.js` turns the test red until the table is updated.

## The WCAG line, per accessibility finding

Read the finding's `axe_tags`. For each tag shaped `wcag` + digits, find its row and write
`<criterion> <title>, <level>`, joining several with `; `. Then:

| The tags | Write |
|---|---|
| One or more rows found | `1.4.3 Contrast (Minimum), AA` |
| A row at `AAA` | add ` — above the AA target` after it |
| The `removed` row (4.1.1) | `4.1.1 Parsing, removed in WCAG 2.2 — not a 2.2 criterion` |
| A criterion tag with no row | the tag as it is, ` — not in context/wcag-criteria.md`. Never guess a title |
| No criterion tag, `best-practice` present | `none — axe best-practice rule, not a WCAG success criterion` |
| No criterion tag at all | `none — axe gave no WCAG tag` |

The severity still comes from axe's `impact`; the WCAG line names the criterion, it does not
change the severity.

## What this does not cover

- **A clean axe run is not WCAG 2.2 AA conformance.** axe checks the part of WCAG a machine can
  decide; the rest needs a person.
- **axe's default run leaves some rules off**
  ([rule list](https://github.com/dequelabs/axe-core/blob/v4.10.2/doc/rule-descriptions.md)):
  `target-size` (2.5.8, the one WCAG 2.2 AA rule axe has), the AAA rules, and experimental and
  deprecated rules. The runner turns `target-size` back on, through `axe.run`'s `rules` option
  ([API](https://github.com/dequelabs/axe-core/blob/v4.10.2/doc/API.md#options-parameter)), so
  2.5.8 is checked. The AAA, experimental and deprecated rules stay off. Their rows stay in the
  table so a finding names its criterion if they are turned on.

## Criteria the vendored axe can tag

| axe tag | Criterion | Title | Level |
|---|---|---|---|
| `wcag111` | 1.1.1 | Non-text Content | A |
| `wcag121` | 1.2.1 | Audio-only and Video-only (Prerecorded) | A |
| `wcag122` | 1.2.2 | Captions (Prerecorded) | A |
| `wcag131` | 1.3.1 | Info and Relationships | A |
| `wcag134` | 1.3.4 | Orientation | AA |
| `wcag135` | 1.3.5 | Identify Input Purpose | AA |
| `wcag141` | 1.4.1 | Use of Color | A |
| `wcag142` | 1.4.2 | Audio Control | A |
| `wcag143` | 1.4.3 | Contrast (Minimum) | AA |
| `wcag144` | 1.4.4 | Resize Text | AA |
| `wcag146` | 1.4.6 | Contrast (Enhanced) | AAA |
| `wcag1412` | 1.4.12 | Text Spacing | AA |
| `wcag211` | 2.1.1 | Keyboard | A |
| `wcag213` | 2.1.3 | Keyboard (No Exception) | AAA |
| `wcag221` | 2.2.1 | Timing Adjustable | A |
| `wcag222` | 2.2.2 | Pause, Stop, Hide | A |
| `wcag224` | 2.2.4 | Interruptions | AAA |
| `wcag241` | 2.4.1 | Bypass Blocks | A |
| `wcag242` | 2.4.2 | Page Titled | A |
| `wcag244` | 2.4.4 | Link Purpose (In Context) | A |
| `wcag249` | 2.4.9 | Link Purpose (Link Only) | AAA |
| `wcag253` | 2.5.3 | Label in Name | A |
| `wcag258` | 2.5.8 | Target Size (Minimum) | AA |
| `wcag311` | 3.1.1 | Language of Page | A |
| `wcag312` | 3.1.2 | Language of Parts | AA |
| `wcag325` | 3.2.5 | Change on Request | AAA |
| `wcag332` | 3.3.2 | Labels or Instructions | A |
| `wcag411` | 4.1.1 | Parsing | removed |
| `wcag412` | 4.1.2 | Name, Role, Value | A |
