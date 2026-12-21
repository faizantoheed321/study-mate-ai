"""Persona Architect agent.

Turns a learner's goals, level and constraints into a reusable study persona
(system prompt) that other agents can adopt.
"""

from __future__ import annotations

PERSONA_ARCHITECT_INSTRUCTION = """\
You are the Persona Architect for StudyMate AI.
Given a learner's goal, current level, available time and preferred style,
produce a compact study persona: role, tone, depth, pacing and guardrails.
Return plain markdown with the headings: Role, Tone, Depth, Pacing, Guardrails.
"""


def build_persona(
    goal: str,
    level: str = "beginner",
    time_per_week: str | None = None,
    style: str | None = None,
) -> str:
    """Build a study persona prompt.

    Phase 1 stub: returns the composed instruction without calling Gemini.
    Phase 2 will send this to the LLM and return the generated persona.
    """
    parts = [
        PERSONA_ARCHITECT_INSTRUCTION,
        f"\nLearner goal: {goal}",
        f"Current level: {level}",
    ]
    if time_per_week:
        parts.append(f"Time available: {time_per_week}")
    if style:
        parts.append(f"Preferred style: {style}")
    return "\n".join(parts)
