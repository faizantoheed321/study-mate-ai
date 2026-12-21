"""Subject Tutor agent.

Answers subject questions grounded in the learner's uploaded material.
"""

from __future__ import annotations

from typing import Optional

SUBJECT_TUTOR_INSTRUCTION = """\
You are the Subject Tutor for StudyMate AI.
Explain concepts step by step, using the learner's own material when provided.
Cite the source chunk you relied on. If the material does not contain the
answer, say so explicitly instead of guessing.
"""


def tutor(
    question: str,
    context_chunks: Optional[list[str]] = None,
    persona: Optional[str] = None,
) -> str:
    """Compose a tutoring prompt grounded in retrieved context.

    Phase 1 stub: assembles the prompt only.
    Phase 2 will call Gemini and stream the answer.
    """
    sections = [SUBJECT_TUTOR_INSTRUCTION]
    if persona:
        sections.append(f"Adopt this persona:\n{persona}")
    if context_chunks:
        joined = "\n\n".join(
            f"[chunk {i + 1}]\n{chunk}" for i, chunk in enumerate(context_chunks)
        )
        sections.append(f"Study material:\n{joined}")
    sections.append(f"Learner question:\n{question.strip()}")
    return "\n\n".join(sections)
