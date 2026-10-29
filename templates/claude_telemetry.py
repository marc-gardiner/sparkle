#!/usr/bin/env python3
"""
Aggregate token + latency telemetry from a Claude Code session transcript.

Reads the SessionEnd hook JSON from stdin, parses the transcript JSONL (main loop
+ inline subagent sidechain messages), and appends one authoritative per-session
record to .untracked/agent-logs/telemetry.jsonl (gitignored via .untracked/). This is OUT-OF-BAND telemetry:
token counts come from each message's `usage` block (what the harness recorded),
NOT from any model self-report — so it is reliable to trend over time.

Why this exists: wall-clock here is dominated by the COUNT of sequential turns/hops.
This record captures turns, subagent dispatch (hop) counts, the cached/uncached
input + output token split, and per-model usage so a turn-reduction / effort /
output-discipline change can be measured against a real baseline.

It also records `peak_context`: the largest input any single response carried
(uncached + cache read + cache write). The token totals are SUMS across turns,
which is cost; peak_context is how full one context actually got, which is what
Scout's `est_context_tokens` estimates (ROADMAP.md Phase 89, calibration item).

Schema note: the transcript per-message schema is not formally documented. Every
field is read defensively (missing -> 0 / skipped); the script always exits 0 so it
never breaks the hook chain.
"""

import json
import sys
import subprocess
from datetime import datetime, timezone
from pathlib import Path

TELEMETRY_SCHEMA = 2  # 2: peak_context per bucket + peak_context_by_agent

# Claude API usage-field conventions (read defensively — names not formally documented for transcripts)
USAGE_KEYS = {
    "input": "input_tokens",                       # uncached input
    "cache_read": "cache_read_input_tokens",       # cache hit (≈0.1x cost, ~free TTFT)
    "cache_creation": "cache_creation_input_tokens",
    "output": "output_tokens",                     # serial decode — the latency driver
}


def repo_root() -> Path:
    try:
        r = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, check=True,
        )
        return Path(r.stdout.strip())
    except Exception:
        return Path.cwd()


def parse_ts(value):
    if not isinstance(value, str) or not value:
        return None
    try:
        ts = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except Exception:
        return None
    # An offset-less timestamp parses as naive, a "Z" one as aware, and sorting
    # or subtracting a mix of the two raises TypeError (BUG-55, Phase 85).
    # Transcript timestamps are UTC, so read a naive one as UTC.
    if ts.tzinfo is None:
        ts = ts.replace(tzinfo=timezone.utc)
    return ts


def empty_bucket():
    return {"turns": 0, "input": 0, "cache_read": 0, "cache_creation": 0, "output": 0, "peak_context": 0}


def context_of(usage):
    """The input one response carried: uncached + cache read + cache write."""
    total = 0
    for key in ("input", "cache_read", "cache_creation"):
        v = usage.get(USAGE_KEYS[key])
        if isinstance(v, (int, float)):
            total += int(v)
    return total


def add_usage(bucket, usage):
    bucket["turns"] += 1
    for key, api_name in USAGE_KEYS.items():
        v = usage.get(api_name)
        if isinstance(v, (int, float)):
            bucket[key] += int(v)
    bucket["peak_context"] = max(bucket["peak_context"], context_of(usage))


def with_total_input(bucket):
    return {**bucket, "total_input": bucket["input"] + bucket["cache_read"] + bucket["cache_creation"]}


