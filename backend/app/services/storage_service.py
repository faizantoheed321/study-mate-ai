from typing import Dict, List, Optional
import uuid

from fastapi import HTTPException, status
import httpx

from app.config import settings


def _service_headers(prefer: str = "return=minimal") -> dict:
    return {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
        "Content-Type": "application/json",
        "Prefer": prefer,
    }


async def download_user_file(user_id: str, storage_path: str) -> bytes:
    """Download a file from private Supabase Storage after checking user prefix."""
    clean_path = storage_path.lstrip("/")
    if not clean_path.startswith(f"{user_id}/"):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=f"Forbidden file path: {storage_path}",
        )

    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="SUPABASE_SERVICE_ROLE_KEY is missing in backend/.env.",
        )

    url = f"{settings.SUPABASE_URL}/storage/v1/object/{settings.STORAGE_BUCKET}/{clean_path}"
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
    }

    async with httpx.AsyncClient(timeout=30.0) as client:
        resp = await client.get(url, headers=headers)

    if resp.status_code != 200:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Could not download {clean_path} from storage ({resp.status_code}).",
        )
    return resp.content


async def upload_diagram_bytes(
    user_id: str,
    session_id: str,
    image_bytes: bytes,
    mime_type: str = "image/png",
) -> Optional[str]:
    """Uploads a generated Nano Banana diagram to private Storage and returns its path."""
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY or not image_bytes:
        return None
    ext = "png" if "png" in mime_type else "jpg"
    object_path = f"{user_id}/diagrams/{session_id}/{uuid.uuid4().hex}.{ext}"
    url = f"{settings.SUPABASE_URL}/storage/v1/object/{settings.STORAGE_BUCKET}/{object_path}"
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
        "Content-Type": mime_type,
        "x-upsert": "true",
    }
    try:
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(url, headers=headers, content=image_bytes)
        if resp.status_code in (200, 201):
            return object_path
    except Exception:
        return None
    return None


async def upsert_persona(user_id: str, persona: dict) -> None:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return
    url = f"{settings.SUPABASE_URL}/rest/v1/ai_personas?on_conflict=user_id"
    payload = {"user_id": user_id, **persona}
    async with httpx.AsyncClient(timeout=15.0) as client:
        await client.post(url, headers=_service_headers("resolution=merge-duplicates,return=minimal"), json=payload)


async def insert_assistant_message(
    user_id: str,
    session_id: str,
    raw_text: str,
    polished_prompt: str,
    diagram_title: str | None = None,
    diagram_url: str | None = None,
) -> None:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return
    url = f"{settings.SUPABASE_URL}/rest/v1/chat_messages"
    payload = {
        "session_id": session_id,
        "user_id": user_id,
        "sender": "assistant",
        "raw_text": raw_text,
        "polished_prompt": polished_prompt,
        "diagram_title": diagram_title,
        "diagram_url": diagram_url,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        await client.post(url, headers=_service_headers(), json=payload)


async def fetch_persona_for_user(user_id: str) -> dict | None:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return None
    url = f"{settings.SUPABASE_URL}/rest/v1/ai_personas?user_id=eq.{user_id}&limit=1"
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(url, headers=headers)
    if resp.status_code == 200:
        rows = resp.json()
        return rows[0] if rows else None
    return None


async def fetch_session_files(user_id: str, session_id: str) -> List[dict]:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return []
    url = (
        f"{settings.SUPABASE_URL}/rest/v1/study_files"
        f"?user_id=eq.{user_id}&session_id=eq.{session_id}&order=created_at.asc"
    )
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(url, headers=headers)
    if resp.status_code == 200:
        return resp.json()
    return []


async def fetch_session_messages_text(user_id: str, session_id: str, limit: int = 12) -> str:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return ""
    url = (
        f"{settings.SUPABASE_URL}/rest/v1/chat_messages"
        f"?user_id=eq.{user_id}&session_id=eq.{session_id}&order=created_at.desc&limit={limit}"
    )
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(url, headers=headers)
    if resp.status_code != 200:
        return ""
    rows = list(reversed(resp.json()))
    lines = []
    for r in rows:
        sender = "Student" if r.get("sender") == "user" else "Tutor"
        txt = (r.get("raw_text") or "").strip()
        if txt:
            lines.append(f"{sender}: {txt[:2000]}")
    return "\n\n".join(lines)


async def replace_study_items(user_id: str, session_id: str, pack: Dict) -> bool:
    """Saves Agent 4's generated Flashcards, Practice Problems, and MCQs into public.study_items."""
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return False

    topic = str(pack.get("topic") or "").strip()
    rows: List[dict] = []
    for fc in pack.get("flashcards", []):
        rows.append({
            "session_id": session_id,
            "user_id": user_id,
            "kind": "flashcard",
            "topic": topic,
            "payload": fc,
        })
    for pp in pack.get("practice_problems", []):
        rows.append({
            "session_id": session_id,
            "user_id": user_id,
            "kind": "practice",
            "topic": topic,
            "payload": pp,
        })
    for m in pack.get("mcqs", []):
        rows.append({
            "session_id": session_id,
            "user_id": user_id,
            "kind": "mcq",
            "topic": topic,
            "payload": m,
        })

    if not rows:
        return False

    headers = _service_headers()
    async with httpx.AsyncClient(timeout=20.0) as client:
        # Clear prior generated items for this session so regenerating stays clean
        del_url = (
            f"{settings.SUPABASE_URL}/rest/v1/study_items"
            f"?user_id=eq.{user_id}&session_id=eq.{session_id}"
        )
        await client.delete(del_url, headers=headers)
        ins_url = f"{settings.SUPABASE_URL}/rest/v1/study_items"
        resp = await client.post(ins_url, headers=headers, json=rows)
        return resp.status_code in (200, 201, 204)


async def fetch_study_items(user_id: str, session_id: str) -> Dict:
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return {"topic": "", "flashcards": [], "practice_problems": [], "mcqs": []}
    url = (
        f"{settings.SUPABASE_URL}/rest/v1/study_items"
        f"?user_id=eq.{user_id}&session_id=eq.{session_id}&order=created_at.asc"
    )
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(url, headers=headers)
    if resp.status_code != 200:
        return {"topic": "", "flashcards": [], "practice_problems": [], "mcqs": []}

    rows = resp.json()
    topic = ""
    flashcards: List[dict] = []
    practice_problems: List[dict] = []
    mcqs: List[dict] = []

    for r in rows:
        if not topic and r.get("topic"):
            topic = str(r["topic"])
        kind = r.get("kind")
        payload = r.get("payload") or {}
        if kind == "flashcard":
            flashcards.append(payload)
        elif kind == "practice":
            practice_problems.append(payload)
        elif kind == "mcq":
            mcqs.append(payload)

    return {
        "topic": topic,
        "flashcards": flashcards,
        "practice_problems": practice_problems,
        "mcqs": mcqs,
    }
