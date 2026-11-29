"""Lecture 03: tools for the agent.

Function docstrings and type hints here become the "tool descriptions" presented to the model.
Rewriting descriptions changes whether the model uses a tool and which arguments it supplies.
"""

import json
import random
from functools import cache
from pathlib import Path

from app.config import api_error_message

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
MAX_RESULTS = 3


@cache
def load_glossary() -> list[dict]:
    with open(DATA_DIR / "glossary.json", encoding="utf-8") as f:
        return json.load(f)["terms"]


def _normalize(text: str) -> str:
    return text.casefold().replace(" ", "").replace("　", "")


def _names(entry: dict) -> list[str]:
    return [_normalize(entry["term"]), _normalize(entry["id"])] + [
        _normalize(a) for a in entry["aliases"]
    ]


def search_glossary(query: str) -> str:
    """Search the course glossary and return definitions and the sessions that cover the terms.

    Use before answering about AI engineering terms or words specific to this course (AIE2026).
    Put only one term to look up in query (for example, "LoRA").
    """
    q = _normalize(query)
    if not q:
        return "The search query is empty. Specify one term to look up."
    glossary = load_glossary()

    exact = [e for e in glossary if q in _names(e)]
    # Exclude short names so aliases such as "r" do not match everything
    partial = [
        e for e in glossary
        if e not in exact and any(q in n or (len(n) >= 3 and n in q) for n in _names(e))
    ]
    in_definition = [
        e for e in glossary
        if e not in exact and e not in partial and q in _normalize(e["definition"])
    ]
    hits = (exact + partial + in_definition)[:MAX_RESULTS]

    if not hits:
        return f"The term '{query}' was not found in the glossary."
    return json.dumps(
        [
            {
                "term": e["term"],
                "lecture": e["lecture"],
                "definition": e["definition"],
                "related": e["related"],
            }
            for e in hits
        ],
        ensure_ascii=False,
    )


def get_lecture_summary(lecture: int) -> str:
    """Return key points from the specified session (an integer starting at 1).

    Use when asked about session content or relationships, such as "What will we learn in Lecture 03?".
    """
    path = DATA_DIR / "lectures" / f"{lecture:02d}.md"
    if not path.exists():
        available = sorted(p.stem for p in (DATA_DIR / "lectures").glob("*.md"))
        return f"Key points for Lecture {lecture:02d} are not available yet. Available sessions: {', '.join(available)}"
    return path.read_text(encoding="utf-8")

# Lecture 03 exercise (my tool), published on the MCP server in Lecture 06.
COURSE_LECTURES = range(1, 14)  # The course has 13 lectures (Lecture 01, "Curriculum structure")


class QuizRequestError(ValueError):
    """The requested lecture cannot be used for a quiz. The message says which argument to fix and how."""


def quiz_lectures() -> list[int]:
    """Lectures that have glossary terms, so a quiz can be made for them."""
    return sorted({e["lecture"] for e in load_glossary()})


def pick_quiz(lecture: int) -> dict:
    """Pick one glossary term of the lecture, or raise QuizRequestError with a clear fix."""
    choices = ", ".join(str(n) for n in quiz_lectures())
    if lecture not in COURSE_LECTURES:
        raise QuizRequestError(
            f"lecture={lecture} is out of range: the course has Lectures {COURSE_LECTURES[0]} to {COURSE_LECTURES[-1]}. "
            f"Quizzes exist for Lectures {choices}. Do not guess another number; ask the learner which of these to use."
        )
    terms = [e for e in load_glossary() if e["lecture"] == lecture]
    if not terms:
        raise QuizRequestError(
            f"lecture={lecture} is a course lecture, but the glossary has no terms for it yet, so no quiz can be made. "
            f"Quizzes exist for Lectures {choices}. Ask the learner which of these to use."
        )
    entry = random.choice(terms)
    return {"question": f"What does {entry['term']} mean?", "answer": entry["definition"], "lecture": entry["lecture"]}


def make_quiz(lecture: int) -> str:
    """Create one review question from the glossary terms of the specified lecture.

    lecture: the lecture number, an integer from 1 to 13 (for example, 2 for "Lecture 02").
    Use when the learner asks for a review question or quiz about a lecture,
    such as "Give me one review question from Lecture 02". Pose the returned question to the learner
    and keep the answer hidden until the learner has tried to answer.
    """
    try:
        return json.dumps(pick_quiz(lecture), ensure_ascii=False)
    except QuizRequestError as e:
        return str(e)


def search_materials(query: str) -> str:
    """Search the main materials for Lectures 01–03 and return relevant page text, titles, and page numbers.

    Use query to specify what you want to look up.
    """
    from google.genai.errors import APIError
    import sqlite3
    from app.retrieval import search

    try:
        return json.dumps({"results": search(query)}, ensure_ascii=False)
    except (ValueError, FileNotFoundError, sqlite3.Error) as e:
        return json.dumps({"error": str(e), "results": []}, ensure_ascii=False)
    except APIError as e:
        return json.dumps({"error": api_error_message(e.code), "results": []}, ensure_ascii=False)


def browse_tree(node_id: str | None = None) -> str:
    """Return the table of contents and the first sentence of each page. Specify a page ID to get its full text.

    Omit node_id on the first call. Then follow the table of contents using the returned IDs.
    """
    from app.retrieval import browse_tree as browse

    try:
        return json.dumps(browse(node_id), ensure_ascii=False)
    except (ValueError, OSError) as e:
        return json.dumps({"error": str(e)}, ensure_ascii=False)


def search_graph(query: str) -> str:
    """Search the materials, then follow adjacent pages and shared terms to return related page text and citation metadata.

    Use query to specify what you want to look up.
    """
    import sqlite3
    from google.genai.errors import APIError
    from app.retrieval import search_graph as search

    try:
        return json.dumps(search(query), ensure_ascii=False)
    except (ValueError, OSError, sqlite3.Error) as e:
        return json.dumps({"error": str(e)}, ensure_ascii=False)
    except APIError as e:
        return json.dumps({"error": api_error_message(e.code)}, ensure_ascii=False)
