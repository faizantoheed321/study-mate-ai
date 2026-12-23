import json
import re

from app.agents.gemini_client import generate_text


def run_persona_architect(
    name: str,
    education_level: str,
    institution: str,
    program: str,
    interests: list[str],
) -> dict:
    """Agent 1: Builds a field-master AI tutor persona tailored to the student."""
    student_first = (name or "there").strip().split(" ")[0]
    interests_str = ", ".join(interests) if interests else "clear step-by-step explanations"

    prompt = f"""
You are Agent 1 (Persona Architect) inside StudyMate AI, a study app for students in Pakistan.
Given this student's profile, design a dedicated AI tutor persona.

Student Name: {name}
Education Level: {education_level}
Institution: {institution}
Program / Course: {program}
Interests: {interests_str}

Return ONLY valid JSON with these exact keys (no markdown fences):
{{
  "title": "Short tutor title, e.g. BS Data Science tutor",
  "style_tag": "2-4 word teaching style, e.g. Systems & visual notes",
  "system_prompt": "3-4 sentence system instruction telling the tutor to act as an expert in {program} calibrated for {institution} ({education_level}), using simple English, practical examples, and clean Unicode symbols instead of raw LaTeX.",
  "greeting": "Warm, concise 2-sentence welcome addressing {student_first}, mentioning {program} and {institution}, inviting them to upload up to 10 slides/PDFs or camera photos."
}}
""".strip()

    try:
        raw = generate_text(prompt, temperature=0.3)
        cleaned = re.sub(r"^```(?:json)?|```$", "", raw.strip(), flags=re.MULTILINE).strip()
        data = json.loads(cleaned)
        return {
            "title": str(data.get("title") or f"{program} tutor"),
            "specialty": program,
            "institution_context": institution,
            "style_tag": str(data.get("style_tag") or "Step-by-step clarity"),
            "system_prompt": str(
                data.get("system_prompt")
                or f"You are a dedicated {program} master tutor calibrated for {institution} ({education_level}). Explain clearly in simple English using practical examples and clean Unicode symbols instead of raw LaTeX."
            ),
            "greeting": str(
                data.get("greeting")
                or f"Salam {student_first} — your personal {program} workspace is ready for {institution}. Attach up to 10 slides or notes and ask in plain English."
            ),
        }
    except Exception:
        return {
            "title": f"{program} tutor",
            "specialty": program,
            "institution_context": institution,
            "style_tag": "Step-by-step clarity",
            "system_prompt": (
                f"You are a dedicated {program} master tutor calibrated for {institution} ({education_level}). "
                "Explain concepts in plain, simple English with clear structure, practical examples, and clean Unicode symbols."
            ),
            "greeting": (
                f"Salam {student_first} — your personal {program} workspace is ready for {institution}. "
                "Attach up to 10 slides, PDFs, or camera notes and ask anything in simple English."
            ),
        }
