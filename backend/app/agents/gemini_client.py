import json
from typing import Dict, List, Optional, Tuple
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
    response_mime_type: Optional[str] = None,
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

    cfg_kwargs = {
        "system_instruction": system_instruction,
        "temperature": temperature,
    }
    if response_mime_type:
        cfg_kwargs["response_mime_type"] = response_mime_type

    config = types.GenerateContentConfig(**cfg_kwargs)
    response = client.models.generate_content(
        model=settings.GEMINI_MODEL,
        contents=contents,
        config=config,
    )
    return (response.text or "").strip()


def generate_json(
    prompt: str,
    system_instruction: Optional[str] = None,
    temperature: float = 0.35,
) -> dict:
    raw = generate_text(
        prompt=prompt,
        system_instruction=system_instruction,
        temperature=temperature,
        response_mime_type="application/json",
    )
    text = raw.strip()
    if text.startswith("```"):
        text = text.strip("`").strip()
        if text.lower().startswith("json"):
            text = text[4:].strip()
    return json.loads(text)


def generate_image_bytes(prompt: str) -> Tuple[Optional[bytes], str]:
    """
    Calls Gemini / Nano Banana image generation model.
    Returns (png_or_jpeg_bytes, mime_type) or (None, '') if unavailable.
    """
    client = get_client()
    try:
        response = client.models.generate_content(
            model=settings.GEMINI_IMAGE_MODEL,
            contents=prompt,
            config=types.GenerateContentConfig(
                response_modalities=["IMAGE"],
            ),
        )
        candidates = getattr(response, "candidates", None) or []
        for cand in candidates:
            content = getattr(cand, "content", None)
            parts = getattr(content, "parts", None) or []
            for part in parts:
                inline = getattr(part, "inline_data", None)
                if inline and getattr(inline, "data", None):
                    mime = getattr(inline, "mime_type", None) or "image/png"
                    return inline.data, mime
    except Exception:
        return None, ""
    return None, ""
