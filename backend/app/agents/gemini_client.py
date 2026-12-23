from typing import Dict, List, Optional
from google import genai
from google.genai import types

from app.config import settings


def get_client() -> genai.Client:
    if not settings.GEMINI_API_KEY:
        raise RuntimeError("GEMINI_API_KEY is missing in backend/.env.")
    return genai.Client(api_key=settings.GEMINI_API_KEY)


def generate_text(
    prompt: str,
    system_instruction: Optional[str] = None,
    images: Optional[List[Dict]] = None,
    temperature: float = 0.4,
) -> str:
    client = get_client()
    contents: List = [prompt]

    if images:
        for img in images:
            contents.append(
                types.Part.from_bytes(
                    data=img["data"],
                    mime_type=img["mime_type"],
                )
            )

    config = types.GenerateContentConfig(
        system_instruction=system_instruction,
        temperature=temperature,
    )

    response = client.models.generate_content(
        model=settings.GEMINI_MODEL,
        contents=contents,
        config=config,
    )
    return (response.text or "").strip()
