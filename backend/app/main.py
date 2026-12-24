from typing import Dict, List

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from app.agents.persona_architect import run_persona_architect
from app.agents.prompt_polisher import run_prompt_polisher
from app.agents.study_kit_agent import generate_diagram, generate_study_kit
from app.agents.subject_tutor import run_subject_tutor
from app.auth import get_current_user
from app.config import settings
from app.schemas import (
    AssignPersonaRequest,
    AssignPersonaResponse,
    ChatRequest,
    ChatResponse,
    DiagramNode,
    DiagramRequest,
    DiagramResponse,
    FlashcardSchema,
    McqSchema,
    PracticeProblemSchema,
    StudyKitRequest,
    StudyKitResponse,
)
from app.services.file_parser import parse_file_bytes
from app.services.rag_service import select_relevant_context
from app.services.storage_service import (
    download_user_file,
    fetch_persona_for_user,
    fetch_session_files,
    fetch_session_messages_text,
    fetch_study_items,
    insert_assistant_message,
    replace_study_items,
    upload_diagram_bytes,
    upsert_persona,
)

app = FastAPI(title="StudyMate AI Multi-Agent API", version="0.4.0")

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
        "version": "0.4.0",
        "model": settings.GEMINI_MODEL,
        "image_model": settings.GEMINI_IMAGE_MODEL,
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
    """Download all student files (any format including legacy .ppt), parse, run Agent 2 -> Agent 3 -> optional Agent 4 diagram."""
    if not body.raw_prompt.strip() and not body.files:
        raise HTTPException(status_code=400, detail="Provide a question or attach at least one file.")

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

    extracted_parts: List[str] = []
    image_parts: List[Dict] = []
    files_used: List[str] = []

    for fref in body.files[:10]:
        raw_bytes = await download_user_file(user["id"], fref.storage_path)
        text, imgs = parse_file_bytes(fref.file_name, fref.mime_type, raw_bytes)
        if text:
            extracted_parts.append(text)
        if imgs:
            image_parts.extend(imgs)
        files_used.append(fref.file_name)

    # Fair per-file context budget so EVERY attached deck gets thorough coverage
    if extracted_parts:
        per_file_budget = max(6000, 32000 // len(extracted_parts))
        trimmed_parts = [
            select_relevant_context(part, body.raw_prompt, max_chars=per_file_budget)
            for part in extracted_parts
        ]
        context_for_tutor = "\n\n".join(trimmed_parts)
    else:
        context_for_tutor = ""

    raw_q = body.raw_prompt.strip() or "Explain every attached file completely in simple English."
    polished = run_prompt_polisher(
        raw_prompt=raw_q,
        specialty=specialty,
        institution=institution,
        file_names=files_used,
    )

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

    # Agent 4: Real inline Nano Banana diagram (with dynamic structured nodes fallback)
    diagram_b64 = None
    diagram_url = None
    diagram_nodes: List[DiagramNode] = []
    if wants_diagram and body.generate_diagram:
        d_title, d_b64, d_bytes, d_mime, d_nodes = generate_diagram(
            topic=diagram_title or raw_q[:60],
            context=answer[:3000],
            file_names=files_used,
        )
        diagram_title = d_title
        diagram_b64 = d_b64
        diagram_nodes = [DiagramNode(**n) for n in d_nodes]
        if d_bytes:
            diagram_url = await upload_diagram_bytes(user["id"], body.session_id, d_bytes, d_mime)

    await insert_assistant_message(
        user_id=user["id"],
        session_id=body.session_id,
        raw_text=answer,
        polished_prompt=polished,
        diagram_title=diagram_title,
        diagram_url=diagram_url,
    )

    return ChatResponse(
        polished_prompt=polished,
        answer=answer,
        files_used=files_used,
        has_diagram_hint=wants_diagram,
        diagram_title=diagram_title,
        diagram_image_base64=diagram_b64,
        diagram_url=diagram_url,
        diagram_nodes=diagram_nodes,
    )


@app.post("/diagrams/generate", response_model=DiagramResponse)
async def create_diagram(
    body: DiagramRequest,
    user: dict = Depends(get_current_user),
):
    """Agent 4: Standalone endpoint to generate a Nano Banana diagram for any topic."""
    d_title, d_b64, d_bytes, d_mime, d_nodes = generate_diagram(
        topic=body.topic,
        context=body.context,
    )
    diagram_url = None
    if d_bytes and body.session_id:
        diagram_url = await upload_diagram_bytes(user["id"], body.session_id, d_bytes, d_mime)
    return DiagramResponse(
        diagram_title=d_title,
        diagram_image_base64=d_b64,
        diagram_url=diagram_url,
        diagram_nodes=[DiagramNode(**n) for n in d_nodes],
    )


@app.post("/study-kit/generate", response_model=StudyKitResponse)
async def create_study_kit(
    body: StudyKitRequest,
    user: dict = Depends(get_current_user),
):
    """Agent 4: Generate real Flashcards, Practice Problems & MCQs from session files/chat and save to study_items."""
    specialty = body.persona_specialty or "General Studies"
    institution = body.persona_institution or "Pakistan"
    if not body.persona_specialty:
        saved = await fetch_persona_for_user(user["id"])
        if saved:
            specialty = saved.get("specialty") or specialty
            institution = saved.get("institution_context") or institution

    source_chunks: List[str] = []

    # Pull either supplied file refs or all files saved on this session in Supabase
    file_refs = body.files
    if not file_refs:
        db_files = await fetch_session_files(user["id"], body.session_id)
        for row in db_files[:10]:
            try:
                raw_bytes = await download_user_file(user["id"], row["storage_path"])
                text, _ = parse_file_bytes(row["file_name"], row.get("mime_type") or "", raw_bytes)
                if text:
                    source_chunks.append(text[:6000])
            except Exception:
                continue
    else:
        for fref in file_refs[:10]:
            try:
                raw_bytes = await download_user_file(user["id"], fref.storage_path)
                text, _ = parse_file_bytes(fref.file_name, fref.mime_type, raw_bytes)
                if text:
                    source_chunks.append(text[:6000])
            except Exception:
                continue

    chat_ctx = body.recent_chat_context.strip()
    if not chat_ctx:
        chat_ctx = await fetch_session_messages_text(user["id"], body.session_id, limit=10)
    if chat_ctx:
        source_chunks.append(f"--- Recent Chat Discussion ---\n{chat_ctx}")

    combined = "\n\n".join(source_chunks).strip()
    if not combined:
        raise HTTPException(
            status_code=400,
            detail="Send a message or attach a file first so Agent 4 can build your study kit.",
        )

    try:
        pack = generate_study_kit(
            topic=body.topic or specialty,
            specialty=specialty,
            institution=institution,
            source_context=combined,
        )
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Study Kit generation error: {exc}") from exc

    saved_ok = await replace_study_items(user["id"], body.session_id, pack)

    return StudyKitResponse(
        session_id=body.session_id,
        topic=pack["topic"],
        flashcards=[FlashcardSchema(**fc) for fc in pack["flashcards"]],
        practice_problems=[PracticeProblemSchema(**pp) for pp in pack["practice_problems"]],
        mcqs=[McqSchema(**m) for m in pack["mcqs"]],
        saved_to_db=saved_ok,
    )


@app.get("/study-kit/{session_id}", response_model=StudyKitResponse)
async def get_study_kit(
    session_id: str,
    user: dict = Depends(get_current_user),
):
    """Fetch saved AI-generated study_items for a session from Supabase."""
    data = await fetch_study_items(user["id"], session_id)
    return StudyKitResponse(
        session_id=session_id,
        topic=data.get("topic") or "",
        flashcards=[FlashcardSchema(**fc) for fc in data.get("flashcards", [])],
        practice_problems=[PracticeProblemSchema(**pp) for pp in data.get("practice_problems", [])],
        mcqs=[McqSchema(**m) for m in data.get("mcqs", [])],
        saved_to_db=True,
    )
