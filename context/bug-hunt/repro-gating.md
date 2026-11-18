# Writing and gating repro tests

A repro test asserts the **correct** behaviour, so it fails while the bug is unfixed. That is what
makes it proof. It is also what would turn the build red, so it ships gated off behind one
environment variable, and the fixer removes the gate as each bug is fixed.

The hunter writes the tests and runs each once with the gate on. The session proves them for the
record (`${CLAUDE_PLUGIN_ROOT}/context/bug-hunt/flow.md` § Prove): the hunter's own run is never
what the guard reads.

## The shape of a good repro

```
// BUG-4: <one-paragraph mechanism: what the code does, what input breaks it, what the user sees>
[gated test]
public void <Subject>_<Condition>_<CorrectBehaviour>()
{
    // arrange with the concrete inputs from the finding
    // act
    // assert the CORRECT behaviour, with the reason in the assertion message
}
```

Rules:

- **Name it for the invariant, not the bug.** `Refund_ExceedingSourcePayment_IsRejected`, not
  `TestBug1`. After the fix the name is what the regression test is called forever.
- **Comment the mechanism above the test**, with the BUG id. The id is the join to the remediation
  document.
- **Put the "why" in the assertion message**: "a refund can never exceed the payment it refunds".
  When it fails in six months, the message is the whole explanation.
- **One bug per test.** Two bugs in one test cannot be un-gated independently.
- **Use the cheapest level that proves it.** A pure unit test on the calculator beats a full
  integration test through the API, unless the bug only exists in the wiring: then the
  integration test is the only honest proof.
- **A credential-shaped input is built at run time from parts**, never written as a literal. The
  commit hook that scans for secrets blocks a literal.

## The repro must survive any correct fix, not the one you imagined

A repro is written against broken code, so it is easy to couple it to the shape of the fix you have
in mind. Then a different, equally correct fix lands, the repro still fails, and the fixer stands in
front of a red test that is wrong. The cheap move at that moment is to weaken the test until it
passes, which is the failure the gate exists to prevent. Three of seventeen repros in one hunt had to
be rewritten for this. Assume the fixer is under pressure and make the test impossible to blame.

**Assert the invariant, not an artefact of one implementation.** Three shapes that went wrong:

| Shape | What went wrong | Write instead |
|---|---|---|
| **A count or character proxy** | Asserted `row.count("\|") == 5` to mean "this table row has 4 cells". The correct fix escaped the pipe to `\|`, still a `\|` character. The test failed against a correct fix. | Assert the property itself: count delimiters, parse the row, or compare against the parsed structure. |
| **Asserting the absence of an exception** | Ran the operation and asserted a file was not written. The correct fix raised before the assertion was reached. | Decide whether raising is acceptable. If it is, accept either outcome (`pytest.raises` in one branch, the state check in both). If only one is correct, say so in the message. |
| **Coupling to an input shape** | Built the input in the format the buggy code accepted. The correct fix rejected that format outright. | Build the input the way a fixed system would produce it, or parametrise over both. |

**The check, before you move on:** name one alternative correct fix (a different function, a
different layer, raising instead of returning) and confirm the test would still pass under it. If it
would not, the test is pinned to your guess rather than to the invariant. Widen it now, while you
hold the context, not during the fix when the pressure runs the other way.

This is not a licence for a vague assertion. "Something reasonable happened" proves nothing either.
The target is the narrowest assertion that every correct fix satisfies.

## The gate

One environment variable for the whole hunt, `<PROJECT>_BUGHUNT=1`. The session writes the gate into
one small shared file under the test folder before the hunters start, with a comment that explains
the whole mechanism, so anyone who opens a repro cold understands why it is skipped. Every hunter
imports that file.

The forms below are the ones Sparkle supports (.NET, JS and TS, Python). Each one's skip mechanism is
the framework's own, linked where it is documented.

### xUnit v3 (C#)

```csharp
public static class BugHuntRepro
{
    public static bool Enabled => Environment.GetEnvironmentVariable("PROJ_BUGHUNT") == "1";
}

[Fact(Skip = "BUG-4: midnight DST transition throws (PROJ_BUGHUNT=1 to run)",
    SkipUnless = nameof(BugHuntRepro.Enabled), SkipType = typeof(BugHuntRepro))]
```

`Skip` supplies the reason; `SkipUnless` with `SkipType` points at a public static property that
decides ([xUnit.net v3, what is new](https://xunit.net/docs/getting-started/v3/whats-new)).
Un-gating is deleting all three arguments, which leaves a plain `[Fact]`.

### pytest (Python)

```python
bughunt = pytest.mark.skipif(
    os.getenv("PROJ_BUGHUNT") != "1", reason="bug-hunt repro (PROJ_BUGHUNT=1 to run)")

@bughunt
def test_refund_exceeding_source_payment_is_rejected():  # BUG-1
    ...
```

`skipif` skips the test when its condition is true at collection ([pytest: skip and xfail](https://docs.pytest.org/en/stable/how-to/skipping.html)).
Un-gating is deleting the decorator.

### Vitest and Jest (JS and TS)

```js
const bug = process.env.PROJ_BUGHUNT === '1' ? test : test.skip;

bug('refund exceeding its source payment is rejected', () => { /* BUG-1 */ });
```

`test.skip` is documented by [Jest](https://jestjs.io/docs/api) and [Vitest](https://vitest.dev/api/);
Vitest also has `test.skipIf(condition)`. Un-gating is changing `bug` to `test`.

### Any other framework

Not tested by Sparkle. Gate every repro behind the same one variable with the framework's own skip,
exclude or tag mechanism, and keep the gate in one shared place where the framework allows it. The
gate-off run proves the gate works: the suite is green and the repros are reported as skipped.

## When the honest scope is "some unknown set of inputs breaks this"

A time zone, a numeric boundary, a date arithmetic edge: write the repro as a **property test**
instead of a single case, with the property framework the project already depends on (Hypothesis for
Python, fast-check for JS and TS, FsCheck for .NET). Add no dependency: with none present, write the
case-by-case table of inputs. Generating every time zone against every date in a year proves the
class, not the one instance you found, and it usually turns up boundaries you would not have guessed.

## What the session proves

The hunter runs its test once with the gate on to see it fail for the stated reason. The session then
runs, on one commit that holds every merged test and nothing else:

1. **Gate on**: the gated tests run. Each must fail, and the failure line must show the claimed
   reason. A repro that fails on a fixture error, a missing dependency or a compile error proves
   nothing: the test is fixed until it fails correctly, or its finding becomes code-read.
2. **Gate off**: the normal suite runs and is green, with the repros reported as skipped.

Read the runner's own summary line (`Passed!`, `N failed`) and not only the exit code: a shell
pipeline or some runners return 0 whatever happened. The record the guard reads is the hook's, from
commands run without a pipe.

If a whole category cannot run (no container, no database), say so once in the document and keep
every finding in that category code-read. Do not guess at pass or fail.

## Commands to publish in the remediation document

Give the exact invocation, with the environment variable and any prerequisite, in the syntax of the
shell the project uses. For example:

```bash
PROJ_BUGHUNT=1 pytest -k bughunt
```

```powershell
$env:PROJ_BUGHUNT = "1"
dotnet test tests/Proj.Tests.Api --filter BugHunt
```

## Un-gating (the fixer's step)

Per bug: run the repro with the gate on and watch it fail, apply the fix, watch it pass, **remove the
gate from that test only**, then run the neighbouring suites. The test is now a permanent regression
test and the bug cannot come back silently. The hand-off says so: it is the reason the gating
mechanism exists.
