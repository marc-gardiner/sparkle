# C4 Term Extraction Reference

Loaded by `c4-code-agent` during its Extract Terms step. Defines per-language
extraction patterns, the controlled stoplist, and the normalization rules used
to produce the `## Terms` section in each `c4-code-*.md`.

## Categories

Five categories, controlled vocabulary:

| Category | What | Source signals |
|---|---|---|
| `entity` | Nouns: things, objects, domain concepts | Class declarations, ORM models, type aliases, DTO/value-object classes, interface/struct declarations |
| `action` | Verbs: operations, activities, workflows | Function/method names, RPC operations, CQRS command class names |
| `qualifier` | Adjectives: states, properties, modifiers | Enum values, status string literals, boolean flag names |
| `role` | Actors, personas, permissions | Role strings in role checks, permission constants, decorator args, product Key Persona names |
| `event` | Domain events | Event-bus emit names (already captured by its Event-emission detection), signal names, webhook names, outbox event_type literals |

## Stoplist

Stoplist is layered. Apply layer 1 (word-level) FIRST, then strip framework prefixes per language conventions, then re-apply word-level AND layer 2 (pattern-level). When any rule rejects a term, record it (term + reason + frequency + a representative component) so the aggregator can surface it in `## Stoplist Applied`.

### Layer 1 — Word-level (standalone) stopwords

Standalone occurrences of these terms are skipped (compounds keep the meaningful prefix — `OrderManager` is kept; `Manager` alone is dropped):

`manager`, `service`, `handler`, `controller`, `repository`, `factory`, `builder`, `util`, `utility`, `helper`, `wrapper`, `provider`, `processor`, `runner`, `worker` (standalone), `client` (when in code context referring to HTTP client; NOT for domain `Customer` candidates), `dao`, `dto` (standalone)

Language built-ins (always skip): `int`, `str`, `string`, `list`, `dict`, `bool`, `boolean`, `float`, `double`, `void`, `null`, `none`, `nil`, `true`, `false`, `BaseModel`, `Model`, `Schema`, `Object`, `Array`, `Map`, `Set`

Function-name built-ins (always skip): `__init__`, `__new__`, `__del__`, `__str__`, `__repr__`, `init`, `setUp`, `tearDown`, `dispose`, `cleanup`, `getInstance`, `valueOf`, `toString`, `equals`, `hashCode`, `main`

Single-letter or pure stop-word terms: `a`, `the`, `of`, `to`, `from`, `for`, `by`, `in`, `at`, `on`

Markdown / parsing artifacts (never admitted as terms, whatever the source): `---`, `...`, `(none)`, `n/a`, `tbd`, empty / whitespace-only cells. These usually come from table separator rows or placeholder bodies being mis-parsed — the parser rejects them before any other rule fires.

### Layer 2 — Pattern stoplist (regex on the raw surface form)

The patterns below catch framework scaffolding, IDE-generated code, and pure technical-shape compounds that masquerade as domain terms. Apply AFTER stripping language-specific prefixes (e.g., Delphi `T`, Hungarian `m_`/`p`). When the pattern matches the trailing or leading segment, drop the term; do NOT keep the "meaningful prefix" of a UI scaffolding compound, because the prefix itself is almost always also scaffolding (`DispButtonPanelForm` → no usable domain morpheme).

