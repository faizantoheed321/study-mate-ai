from app.agents.gemini_client import generate_text


def run_prompt_polisher(
    raw_prompt: str,
    specialty: str,
    institution: str,
    file_names: list[str],
) -> str:
    """Agent 2: Quietly rewrites simple student English into a crisp tutor prompt."""
    files_line = ", ".join(file_names) if file_names else "no attached files"
    system_instruction = (
        "You are Agent 2 (Prompt Polisher) inside StudyMate AI. "
        "Rewrite the student's casual question into one crisp, specific, high-signal academic instruction "
        "for a subject-matter tutor. Keep it under 90 words, plain text only, no bullet lists, no preamble."
    )
    user_msg = (
        f"Subject/Program: {specialty}\n"
        f"Institution: {institution}\n"
        f"Attached files: {files_line}\n"
        f"Student's original question: {raw_prompt}\n\n"
        "Rewrite this so the tutor explains clearly in simple English with concrete examples, key definitions, "
        "and exam-ready takeaways grounded in the attached files."
    )
    try:
        polished = generate_text(user_msg, system_instruction=system_instruction, temperature=0.2)
        return polished if polished else raw_prompt
    except Exception:
        return (
            f"As a {specialty} tutor for {institution}, carefully review ({files_line}) and answer: "
            f'"{raw_prompt}". Explain step-by-step in simple English with concrete examples and exam takeaways.'
        )
