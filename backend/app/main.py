from typing import Dict, List

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from app.agents.persona_architect import run_persona_architect
from app.agents.prompt_polisher import run_prompt_polisher
from app.agents.subject_tutor import run_subject_tutor
from app.auth import get_current_user
from app.config import settings
from app.schemas import (
    AssignPersonaRequest,
    AssignPersonaResponse,
    ChatRequest,
    ChatResponse,
)
from app.services.file_parser import parse_file_bytes
from app.services.rag_service import select_relevant_context
from app.services.storage_service import (
    download_user_file,
    fetch_persona_for_user,
    insert_assistant_message,
    upsert_persona,
)

app = FastAPI(title="StudyMate AI Multi-Agent API", version="0.3.0")

app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {
        "status": "ok",
        "model": settings.GEMINI_MODEL,
        "gemini_configured": bool(settings.GEMINI_API_KEY),
        "supabase_configured": bool(settings.SUPABASE_URL and settings.SUPABASE_SERVICE_ROLE_KEY),
    }


@app.post("/onboarding/assign-persona", response_model=AssignPersonaResponse)
async def assign_persona(
    body: AssignPersonaRequest,
    user: dict = Depends(get_current_user),
):
    """Agent 1: Generate & store a field-matched tutor persona."""
    persona = run_persona_architect(
        name=body.name,
        education_level=body.education_level,
        institution=body.institution,
        program=body.program,
        interests=body.interests,
    )
    await upsert_persona(user["id"], persona)
    return AssignPersonaResponse(**persona)


@app.post("/chat", response_model=ChatResponse)
async def chat(
    body: ChatRequest,
    user: dict = Depends(get_current_user),
):
    """Download student files, parse slides, run Agent 2 -> Agent 3."""
    if not body.raw_prompt.strip() and not body.files:
        raise HTTPException(status_code=400, detail="Provide a question or attach at least one file.")

    # Resolve persona from DB if not provided in request
    specialty = body.persona_specialty or "General Studies"
    institution = body.persona_institution or "Pakistan"
    system_prompt = body.persona_system_prompt or (
        f"You are a dedicated {specialty} tutor calibrated for {institution}."
    )
    if not body.persona_system_prompt:
        saved = await fetch_persona_for_user(user["id"])
        if saved:
            specialty = saved.get("specialty") or specialty
            institution = saved.get("institution_context") or institution
            system_prompt = saved.get("system_prompt") or system_prompt

    # Download & parse real files from private Supabase Storage
    extracted_parts: List[str] = []
    image_parts: List[Dict] = []
    files_used: List[str] = []

    for fref in body.files[:10]:
        raw_bytes = await download_user_file(user["id"], fref.storage_path)
        text, img = parse_file_bytes(fref.file_name, fref.mime_type, raw_bytes)
        if text:
            extracted_parts.append(text)
        if img:
            image_parts.append(img)
        files_used.append(fref.file_name)

    # Fair per-file budget so a large first deck never crowds out later slides
    if extracted_parts:
        per_file_budget = max(4500, 26000 // len(extracted_parts))
        trimmed_parts = [
            select_relevant_context(part, body.raw_prompt, max_chars=per_file_budget)
            for part in extracted_parts
        ]
        context_for_tutor = "\n\n".join(trimmed_parts)
    else:
        context_for_tutor = "" 

    # Agent 2: Polish student prompt
    raw_q = body.raw_prompt.strip() or "Explain these attached files in detail in simple English."
    polished = run_prompt_polisher(
        raw_prompt=raw_q,
        specialty=specialty,
        institution=institution,
        file_names=files_used,
    )

    # Agent 3: Master Subject Tutor answers grounded in real slides & images
    try:
        answer, wants_diagram, diagram_title = run_subject_tutor(
            polished_prompt=polished,
            persona_system_prompt=system_prompt,
            slide_context=context_for_tutor,
            images=image_parts,
            file_names=files_used,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Gemini tutor error: {exc}",
        ) from exc

    # Save assistant reply directly to Supabase
    await insert_assistant_message(
        user_id=user["id"],
        session_id=body.session_id,
        raw_text=answer,
        polished_prompt=polished,
        diagram_title=diagram_title,
    )

    return ChatResponse(
        polished_prompt=polished,
        answer=answer,
        files_used=files_used,
        has_diagram_hint=wants_diagram,
        diagram_title=diagram_title,
    )