def main():
    try:
        hook = json.load(sys.stdin)
    except Exception:
        sys.exit(0)

    transcript_path = hook.get("transcript_path")
    session_id = hook.get("session_id", "unknown")
    if not transcript_path:
        sys.exit(0)
    transcript_path = Path(transcript_path)
    if not transcript_path.exists():
        sys.exit(0)

    events = []
    try:
        with open(transcript_path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    ev = json.loads(line)
                except Exception:
                    continue
                # Valid JSON that is not an object (null, a number, a list)
                # crashed the aggregation loop's ev.get() (BUG-41, Phase 85).
                if isinstance(ev, dict):
                    events.append(ev)
    except Exception:
        sys.exit(0)

    main_loop = empty_bucket()
    subagents = empty_bucket()
    by_model = {}          # model id -> bucket
    dispatches = {}        # subagent_type -> dispatch (hop) count
    peak_by_agent = {}     # "main" or a sidechain's agentId -> peak_context
    timestamps = []
    unrecognized_usage = 0
    # Claude Code writes ONE assistant API response as several transcript lines
    # — one per content block (thinking, text, each tool_use) — and every one
    # of them repeats the response's full `usage`. Summing per line counted a
    # three-block response three times: turns and every token total inflated
    # by the block count. On a real session transcript, 37 of 43 assistant
    # responses were split this way, with identical usage on every piece (bug
    # hunt 2026-09-27, BUG-79). A response is identified by its message id
    # (plus requestId when present) and counted once.
    seen_responses = set()

    for ev in events:
        msg = ev.get("message", {})
        if not isinstance(msg, dict):
            msg = {}

        ts = parse_ts(ev.get("timestamp"))
        if ts:
            timestamps.append(ts)

        # Hop counts: Task/Agent tool_use blocks in the (main-loop) assistant messages
        content = msg.get("content")
        if isinstance(content, list):
            for item in content:
                if isinstance(item, dict) and item.get("type") == "tool_use" and item.get("name") in ("Task", "Agent"):
                    inp = item.get("input", {})
                    st = inp.get("subagent_type", "(unspecified)") if isinstance(inp, dict) else "(unspecified)"
                    dispatches[st] = dispatches.get(st, 0) + 1

        # Token usage (assistant messages carry `usage`)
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
            # Each subagent runs in its own context, so its peak is its own. The
            # agentId field is read defensively like every other transcript field;
            # without it every sidechain shares one key and the peak is the max.
            if ev.get("isSidechain"):
                agent = ev.get("agentId") or "(sidechain)"
                agent = agent if isinstance(agent, str) else "(sidechain)"
            else:
                agent = "main"
            peak_by_agent[agent] = max(peak_by_agent.get(agent, 0), context_of(usage))
        elif isinstance(usage, dict):
            unrecognized_usage += 1

    wall_seconds = None
    if len(timestamps) >= 2:
        timestamps.sort()
        wall_seconds = (timestamps[-1] - timestamps[0]).total_seconds()

    record = {
        "telemetry_schema": TELEMETRY_SCHEMA,
        "session_id": session_id,
        "generated_at": datetime.now().astimezone().isoformat(),
        # NOTE: wall_seconds spans first->last message timestamp; it INCLUDES tool runs
        # and human-approval idle gaps, so it is NOT pure inference latency. Trend it,
        # but compare token/turn counts for the cleaner signal.
        "wall_seconds_session": wall_seconds,
        "main_loop": with_total_input(main_loop),
        "subagents_aggregate": with_total_input(subagents),
        "by_model": {m: with_total_input(b) for m, b in by_model.items()},
        "subagent_dispatches": dispatches,
        "peak_context_by_agent": peak_by_agent,
        "totals": {
            "turns": main_loop["turns"] + subagents["turns"],
            "output_tokens": main_loop["output"] + subagents["output"],
            "sub_agent_dispatch_count": sum(dispatches.values()),
        },
        "caveats": {
            "wall_clock_includes_idle_and_tools": True,
            "messages_with_unrecognized_usage": unrecognized_usage,
            "sidechain_attribution": (
                "main-loop vs subagent split via isSidechain; per-dispatch token "
                "attribution not resolved (transcript sidechain->dispatch linkage "
                "is undocumented). If subagent messages live in separate files, the "
                "subagents bucket may read 0 while dispatch counts still reflect hops."
            ),
        },
    }

    try:
        base = repo_root() / ".untracked" / "agent-logs" / "telemetry"
        base.mkdir(parents=True, exist_ok=True)
        with open(repo_root() / ".untracked" / "agent-logs" / "telemetry.jsonl", "a", encoding="utf-8") as f:
            f.write(json.dumps(record) + "\n")
        (base / f"{session_id}.json").write_text(json.dumps(record, indent=2), encoding="utf-8")
        t = record["totals"]
        print(
            f"Telemetry: {t['turns']} turns · {t['sub_agent_dispatch_count']} subagent dispatches · "
            f"{t['output_tokens']} output tokens · wall "
            f"{('%.0fs' % wall_seconds) if wall_seconds is not None else 'n/a'} (incl. idle)",
            file=sys.stderr,
        )
    except Exception as e:
        print(f"telemetry write skipped: {e}", file=sys.stderr)

    sys.exit(0)


if __name__ == "__main__":
    main()
