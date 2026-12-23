from typing import Dict, List, Optional, Tuple

from app.agents.gemini_client import generate_text


def run_subject_tutor(
    polished_prompt: str,
    persona_system_prompt: str,
    slide_context: str,
    images: List[Dict],
) -> Tuple[str, bool, Optional[str]]:
    """Agent 3: Answers using the student's real slides, notes & images."""
    system_instruction = (
        f"{persona_system_prompt}\n\n"
        "Output rules:\n"
        "- Write in warm, plain, easy-to-follow English.\n"
        "- Use clean Markdown headings, bullets, and bold key terms.\n"
        "- Use clean Unicode math symbols (→, ≤, ≥, ≠, ×, ∑) instead of raw LaTeX.\n"
        "- Ground your answer directly in the provided slide/document text and attached images.\n"
        "- If you reference a specific slide or page, mention its number."
    )

    context_block = slide_context.strip() if slide_context.strip() else "No text documents attached."
    prompt = (
        f"TUTOR INSTRUCTION:\n{polished_prompt}\n\n"
        f"ATTACHED STUDY MATERIAL:\n{context_block}\n\n"
        "Now provide the complete explanation for the student."
    )

    answer = generate_text(
        prompt=prompt,
        system_instruction=system_instruction,
        images=images,
        temperature=0.45,
    )

    low = (polished_prompt + " " + answer).lower()
    diagram_keywords = ["flow", "pipeline", "diagram", "frame", "architecture", "step", "layer", "normal"]
    wants_diagram = any(k in low for k in diagram_keywords)
    diagram_title = "Concept flow map (Phase 4 Nano Banana preview)" if wants_diagram else None
    return answer, wants_diagram, diagram_title
