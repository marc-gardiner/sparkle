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

Subagent turns are not in the session's transcript. Claude Code writes each subagent
to its own `<session_id>/subagents/agent-<id>.jsonl` beside `<session_id>.jsonl`
(https://code.claude.com/docs/en/sub-agents), so both are read; reading the session
file alone counted every subagent token as 0 (benchmark/metrics.py found the same).

`--usage <slug>` is the close-out's mode (ROADMAP.md Phase 97): it sums the sessions
that worked on one task and prints the close-out's usage lines. See usage_main().

Schema note: the transcript per-message schema is not formally documented. Every
field is read defensively (missing -> 0 / skipped); the script always exits 0 so it
never breaks the hook chain.
"""

import json
import os
import re
import sys
import subprocess
from datetime import datetime, timezone
from pathlib import Path

TELEMETRY_SCHEMA = 3  # 3: subagent transcripts read; 2: peak_context per bucket + peak_context_by_agent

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


def read_events(path):
    """A transcript file's events, as dicts. Raises OSError when it cannot be read."""
    events = []
    with open(path, encoding="utf-8") as f:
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
    return events


def transcript_files(main_transcript):
    """A session's transcript and its subagents' transcripts, which sit in
    `<session_id>/subagents/` beside it (the same lookup as benchmark/metrics.py)."""
    main_transcript = Path(main_transcript)
    return [main_transcript] + sorted(
        (main_transcript.parent / main_transcript.stem / "subagents").glob("*.jsonl"))


def aggregate(events):
    """Sum usage over events. A response is counted once, by message id, even when
    it appears in several files (a forked session copies its history)."""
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

    return {
        "main_loop": main_loop,
        "subagents": subagents,
        "by_model": by_model,
        "dispatches": dispatches,
        "peak_by_agent": peak_by_agent,
        "wall_seconds": wall_seconds,
        "unrecognized_usage": unrecognized_usage,
    }


def hook_main():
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

    files = transcript_files(transcript_path)
    events = []
    for i, path in enumerate(files):
        try:
            events.extend(read_events(path))
        except Exception:
            if i == 0:
                sys.exit(0)

    a = aggregate(events)
    main_loop, subagents, by_model = a["main_loop"], a["subagents"], a["by_model"]
    dispatches, peak_by_agent = a["dispatches"], a["peak_by_agent"]
    wall_seconds, unrecognized_usage = a["wall_seconds"], a["unrecognized_usage"]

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
        "transcript_files": len(files),
        "totals": {
            "turns": main_loop["turns"] + subagents["turns"],
            "output_tokens": main_loop["output"] + subagents["output"],
            "sub_agent_dispatch_count": sum(dispatches.values()),
        },
        "caveats": {
            "wall_clock_includes_idle_and_tools": True,
            "messages_with_unrecognized_usage": unrecognized_usage,
            "sidechain_attribution": (
                "main-loop vs subagent split via isSidechain, over the session file "
                "and its subagents/agent-*.jsonl files; per-dispatch token "
                "attribution is benchmark/metrics.py's job, not this record's."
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


# --- --usage <slug>: the close-out's usage lines (ROADMAP.md Phase 97) ---------------
#
# Which sessions worked on a task comes from the dispatch log hooks/dispatch-record.sh
# keeps (its fourth field), plus the session running this, which Claude Code names in
# CLAUDE_CODE_SESSION_ID (https://code.claude.com/docs/en/env-vars). Each session's
# tokens are read from its transcript, not from a record written at SessionEnd: the
# session that ships is still running, and the records are opt-in.

SESSION_ID = re.compile(r"[A-Za-z0-9_-]+")


def task_sessions(log_path, slug):
    """Session ids the dispatch log has for <slug>, in log order. Lines written before
    the session column have three fields and name no session."""
    ids = []
    try:
        with open(log_path, encoding="utf-8") as f:
            for line in f:
                fields = line.rstrip("\r\n").split("\t")
                if len(fields) >= 4 and fields[2] == slug and SESSION_ID.fullmatch(fields[3]):
                    if fields[3] not in ids:
                        ids.append(fields[3])
    except (OSError, ValueError):
        pass
    return ids


def session_transcripts(session_id):
    """`<config dir>/projects/<project>/<id>.jsonl` and its subagent files, in every
    project directory: a session started in a worktree has a project directory of its
    own (https://code.claude.com/docs/en/sessions#where-transcripts-are-stored). The
    config dir is CLAUDE_CONFIG_DIR, else ~/.claude."""
    config = Path(os.environ.get("CLAUDE_CONFIG_DIR") or Path.home() / ".claude")
    files = []
    for main_transcript in sorted((config / "projects").glob(f"*/{session_id}.jsonl")):
        files.extend(transcript_files(main_transcript))
    return files


def bucket_total(b):
    return b["input"] + b["cache_read"] + b["cache_creation"] + b["output"]


def usage_lines(slug, log_path, est, measured):
    current = os.environ.get("CLAUDE_CODE_SESSION_ID", "")
    if not SESSION_ID.fullmatch(current):
        current = ""
    ids = task_sessions(log_path, slug) if log_path else []
    if current and current not in ids:
        ids.append(current)

    events, found, missing = [], [], []
    for sid in ids:
        files = session_transcripts(sid)
        (found if files else missing).append(sid)
        for path in files:
            try:
                events.extend(read_events(path))
            except Exception:
                pass

    a = aggregate(events)
    parts = (a["main_loop"], a["subagents"])
    turns = sum(b["turns"] for b in parts)
    peak = max(a["peak_by_agent"].values(), default=0)

    if turns == 0:
        lines = ["- Models: unknown", "- Tokens used: unknown", "- Peak context: unknown"]
    else:
        models = sorted((m for m, b in a["by_model"].items() if bucket_total(b) > 0),
                        key=lambda m: (-bucket_total(a["by_model"][m]), m))
        split = ", ".join(f"{name} {sum(b[key] for b in parts)}" for name, key in (
            ("uncached input", "input"), ("cache read", "cache_read"),
            ("cache write", "cache_creation"), ("output", "output")))
        lines = [
            "- Models: " + (", ".join(models) or "unknown"),
            f"- Tokens used: {sum(bucket_total(b) for b in parts)} ({split})",
            f"- Peak context: {peak}",
        ]
    if est.isdigit():
        ratio = f" (peak context {peak / int(est):.2f}x the estimate)" if turns and int(est) else ""
        lines.append(f"- Scout estimate: {est}{ratio}")
    else:
        lines.append("- Scout estimate: -")
    lines.append(f"- Scout measured: {measured if measured.isdigit() else '-'}")
    lines.append(
        f"- Tokens source: sessions {', '.join(found) or 'none'}"
        f" (this session: {current or 'not identified'}); not found: {', '.join(missing) or 'none'}."
        " Counts the sessions in this clone that dispatched an agent for this task, plus this"
        " session up to now. Another clone's sessions are not counted, and a session that"
        " also worked on another task counts in full here."
    )
    return lines


def usage_main(argv):
    """`--usage <slug> [--dispatch-log <file>] [--est <n>] [--measured <n>]`: print the
    close-out's usage lines. Always exits 0. scripts/closeout-usage.sh supplies the log
    path and Scout's numbers."""
    opts = {"--usage": "", "--dispatch-log": "", "--est": "", "--measured": ""}
    i = 0
    while i < len(argv):
        if argv[i] in opts and i + 1 < len(argv):
            opts[argv[i]] = argv[i + 1]
            i += 2
        else:
            i += 1
    for line in usage_lines(opts["--usage"], opts["--dispatch-log"], opts["--est"], opts["--measured"]):
        print(line)
    sys.exit(0)


def main():
    if "--usage" in sys.argv[1:]:
        usage_main(sys.argv[1:])
    hook_main()


if __name__ == "__main__":
    main()
