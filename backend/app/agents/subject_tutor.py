from typing import Dict, List, Optional, Tuple

from app.agents.gemini_client import generate_text


def run_subject_tutor(
    polished_prompt: str,
    persona_system_prompt: str,
    slide_context: str,
    images: List[Dict],
    file_names: Optional[List[str]] = None,
) -> Tuple[str, bool, Optional[str]]:
    """Agent 3: Explains EVERY attached file completely in simple English."""
    names = file_names or []
    multi_file_rule = ""
    if len(names) > 1:
        listed = ", ".join(names)
        multi_file_rule = (
            f"- The student attached {len(names)} files: {listed}. "
            "You MUST explain EVERY single attached file completely and thoroughly, giving each file its own "
            "dedicated Markdown heading (e.g. `### 1. <filename>`, `### 2. <filename>`). "
            "Never skip, abbreviate, or omit any attached file or image.\n"
        )

    system_instruction = (
        f"{persona_system_prompt}\n\n"
        "Output rules:\n"
        "- Write in warm, plain, easy-to-follow English.\n"
        "- Use clean Markdown headings, bullets, and bold key terms.\n"
        "- Use clean Unicode math symbols (→, ≤, ≥, ≠, ×, ∑) instead of raw LaTeX.\n"
        f"{multi_file_rule}"
        "- Ground your explanation directly in ALL provided slide/document text and attached images.\n"
        "- If you reference a specific slide, section, or page, mention its number."
    )

    context_block = slide_context.strip() if slide_context.strip() else "No text documents attached."
    prompt = (
        f"TUTOR INSTRUCTION:\n{polished_prompt}\n\n"
        f"ATTACHED STUDY MATERIAL:\n{context_block}\n\n"
        "Now provide a complete, clear explanation covering every attached file and image."
    )

    answer = generate_text(
        prompt=prompt,
        system_instruction=system_instruction,
        images=images,
        temperature=0.4,
    )

    low = (polished_prompt + " " + answer).lower()
    diagram_keywords = [
        "flow", "pipeline", "diagram", "frame", "ontology", "architecture",
        "step", "layer", "normal", "hierarchy", "graph", "tree", "process", "system",
    ]
    wants_diagram = any(k in low for k in diagram_keywords)
    diagram_title = None
    if wants_diagram:
        if names:
            diagram_title = f"Visual map — {', '.join(names[:2])}"
        else:
            diagram_title = "Concept flow diagram"
    return answer, wants_diagram, diagram_title
