from fastapi import HTTPException, status
import httpx

from app.config import settings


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


async def upsert_persona(user_id: str, persona: dict) -> None:
    """Persist Agent 1's persona into public.ai_personas."""
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return

    url = f"{settings.SUPABASE_URL}/rest/v1/ai_personas?on_conflict=user_id"
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
        "Content-Type": "application/json",
        "Prefer": "resolution=merge-duplicates,return=minimal",
    }
    payload = {"user_id": user_id, **persona}
    async with httpx.AsyncClient(timeout=15.0) as client:
        await client.post(url, headers=headers, json=payload)


async def insert_assistant_message(
    user_id: str,
    session_id: str,
    raw_text: str,
    polished_prompt: str,
    diagram_title: str | None = None,
) -> None:
    """Persist Agent 3's reply into public.chat_messages."""
    if not settings.SUPABASE_URL or not settings.SUPABASE_SERVICE_ROLE_KEY:
        return

    url = f"{settings.SUPABASE_URL}/rest/v1/chat_messages"
    headers = {
        "Authorization": f"Bearer {settings.SUPABASE_SERVICE_ROLE_KEY}",
        "apikey": settings.SUPABASE_SERVICE_ROLE_KEY,
        "Content-Type": "application/json",
        "Prefer": "return=minimal",
    }
    payload = {
        "session_id": session_id,
        "user_id": user_id,
        "sender": "assistant",
        "raw_text": raw_text,
        "polished_prompt": polished_prompt,
        "diagram_title": diagram_title,
    }
    async with httpx.AsyncClient(timeout=15.0) as client:
        await client.post(url, headers=headers, json=payload)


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
