import base64
from typing import Dict, List, Optional, Tuple

from app.agents.gemini_client import generate_image_bytes, generate_json


def _sanitize_nodes(raw_nodes: list) -> List[Dict[str, str]]:
    nodes: List[Dict[str, str]] = []
    for item in raw_nodes[:5]:
        if not isinstance(item, dict):
            continue
        label = str(item.get("label", "")).strip()
        if not label:
            continue
        subtitle = str(item.get("subtitle", "")).strip()
        nodes.append({"label": label[:32], "subtitle": subtitle[:48]})
    return nodes


def generate_diagram(
    topic: str,
    context: str,
    file_names: Optional[List[str]] = None,
) -> Tuple[str, Optional[str], Optional[bytes], str, List[Dict[str, str]]]:
    """
    Agent 4 (Visual Map):
    1) Builds a crisp Nano Banana diagram prompt matched to StudyMate's warm organic theme.
    2) Calls Gemini/Nano Banana image generation for a real inline diagram PNG.
    3) Always generates clean structured fallback nodes so the UI never shows a mock placeholder.
    Returns (title, base64_png_or_none, raw_bytes_or_none, mime_type, nodes).
    """
    title = topic.strip() or (f"Visual map — {', '.join(file_names[:2])}" if file_names else "Concept flow map")
    short_ctx = (context or "")[:4000]

    # Step 1: Extract concise 4-step concept flow + diagram prompt
    plan_prompt = (
        "Design a clear, minimalist educational diagram for a university student.\n"
        f"Topic: {title}\n"
        f"Context:\n{short_ctx}\n\n"
        "Return strict JSON with keys:\n"
        '- "title": short diagram title (max 6 words)\n'
        '- "image_prompt": a detailed prompt for an ultra-clean minimalist editorial flat diagram on a warm off-white background (#F4F3EE) using soft charcoal ink (#2C2E2B), muted olive (#50574A), terracotta (#C86A50), and dusty blue (#6B8AA3) accents, crisp labels, zero neon, zero clutter\n'
        '- "nodes": array of exactly 4 objects representing the core concept flow, each with "label" (2-3 words max) and "subtitle" (3-5 words max)'
    )
    nodes: List[Dict[str, str]] = []
    image_prompt = (
        f"Clean minimalist educational concept diagram about {title}. "
        "Warm off-white background #F4F3EE, flat crisp cards with thin #E4E2DA borders, "
        "soft charcoal typography #2C2E2B, muted olive #50574A arrows, terracotta #C86A50 and dusty blue #6B8AA3 small accent dots. "
        "Editorial textbook aesthetic, high legibility, no shadows, no neon."
    )
    try:
        planned = generate_json(plan_prompt, temperature=0.25)
        if planned.get("title"):
            title = str(planned["title"]).strip()
        if planned.get("image_prompt"):
            image_prompt = str(planned["image_prompt"]).strip()
        if isinstance(planned.get("nodes"), list):
            nodes = _sanitize_nodes(planned["nodes"])
    except Exception:
        pass

    if not nodes:
        nodes = [
            {"label": "Core Concept", "subtitle": "Key definitions"},
            {"label": "Structure", "subtitle": "Main components"},
            {"label": "Mechanism", "subtitle": "How it connects"},
            {"label": "Exam Takeaway", "subtitle": "Apply & solve"},
        ]

    # Step 2: Generate real image with Nano Banana / Gemini image model
    img_bytes, mime = generate_image_bytes(image_prompt)
    b64_str: Optional[str] = None
    if img_bytes:
        b64_str = base64.b64encode(img_bytes).decode("ascii")

    return title, b64_str, img_bytes, mime or "image/png", nodes


def generate_study_kit(
    topic: str,
    specialty: str,
    institution: str,
    source_context: str,
) -> Dict:
    """
    Agent 4 (Study Kit):
    Generates real Flashcards, Practice Problems, and MCQs grounded directly
    in the student's uploaded slides and current chat session.
    """
    trimmed = (source_context or "").strip()[:22000]
    system_instruction = (
        "You are Agent 4 (Study Kit Architect) inside StudyMate AI. "
        "Create exam-ready study materials strictly grounded in the student's actual uploaded slides/notes and chat discussion. "
        "Use plain, clear English and clean Unicode math symbols (→, ≤, ≥, ≠, ×, ∑) instead of raw LaTeX. "
        "Return ONLY valid JSON."
    )
    user_prompt = (
        f"Subject/Program: {specialty}\n"
        f"Institution: {institution}\n"
        f"Topic hint: {topic}\n\n"
        f"STUDY MATERIAL & CHAT CONTEXT:\n{trimmed}\n\n"
        "Generate a JSON object with this exact structure:\n"
        "{\n"
        '  "topic": "Short specific topic title from the actual files (max 8 words)",\n'
        '  "flashcards": [ { "question": "...", "answer": "..." } ],  // 5 to 6 concise flashcards\n'
        '  "practice_problems": [ { "prompt": "...", "hint": "...", "solution": "..." } ],  // 3 worked problems\n'
        '  "mcqs": [ { "question": "...", "options": ["A", "B", "C", "D"], "correct_index": 0, "explanation": "..." } ]  // 4 to 5 MCQs\n'
        "}\n"
        "Every question MUST come from the actual study material above (never generic unrelated database normalization unless the material is about databases)."
    )

    data = generate_json(user_prompt, system_instruction=system_instruction, temperature=0.35)

    flashcards = []
    for fc in (data.get("flashcards") or [])[:8]:
        if isinstance(fc, dict) and fc.get("question") and fc.get("answer"):
            flashcards.append({
                "question": str(fc["question"]).strip(),
                "answer": str(fc["answer"]).strip(),
            })

    practice = []
    for pp in (data.get("practice_problems") or [])[:5]:
        if isinstance(pp, dict) and pp.get("prompt") and pp.get("solution"):
            practice.append({
                "prompt": str(pp["prompt"]).strip(),
                "hint": str(pp.get("hint", "Break the problem down step by step.")).strip(),
                "solution": str(pp["solution"]).strip(),
            })

    mcqs = []
    for m in (data.get("mcqs") or [])[:6]:
        opts = m.get("options") if isinstance(m, dict) else None
        if isinstance(m, dict) and m.get("question") and isinstance(opts, list) and len(opts) >= 2:
            idx = int(m.get("correct_index", 0) or 0)
            idx = max(0, min(idx, len(opts) - 1))
            mcqs.append({
                "question": str(m["question"]).strip(),
                "options": [str(o).strip() for o in opts[:4]],
                "correct_index": idx,
                "explanation": str(m.get("explanation", "")).strip(),
            })

    return {
        "topic": str(data.get("topic") or topic or "Session study kit").strip(),
        "flashcards": flashcards,
        "practice_problems": practice,
        "mcqs": mcqs,
    }
