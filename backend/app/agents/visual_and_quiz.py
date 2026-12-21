"""Visual & Quiz agent.

Generates study visuals (diagrams, flashcards) and graded quizzes from a
document.
"""

from __future__ import annotations

from typing import Literal, Optional

VISUAL_INSTRUCTION = """\
You are the Visual Generator for StudyMate AI.
Produce a concise, accurate description of a diagram or mind map that explains
the topic. Describe nodes, edges and grouping so the client can render it.
"""

QUIZ_INSTRUCTION = """\
You are the Quiz Maker for StudyMate AI.
Write questions that test understanding, not recall of trivia.
For each question provide: question, four options, the correct option index,
and a one-sentence explanation.
"""


def build_visual(topic: str, context_chunks: Optional[list[str]] = None) -> str:
    """Compose a visual-generation prompt for a topic."""
    sections = [VISUAL_INSTRUCTION, f"Topic:\n{topic.strip()}"]
    if context_chunks:
        sections.append("Source material:\n" + "\n\n".join(context_chunks))
    return "\n\n".join(sections)


def build_quiz(
    topic: str,
    count: int = 5,
    difficulty: Literal["easy", "medium", "hard"] = "medium",
    context_chunks: Optional[list[str]] = None,
) -> str:
    """Compose a quiz-generation prompt."""
    sections = [
        QUIZ_INSTRUCTION,
        f"Topic:\n{topic.strip()}",
        f"Number of questions: {count}",
        f"Difficulty: {difficulty}",
    ]
    if context_chunks:
        sections.append("Source material:\n" + "\n\n".join(context_chunks))
    return "\n\n".join(sections)
