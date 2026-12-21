"""Extract plain text from uploaded study material.

Supports PDF (PyMuPDF), PPTX (python-pptx) and images (Pillow — OCR hooks are
wired in Phase 2).
"""

from __future__ import annotations

import io
from pathlib import Path
from typing import Union

SUPPORTED_EXTENSIONS = {".pdf", ".pptx", ".png", ".jpg", ".jpeg", ".webp", ".txt", ".md"}

Source = Union[bytes, str, Path]


def _as_bytes(source: Source) -> bytes:
    if isinstance(source, (bytes, bytearray)):
        return bytes(source)
    return Path(source).read_bytes()


def _extract_pdf(data: bytes) -> str:
    import pymupdf

    pages: list[str] = []
    with pymupdf.open(stream=data, filetype="pdf") as doc:
        for page in doc:
            pages.append(page.get_text())
    return "\n".join(pages)


def _extract_pptx(data: bytes) -> str:
    from pptx import Presentation

    prs = Presentation(io.BytesIO(data))
    slides: list[str] = []
    for index, slide in enumerate(prs.slides, start=1):
        lines = [f"--- slide {index} ---"]
        for shape in slide.shapes:
            if shape.has_text_frame:
                text = shape.text_frame.text.strip()
                if text:
                    lines.append(text)
        slides.append("\n".join(lines))
    return "\n\n".join(slides)


def _extract_image(data: bytes) -> str:
    """Validate the image and return a placeholder.

    Real OCR/vision extraction lands in Phase 2 via the Gemini vision model.
    """
    from PIL import Image

    with Image.open(io.BytesIO(data)) as img:
        width, height = img.size
        fmt = img.format or "unknown"
    return f"[image {fmt} {width}x{height} — text extraction pending Phase 2]"


def extract_text(source: Source, filename: str | None = None) -> str:
    """Extract text from a file path or raw bytes.

    Args:
        source: File path or the raw file bytes.
        filename: Required when `source` is bytes so the type can be inferred.
    """
    suffix = Path(filename).suffix.lower() if filename else ""

    if isinstance(source, (str, Path)):
        path = Path(source)
        suffix = path.suffix.lower()
        if suffix not in SUPPORTED_EXTENSIONS:
            raise ValueError(f"Unsupported file type: {suffix or '(none)'}")
        data = path.read_bytes()
    else:
        if not suffix:
            raise ValueError("filename is required when passing raw bytes")
        if suffix not in SUPPORTED_EXTENSIONS:
            raise ValueError(f"Unsupported file type: {suffix}")
        data = _as_bytes(source)

    if suffix == ".pdf":
        return _extract_pdf(data)
    if suffix == ".pptx":
        return _extract_pptx(data)
    if suffix in {".png", ".jpg", ".jpeg", ".webp"}:
        return _extract_image(data)
    if suffix in {".txt", ".md"}:
        return data.decode("utf-8", errors="replace")

    raise ValueError(f"Unsupported file type: {suffix}")
