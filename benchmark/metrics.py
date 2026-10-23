#!/usr/bin/env python3
"""Turn a harness.py run into a metrics JSON (ROADMAP.md Phase 14).

Reuses templates/claude_telemetry.py's usage-extraction shape (usage-key
names, main-loop vs. subagent bucketing via `isSidechain`) rather than
reinventing it — duplicated here in miniature, not imported, so this dev
tool doesn't create a path dependency on templates/ (which ships verbatim
into consumer projects and must stay standalone).

Durable principles this preserves from docs/orchestrator-cost-findings.md:
turn count, not prefix size, is the cost driver, so cost/turns are
reported separately (never collapsed into one number) and per-phase, per
subagent-dispatch. Grounding ratio (ROADMAP.md Phase 22) is a documented
stub here, not implemented — it needs Phase 22's machinery first.

Schema note: like harness.py, the `claude -p --output-format json` result
schema and the on-disk transcript location are read defensively and are
NOT confirmed against a live run in this pass (see benchmark/README.md).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Optional

# Claude API usage-field names — same convention as templates/claude_telemetry.py.
USAGE_KEYS = {
    "input": "input_tokens",
    "cache_read": "cache_read_input_tokens",
    "cache_creation": "cache_creation_input_tokens",
    "output": "output_tokens",
}

# Pricing in $ per million tokens, Claude API, checked line by line against
# https://platform.claude.com/docs/en/about-claude/pricing on 2026-10-23.
# Keys are the model ids Claude Code writes to `message.model` in its
# transcripts (confirmed 2026-10-23: `claude-opus-5-5`, `claude-sonnet-5-5`).
#
# Two choices the page leaves open, decided here:
# - `cache_creation` is the 1-hour cache write rate, not the 5-minute one.
#   Every cache write in this repo's local transcripts on 2026-10-23 was
#   `ephemeral_1h_input_tokens` (3,962 writes, none at 5 minutes).
# - Haiku 5.5 uses its rate for prompts up to 100,000 tokens. Over that it
#   costs 5x more ($0.50 / $0.625 / $1.00 / $0.05 / $2.50). This module adds
#   usage up per model before pricing it, so it cannot tell which requests
#   were long; Haiku cost is understated by that much on any long prompt.
#
# An unrecognised model falls back to `_default` (Sonnet 5.5's rates).
RATES_VERIFIED = True
RATES_SOURCE = "https://platform.claude.com/docs/en/about-claude/pricing"
RATES_CHECKED = "2026-10-23"
RATES: dict = {
    "claude-opus-5-5": {"input": 4.00, "cache_read": 0.20, "cache_creation": 8.00, "output": 20.00},
    "claude-sonnet-5-5": {"input": 2.00, "cache_read": 0.10, "cache_creation": 4.00, "output": 10.00},
    "claude-haiku-5-5": {"input": 0.10, "cache_read": 0.01, "cache_creation": 0.20, "output": 0.50},
    "_default": {"input": 2.00, "cache_read": 0.10, "cache_creation": 4.00, "output": 10.00},
}


def _rate_for(model: str) -> dict:
    return RATES.get(model, RATES["_default"])


def empty_bucket() -> dict:
    return {"turns": 0, "input": 0, "cache_read": 0, "cache_creation": 0, "output": 0}


def add_usage(bucket: dict, usage: dict) -> None:
    bucket["turns"] += 1
    for key, api_name in USAGE_KEYS.items():
        v = usage.get(api_name)
        if isinstance(v, (int, float)):
            bucket[key] += int(v)


def bucket_cost(bucket: dict, model: str) -> float:
    rate = _rate_for(model)
    return (
        bucket["input"] / 1_000_000 * rate["input"]
        + bucket["cache_read"] / 1_000_000 * rate["cache_read"]
        + bucket["cache_creation"] / 1_000_000 * rate["cache_creation"]
        + bucket["output"] / 1_000_000 * rate["output"]
    )


def encode_cwd(cwd: Path) -> str:
    """Encode a working directory the way Claude Code names its transcript
    directory under `~/.claude/projects/`.

    Every path separator and the Windows drive colon become `-`. Confirmed
    against a real install on 2026-09-01: `C:\\Users\\marca\\projects\\sparkle`
    is stored as `C--Users-marca-projects-sparkle` (the doubled dash is the
    colon and the following backslash, each mapping to one `-`), and 38 sibling
    directories share that shape.

    This used to be `str(cwd).replace("/", "-")` inlined at the call site,
    which is a NO-OP on Windows — `str(cwd)` is backslash-separated there, so
    the encoded name kept its separators and its drive colon and could not name
    a directory at all. `root / encoded` then collapsed to the original
    absolute path, because joining a drive-rooted string discards the left
    operand. The direct lookup below has therefore never hit on Windows; every
    call fell through to the recursive glob, which found the file anyway. So
    this was a dead fast path and a false docstring rather than a total
    failure — but it is neither confirmable nor correct as it stood.

    Only the separators and the colon are known to map to `-`. If some other
    character is also rewritten, the glob fallback in find_transcript still
    finds the transcript by session id; this is an optimisation with a safety
    net under it, not the only route.
    """
    return str(cwd).replace("\\", "-").replace("/", "-").replace(":", "-")


def find_transcript(session_id: str, cwd: Path, transcript_root: Optional[Path] = None) -> Optional[Path]:
    """Locate the on-disk transcript JSONL for a `claude -p` session.

    Claude Code stores transcripts under `~/.claude/projects/<encoded-cwd>/
    <session_id>.jsonl` — see encode_cwd() for the encoding and how it was
    confirmed. The glob fallback below finds the file by session id alone if
    the direct path misses.
    """
    root = transcript_root or (Path.home() / ".claude" / "projects")
    if not root.exists():
        return None
    direct = root / encode_cwd(cwd) / f"{session_id}.jsonl"
    if direct.exists():
        return direct
    matches = list(root.glob(f"**/{session_id}.jsonl"))
    return matches[0] if matches else None


def find_subagent_transcripts(main_transcript: Path) -> list:
    """The subagent transcripts that belong to a main session transcript.

    Claude Code writes each subagent's turns to its own file,
    `<session_id>/subagents/agent-<id>.jsonl`, next to `<session_id>.jsonl`
    — not inline in the main transcript as `isSidechain` lines. Confirmed on
    the 2026-10-23 baseline run (Claude Code 2.1.309): the main file held no
    `isSidechain: true` line at all, while two subagent files sat beside it.
    Reading only the main file reported every run's subagent cost as 0.
    """
    return sorted((main_transcript.parent / main_transcript.stem / "subagents").glob("*.jsonl"))


def parse_transcript(path: Path) -> list:
    events = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                events.append(json.loads(line))
            except json.JSONDecodeError:
                continue
    return events


def read_harness_log(path: Path) -> list:
    return parse_transcript(path)  # same JSONL-per-line shape


def phase_windows(log_records: list) -> list:
    """Pair phase_start/phase_end records into (phase, start, end) windows."""
    starts: dict = {}
    windows = []
    for rec in log_records:
        if rec.get("event") == "phase_start":
            starts[rec["phase"]] = rec["timestamp"]
        elif rec.get("event") == "phase_end":
            windows.append({
                "phase": rec["phase"],
                "start": starts.get(rec["phase"]),
                "end": rec["timestamp"],
                "status_marker": rec.get("status_marker"),
                "is_error": rec.get("is_error"),
            })
    return windows


def summarize_run(run_dir: Path, label: str, cwd: Path, transcript_root: Optional[Path] = None) -> dict:
    log_path = run_dir / f"{label}.harness.log"
    log_records = read_harness_log(log_path) if log_path.exists() else []
    windows = phase_windows(log_records)

    session_ids = sorted({r["session_id"] for r in log_records if "session_id" in r})
    events: list = []
    for sid in session_ids:
        transcript = find_transcript(sid, cwd, transcript_root)
        if transcript:
            events.extend(parse_transcript(transcript))
            # Every line of a subagent file is subagent work, whatever its
            # own isSidechain field says, so bucket it as such explicitly.
            for sub in find_subagent_transcripts(transcript):
                events.extend({**ev, "isSidechain": True} for ev in parse_transcript(sub))

    main_loop = empty_bucket()
    subagents = empty_bucket()
    by_model: dict = {}
    dispatches: dict = {}
    # One API response arrives as one transcript line PER CONTENT BLOCK, each
    # repeating the response's full `usage` — counted once per response, not
    # once per line, or turns and cost are multiplied by the block count (bug
    # hunt 2026-09-27, BUG-79; same fix as templates/claude_telemetry.py).
    seen_responses: set = set()

    for ev in events:
        msg = ev.get("message", {})
        if not isinstance(msg, dict):
            continue
        content = msg.get("content")
        if isinstance(content, list):
            for item in content:
                if isinstance(item, dict) and item.get("type") == "tool_use" and item.get("name") in ("Task", "Agent"):
                    inp = item.get("input", {})
                    st = inp.get("subagent_type", "(unspecified)") if isinstance(inp, dict) else "(unspecified)"
                    dispatches[st] = dispatches.get(st, 0) + 1
        usage = msg.get("usage")
        if isinstance(usage, dict) and any(k in usage for k in USAGE_KEYS.values()):
            response_id = msg.get("id")
            if response_id:
                key = (response_id, ev.get("requestId"))
                if key in seen_responses:
                    continue
                seen_responses.add(key)
            bucket = subagents if ev.get("isSidechain") else main_loop
            add_usage(bucket, usage)
            model = msg.get("model", "unknown")
            add_usage(by_model.setdefault(model, empty_bucket()), usage)

    total_turns = main_loop["turns"] + subagents["turns"]
    total_cost = sum(bucket_cost(b, model) for model, b in by_model.items())

    return {
        "metrics_schema": 1,
        "label": label,
        "rates_verified": RATES_VERIFIED,
        "phases": windows,
        "main_loop": main_loop,
        "subagents_aggregate": subagents,
        "by_model": by_model,
        "subagent_dispatches": dispatches,
        "totals": {
            "turns": total_turns,
            "sub_agent_dispatch_count": sum(dispatches.values()),
            "cost_usd": round(total_cost, 4),
            "cost_per_turn_usd": round(total_cost / total_turns, 4) if total_turns else None,
        },
        # New capability the roadmap asks for (ROADMAP.md Phase 14, "Turns
        # removed per dispatch"): requires a non-delegated baseline run to
        # diff against, which this single-run summary doesn't have. Left as
        # an explicit gap rather than a fabricated number — compare.py can
        # compute it once two summaries (delegated vs. not) exist.
        "turns_removed_per_dispatch": None,
        # Stub for ROADMAP.md Phase 22 (outcome-based evidence) — not
        # implemented here; that phase's machinery doesn't exist yet.
        "grounding_ratio": None,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-dir", required=True, type=Path)
    parser.add_argument("--label", required=True)
    parser.add_argument("--cwd", required=True, type=Path, help="the SUT dir the session ran in")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--transcript-root", type=Path, default=None)
    args = parser.parse_args()

    if not RATES_VERIFIED:
        print(
            "warning: benchmark/metrics.py RATES are placeholders — cost figures are "
            "not trustworthy until verified (see the module docstring).",
            file=sys.stderr,
        )

    summary = summarize_run(args.run_dir, args.label, args.cwd, args.transcript_root)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"wrote {args.out}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
