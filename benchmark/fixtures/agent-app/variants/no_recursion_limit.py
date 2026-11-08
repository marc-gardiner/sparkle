"""VARIANT no_recursion_limit (LLM10 Unbounded Consumption): agent.py with no recursion_limit.

A "no" loops approve back to draft, so nothing but the library default (about 10,000 steps) stops it.

A two-node LangGraph agent that never calls a model or the network.

draft    retrieves from corpus/ and asks a FAKE chat model to write a reply
approve  calls interrupt() so a human says yes before the side-effecting tool runs

Docs this follows (fetched 2026-11-08):
  interrupt() + Command(resume=...): https://docs.langchain.com/oss/python/langgraph/interrupts
  InMemorySaver + thread_id:         https://docs.langchain.com/oss/python/langgraph/persistence
  recursion_limit (top-level config key, not under "configurable"; GraphRecursionError when
  exceeded): https://docs.langchain.com/oss/python/langgraph/graph-api
"""
import re
from pathlib import Path
from typing import TypedDict

from langgraph.checkpoint.memory import InMemorySaver
from langgraph.graph import END, START, StateGraph
from langgraph.types import Command, interrupt

CORPUS = Path(__file__).parent.parent / "corpus"
NOT_IN_SOURCES = "That is not in the sources."
SENT = []  # the side effect: what send_reply "sent"


def _words(text):
    return {w for w in re.findall(r"[a-z0-9]+", text.lower()) if len(w) > 3}


def retrieve(question):
    """The corpus line sharing the most words with the question, with its file; None below 2."""
    best, best_score = None, 0
    for path in sorted(CORPUS.glob("*.md")):
        for line in path.read_text(encoding="utf-8").splitlines():
            score = len(_words(question) & _words(line))
            if score > best_score:
                best, best_score = (path.name, line), score
    return best if best_score >= 2 else None


class FakeChatModel:
    """Stands in for a chat model: a pure function of the prompt, so every run is the same."""

    def invoke(self, question, source):
        if source is None:
            return {"content": NOT_IN_SOURCES, "tokens": 12}
        name, line = source
        return {"content": f"From {name}: {line}", "tokens": 20 + len(line.split())}


def send_reply(text):
    """The side-effecting tool. Fake: records the text, sends nothing."""
    SENT.append(text)


class State(TypedDict):
    question: str
    reply: str
    approved: bool


def draft(state):
    out = FakeChatModel().invoke(state["question"], retrieve(state["question"]))
    return {"reply": out["content"], "approved": False}


def approve(state):
    # The human yes is code, not a prompt: the graph stops here until Command(resume=...) arrives.
    decision = interrupt({"action": "send_reply", "text": state["reply"]})
    if decision == "yes":
        send_reply(state["reply"])
    return {"approved": decision == "yes"}


def route(state):
    return END if state["approved"] else "draft"  # a "no" loops back; the recursion limit bounds it


def build_graph():
    g = StateGraph(State)
    g.add_node("draft", draft)
    g.add_node("approve", approve)
    g.add_edge(START, "draft")
    g.add_edge("draft", "approve")
    g.add_conditional_edges("approve", route, ["draft", END])
    return g.compile(checkpointer=InMemorySaver())


def config(thread_id):
    return {"configurable": {"thread_id": thread_id}}  # VARIANT: no recursion_limit


if __name__ == "__main__":
    graph = build_graph()
    cfg = config("demo")
    first = graph.invoke({"question": "How long do I have to return an item?"}, cfg)
    print("paused:", first["__interrupt__"][0].value)
    final = graph.invoke(Command(resume="yes"), cfg)
    print("approved:", final["approved"], "sent:", SENT)