| Name | Pattern (case-insensitive on segments) | Rejects | Examples |
|---|---|---|---|
| `ui-shell` | Trailing segment in `{Form, Frame, Panel, Dialog, Window, Control, Container, Page, Screen, View, Widget, Component}` AND ANY other segment is also UI-shaped (`Btn`, `Click`, `Edit`, `Memo`, `Grid`, `Combo`, `List`, `Box`, `Bar`, `Tab`, `Menu`, `Toolbar`, `Pane`) | UI shells with no domain morpheme | `CallQueuePanelForm`, `DispButtonPanelForm`, `TVoteSignForm`, `MCIListForm`, `TGISPlotForm` |
| `ui-primitive` | Whole identifier matches `^(Form|Panel|Dialog|Frame|Page|Tab|Menu|Toolbar)$` standalone | Bare UI primitives | `Form`, `Page` |
| `lifecycle-callback` | Identifier matches `(Form|Page|Window|Dialog)(Create|Show|Close|Hide|Resize|Activate|Deactivate|Destroy|Paint)$` | Framework lifecycle callbacks | `FormCreate`, `FormShow`, `FormClose`, `PageActivate` |
| `event-handler` | Identifier ends in `(Click|Change|KeyDown|KeyUp|KeyPress|MouseDown|MouseUp|MouseMove|Enter|Exit|GotFocus|LostFocus|DblClick)` AND has a UI-component segment OR a trailing digit (Delphi/VB IDE auto-naming) | IDE-generated event handlers | `ClearButtonClick`, `UploadButtonClick`, `RefreshButtonClick`, `Button1Click`, `Edit3Change` |
| `utility-compound` | Trailing segment in `{Blob, Path, List, Set, Type, Info, Data, Bytes, Stream, Buffer, String, Number, Index, Item, Record, Entry, Row, Cell, Node, Element, Field, Param, Arg, Result, Output, Input}` AND the leading segment is itself generic technical (`Image`, `File`, `Data`, `Byte`, `Char`, `Object`, `Item`, `Generic`, `Default`, `Temp`, `Tmp`, `Raw`) | Pure utility-type compounds with no domain anchor | `ImageBlob`, `ImagePath`, `ImageList`, `ImageSet`, `DataBuffer`, `FileStream` |
| `legacy-table-name` | Identifier is pure ALL-CAPS of length ≥ 5 AND not in the **Acronym Allowlist** below | Cryptic legacy DB table/column identifiers | `CUSTSPELL`, `SYSNARR`, `DLDESCR`, `PERSACCHIST`, `REDNMXCODE`, `SCHDSHIFTNAME` |
| `short-abbreviation` | Identifier is pure ALL-CAPS of length 2–4 AND not in the **Acronym Allowlist** AND frequency in directory < 3 | Short cryptic abbreviations (PERS, SEC, DLSETUP-style fragments) | `PERS`, `SEC`, `FDID` |
| `ide-control-name` | Whole identifier matches `^[A-Z]\d{1,3}$` or contains a numeric suffix indicating IDE auto-naming (`Button1`, `Edit3`, `Memo12`) | IDE auto-named UI controls | `Button1`, `Edit3`, `Panel12` |
| `stacked-generic` | Identifier consists of only segments in Layer 1 word stoplist (e.g., `ServiceManager`, `HandlerFactory`) | Stacked generic terms | `ServiceManager`, `HandlerFactory`, `ProviderHelper` |
| `unanchored-ui-shell` | Trailing segment in `{Form, Panel, Dialog}` AND no segment is in the Acronym Allowlist AND no segment matches a known domain term passed from `profile.md` | UI shells whose prefix isn't anchored to anything | `DispAPIForm`, `TUpdateForm`, `TRepSetForm` |

**Acronym Allowlist** (treat as meaningful, NOT noise — extend per project via `term-exclusions`):

Domain acronyms commonly seen across emergency-response / financial / healthcare / logistics projects: `EMS`, `NFIRS`, `NEMSIS`, `NERIS`, `GIS`, `CAD`, `MCI`, `FRDS`, `SCBA`, `HAZMAT`, `API`, `CRM`, `ERP`, `EHR`, `PHI`, `PII`, `PCI`, `KPI`, `SLA`, `MFA`, `OTP`, `JWT`, `IAM`, `ETL`, `OLAP`, `OLTP`. Projects MAY extend this list via a USER-MANAGED block in the c4-glossary; the aggregator carries that list across runs.

