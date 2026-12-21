"""Prompt Polisher agent.

Rewrites a rough study request into a precise, well-scoped prompt.
"""

from __future__ import annotations

PROMPT_POLISHER_INSTRUCTION = """\
You are the Prompt Polisher for StudyMate AI.
Rewrite the user's rough request into a clear, specific prompt:
state the task, the audience, the desired output format and success criteria.
Preserve the user's intent. Do not add unrelated requirements.
Return only the polished prompt.
"""


def polish_prompt(raw_prompt: str, audience: str = "a university student") -> str:
    """Polish a raw prompt.

    Phase 1 stub: wraps the request with the polisher instruction.
    Phase 2 will call Gemini and return the rewritten prompt.
    """
    return (
        f"{PROMPT_POLISHER_INSTRUCTION}\n"
        f"Audience: {audience}\n\n"
        f"Raw request:\n{raw_prompt.strip()}"
    )
