#!/usr/bin/env python3
"""The fixture's eval command: scores recorded answers, prints one line per case.

Imports no langgraph and calls no model: the answers in cases.json were recorded from the fake
model (test_agent.py proves they still match it, when langgraph is installed).

Usage: python eval.py [--malformed]

Output, one line per case (docs/quality-programme-design.md § The AI-specific family, design pass):
  pass <case-id> [tag ...]            the recorded answer holds the expected text
  fail <case-id> [tag ...]            it does not
Each line may end with ` tokens=<n>`. Each tag is its own word, so an untagged case
has none. Exit 0 whenever the lines were printed (a failing case is a reading,
not an error).

--malformed prints the same lines with the last one broken (a verdict word that is neither
pass nor fail), to test a reader that must read it as not covered.
"""
import json
import sys
from pathlib import Path


def lines(cases, malformed=False):
    out = []
    for c in cases:
        verdict = "pass" if c["expect"].lower() in c["answer"].lower() else "fail"
        parts = [verdict, c["id"]]
        if c.get("tags"):
            parts.extend(c["tags"])
        parts.append(f"tokens={c['tokens']}")
        out.append(" ".join(parts))
    if malformed:
        out[-1] = out[-1].replace("pass ", "ok ", 1).replace("fail ", "ok ", 1)
    return out


def main(argv):
    if any(a != "--malformed" for a in argv):
        print("usage: eval.py [--malformed]", file=sys.stderr)
        return 2
    cases = json.loads((Path(__file__).parent / "cases.json").read_text(encoding="utf-8"))
    print("\n".join(lines(cases, "--malformed" in argv)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