### Layer 3 — Strip-and-retry conventions

Some languages use a fixed prefix/suffix convention. Strip it, then re-run Layer 1 + Layer 2 on the stripped identifier. If the stripped form still survives, that is the term that gets recorded (preserving `raw` as the original form for traceability):

- **Delphi/Pascal `T` type prefix**: `T<PascalCase>` where the next char is uppercase → strip `T`. `TCustomer` → `Customer`. Then if `Customer` survives Layer 2, record `Customer` as `normalized` (raw stays `TCustomer`). If the stripped form matches `ui-shell` or `unanchored-ui-shell`, reject.
- **Hungarian notation**: leading `m_`, `p`, `lp`, `b`, `dw`, `sz` followed by PascalCase → strip. Apply cautiously; only strip when the next char is uppercase.
- **Interface I-prefix** (C#, Java): `I<PascalCase>` followed by uppercase → strip `I`.

### Layer 4 — Frequency / co-occurrence floor

A term qualifies for the system-wide glossary only when at least ONE of the following holds:

1. Total cross-component frequency ≥ 2 (recurs somewhere in the system), OR
2. Appears in `profile.md § Personas` OR (when the orchestrator passes one) the project-level domain-vocabulary list, OR
3. Cross-file co-occurrence within the directory ≥ 3 (a recurring concept inside one bounded context counts as recurrence), OR
4. The term is explicitly listed in a USER-MANAGED `term-includes` block (per-glossary override — see the aggregator spec).

Singleton terms that fail every rule above are still recorded in the c4-code doc's `## Terms` section (raw observations preserve full evidence), but the aggregator demotes them to the glossary's **Local Implementation Identifiers** appendix rather than the main canonical tables.

## Normalization rules

For each detected term:

1. **`raw`** — surface form as it appears in source (preserve case)
2. **`normalized`** — lowercase + separator stripping:
   - `Customer` / `customer` / `CUSTOMER` → `customer`
   - `user_account` / `userAccount` / `UserAccount` → `useraccount`
3. **`singular`** — strip trailing `s` to make singular, EXCEPT:
   - Ends in `ss` (`address`, `class`) — keep as is
   - Ends in `ies` (`entities`) — replace with `y` (`entity`)
   - Ends in `ches`, `shes`, `xes`, `zes` (`taxes`, `boxes`) — strip `es`
   - Irregulars: `oxen`→`ox`, `mice`→`mouse`, `children`→`child`, `people`→`person`, `geese`→`goose`, `feet`→`foot`, `teeth`→`tooth`, `men`→`man`, `women`→`woman`
   - Pluralia tantum (`news`, `series`, `species`) — keep as is
4. **`stems`** — split compounds at case boundaries (camelCase, PascalCase) and underscores, then apply naive Porter-style stemming per segment:
   - Strip suffixes: `ing`, `ed`, `er`, `est`, `ion`, `tion`, `ation`, `ity`, `ness`, `ment`, `ly`, `ous`
   - Strip plurals per `singular` rules above
   - Examples:
     - `cancelSubscription` → segments [`cancel`, `subscription`] → stems [`cancel`, `subscript`]
     - `UserAccountManager` → segments [`User`, `Account`, `Manager`] → stems [`user`, `account`] (`Manager` is a stopword)

## Per-language extraction patterns

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

### Python

**Entities:**
- `class X:` / `class X(Base):` / `class X(BaseModel):` / `class X(Model):` — capture `X`
- `@dataclass class X:` — capture `X`
- `X = TypedDict("X", ...)` / `class X(TypedDict):` — capture `X`
- `Y: TypeAlias = ...` — capture `Y`

**Actions:**
- `def function_name(...)` and `async def function_name(...)` — capture name
- `@app.get("/path")` / `@app.post("/path")` / `@router.<verb>("/path")` (FastAPI) — capture endpoint name (last path segment or function name)
- CQRS commands: classes whose name ends with `Command` (e.g., `class CancelSubscriptionCommand`)

**Qualifiers:**
- Enum members: `class X(Enum): A = "a"` — capture `A` (member name) and `"a"` (string value) as separate terms
- Status string literals: assignment-RHS string when LHS is `status` / `state` / `*_state` / `*_status`
- Boolean attributes: `is_*`, `has_*`, `can_*`, `should_*`, `was_*`

**Roles:**
- String literal first-arg of `@require_role(...)`, `@requires_role(...)`, `@require_permission(...)`, `@requires_permission(...)`, `@has_perm(...)`, `@needs_role(...)`
- Constants matching `^[A-Z_]+(?:_ROLE|_PERMISSION|_SCOPE)$`

**Events:**
- Already captured by Event-emission detection — reuse those observations
- Additional: classes ending in `Event`, `DomainEvent`, `IntegrationEvent`

### TypeScript / JavaScript

**Entities:**
- `class X { ... }` / `class X extends Y { ... }` — capture `X`
- `interface X { ... }` / `type X = { ... }` — capture `X`
- TypeORM `@Entity() class X` — already captured by the Extract Entities step; cross-reference

**Actions:**
- `function name(...)` / `const name = (...) => {...}` / `name(...): ReturnType` (method declarations)
- Express: `app.<verb>("/path", handlerName)` — capture handler name
- gRPC `.proto`: `rpc MethodName(...)` — capture method name
- GraphQL: resolver field names in `Query` / `Mutation` types

**Qualifiers:**
- `enum X { A = "a", B = "b" }` — capture members + values
- Status literals (same heuristic as Python)
- Boolean field names matching `^(is|has|can|should|was)[A-Z]`

**Roles:**
- String args to `@Roles("...")`, `@RequirePermission("...")`, `hasRole("...")`, `requirePermission("...")`
- Constants matching the same regex as Python

**Events:**
- Reuse the Event-emission detection captures
- Class names ending in `Event`

**Vue single-file components (`.vue`, Vue 3):** read the `<script setup>` block with the rules above, plus:
- `defineEmits(['change', 'delete'])`, or the typed `defineEmits<{ change: [id: number] }>()` — capture each emitted name as an `event` ([docs](https://vuejs.org/api/sfc-script-setup.html))
- Pinia `defineStore('cart', ...)` — the first argument is the store's unique id: capture it as an `entity`; the functions under `actions` (or returned from a setup store) as `action`s ([docs](https://pinia.vuejs.org/core-concepts/))

### C# (.NET)

**Entities:**
- `class X` / `record X` / `record struct X` / `struct X` / `interface IX` (strip the `I` per Layer 3) — capture `X` ([records](https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/builtin-types/record))
- EF Core entities — already captured by the Extract Entities step; cross-reference

**Actions:**
- Method declarations — capture the name. Strip a trailing `Async` first: by .NET convention it marks an awaitable method, not a different action (`CancelOrderAsync` → `CancelOrder`; [TAP naming](https://learn.microsoft.com/en-us/dotnet/standard/asynchronous-programming-patterns/task-based-asynchronous-pattern-tap))
- ASP.NET Core minimal APIs: `app.MapGet("/path", HandlerName)` (also `MapPost`, `MapPut`, `MapDelete`) — capture the handler name, or the endpoint name given by `.WithName("...")` ([docs](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/minimal-apis))
- Controllers: action methods marked `[HttpGet]`, `[HttpPost("...")]` and the like — capture the method name ([docs](https://learn.microsoft.com/en-us/aspnet/core/mvc/controllers/routing))
- CQRS: classes or records whose name ends with `Command` or `Query`

**Qualifiers:**
- `enum X { A, B }` — capture the members
- Boolean properties matching `^(Is|Has|Can|Should|Was)[A-Z]`
- Status literals (same heuristic as Python)

**Roles:**
- `[Authorize(Roles = "Admin, SuperUser")]` — capture each comma-separated role
- `[Authorize(Policy = "RequireAdminRole")]` — capture the policy name; `policy.RequireRole("Admin")` and `User.IsInRole("Admin")` — capture the role string ([docs](https://learn.microsoft.com/en-us/aspnet/core/security/authorization/roles))
- Constants matching the same regex as Python

**Events:**
- Reuse the Event-emission detection captures
- Class or record names ending in `Event`, `DomainEvent`, `IntegrationEvent`

### Go

**Entities:**
- `type X struct { ... }` — capture `X`
- `type X interface { ... }` — capture `X`

**Actions:**
- `func (r Receiver) Name(...)` and `func Name(...)` — capture `Name`
- gRPC `.proto` methods (same as TS)

**Qualifiers:**
- Constant groups: `const (StatusPending Status = "pending"; ...)` — capture both `StatusPending` (identifier) and `"pending"` (value)
- Boolean fields: same regex

**Roles:**
- String args to permission middleware (project-specific patterns — heuristic only)

**Events:**
- Reuse the Event-emission detection captures

### Ruby

**Entities:**
- `class X < ApplicationRecord` / `class X < ActiveRecord::Base` — capture `X`
- `class X` — capture `X` (when not in stoplist)

**Actions:**
- `def method_name` and `def self.method_name` — capture
- Rails route names

**Qualifiers:**
- AASM/Workflow state declarations: `state :pending` — capture `pending`
- Boolean methods ending in `?`: `active?`, `paid?` (strip trailing `?`)

**Roles:**
- `cancan` / `pundit` ability names

**Events:**
- `ActiveSupport::Notifications.instrument("event_name")` — capture `event_name`

### Java / Kotlin

**Entities:**
- `class X` / `data class X` / `@Entity class X` — capture
- `interface X` — capture

**Actions:**
- Method declarations — capture

**Qualifiers:**
- Enum constants
- Boolean methods/properties (`is...`, `has...`)

**Roles:**
- `@PreAuthorize("hasRole('ADMIN')")` — capture `ADMIN`
- `@Secured("ROLE_ADMIN")` — capture role string

**Events:**
- Class names ending in `Event`, `DomainEvent`

### Rust

**Entities:**
- `struct X { ... }` / `enum X { ... }` / `trait X { ... }` — capture

**Actions:**
- `fn name(...)` — capture
- `impl X { fn method(...) }` — capture method

**Qualifiers:**
- Enum variants

**Roles:**
- Project-specific (axum middleware, actix guard patterns)

**Events:**
- Convention: types ending in `Event`

### Delphi / Object Pascal

**Note on idioms**: Delphi codebases follow strict naming conventions that produce massive false-positive volumes if treated as raw terms:
- All classes start with `T` (`TCustomer`, `TForm1`). Strip the `T` prefix per Layer 3 before evaluating.
- UI shells inherit from `TForm`, `TFrame`, `TDataModule`, `TPanel`, `TGroupBox`. These are NOT domain entities — they are window/widget definitions.
- IDE auto-generates event handler names from component name + event (`Button1Click`, `Edit3Change`). These are NOT domain actions.
- Legacy persistence (Paradox, dBASE, BDE, ADO) commonly uses ALL-CAPS short table/column identifiers. Those are physical-schema artifacts, not ubiquitous language.

**Entities:**
- `T<Name> = class(<Ancestor>)` — capture `<Name>` (post strip of `T`) ONLY when `<Ancestor>` is NOT one of: `TForm`, `TFrame`, `TDataModule`, `TPanel`, `TGroupBox`, `TPageControl`, `TTabSheet`, `TScrollBox`, `TControl`, `TWinControl`, `TGraphicControl`, `TCustomControl`, `TCustomForm`, `TThread`, `TComponent` (when used as a UI host).
- `T<Name> = class(<Ancestor>)` where `<Ancestor>` IS a UI base → drop (UI shell, not a domain entity).
- `record` types: `T<Name> = record ... end` → capture (post `T` strip).
- Type aliases: `T<Name> = type <BaseType>` → capture (post `T` strip).

**Actions:**
- `procedure T<Class>.<Name>(...)` / `function T<Class>.<Name>(...): <Type>` — capture `<Name>` ONLY when the name does NOT match the Layer 2 patterns `lifecycle-callback` or `event-handler` (lifecycle callbacks, event handlers).
- Standalone `procedure <Name>(...)` / `function <Name>(...)` at unit level — capture.

**Qualifiers:**
- Enum types: `T<Name> = (<Val1>, <Val2>, ...)` — capture each enum value AND `<Name>` (post strip).
- Set-of-enum types: same as enums.
- Constants with status-like naming.

**Roles:**
- Project-specific (rare in Delphi — usually role checks are ad-hoc string comparisons against a user-table column).

**Events:**
- Delphi `event` handler declarations on classes (`property OnClick: TNotifyEvent`) — drop (these are property-of-component, not domain events).
- Application-level message dispatch (project-specific) — heuristic only.

**Always-skip patterns for Delphi**:
- Anything matching `^T[A-Z][A-Za-z0-9]*(Form|Frame|Panel|Dialog|Window|Control)$` after `T` strip leaves a UI shell — drop.
- Anything matching `^T?[A-Z][A-Za-z0-9]*(Form|Page|Window|Dialog)(Create|Show|Close|Activate|Deactivate|Destroy)$` — lifecycle hook, drop.
- Anything matching `^(Button|Edit|Memo|Combo|List|Grid|Check|Radio|Tab|Page|Panel|Image|Label|Speed|Bit|Tool)\w*\d*(Click|Change|Enter|Exit|KeyDown|KeyUp|KeyPress|MouseDown|MouseUp|MouseMove|DblClick)$` — IDE-generated handler, drop.
- ALL-CAPS identifiers per the Layer 2 patterns `legacy-table-name` and `short-abbreviation`.

## Cross-reference: profile.md § Personas

When extracting `role` category terms, cross-check against `.sparkle/profile.md § Personas` if the profile has that section. For each persona slug, mark matching role strings with `is_canonical_persona=true`. This privileges product vocabulary in canonical selection at the aggregator level.

The orchestrator passes a list of persona slugs to the agent — the agent does NOT read profile.md directly (locality rule).

## Capture caps

- Cap evidence file:line links at 5 per term per directory (always record full frequency count separately).
- Cap total terms emitted per directory at 200 (rare in practice; safety bound).
- Skip terms with frequency 1 if they appear in a generic-named test/util file (filename matches `(test_|_test\.|util|helper)`) AND have no co-occurrence with non-generic files.

## Recording stoplist hits

When a term is rejected by Layer 1 / Layer 2 / Layer 3, the c4-code agent SHOULD record a brief audit entry as part of its return summary so the aggregator can populate the system-wide `## Stoplist Applied` section. The c4-code agent does NOT add the audit to the c4-code-*.md file itself (those docs remain stable across runs); instead, include in the agent's status return:

```
Stoplist hits: ui-shell=8, event-handler=14, legacy-table-name=6, Delphi-TForm-descendant=12, Layer1-standalone=3
```

The aggregator combines per-component counts. Surface the totals in `## Stoplist Applied` so operators can audit and refine the patterns (or add to the Acronym Allowlist) as needed.

## Output

Emit the `## Terms` section per the structure in `templates/c4-code-template.md`. Per category subsection (entities, actions, qualifiers, roles, events) — render only categories with at least one observation.

Preserve the USER-MANAGED `term-exclusions` block verbatim across rewrites. If the prior c4-code-*.md doc exists, read its current block contents and re-emit unchanged. If writing fresh, emit with body `(none)`.
