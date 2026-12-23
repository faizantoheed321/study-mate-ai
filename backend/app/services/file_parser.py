import io
from typing import Dict, List, Tuple

import fitz  # PyMuPDF
from docx import Document
from pptx import Presentation


def parse_file_bytes(file_name: str, mime_type: str, data: bytes) -> Tuple[str, Dict | None]:
    """
    Returns (extracted_text, optional_image_dict).
    optional_image_dict is {"mime_type": str, "data": bytes} for image files.
    """
    lower = file_name.lower()

    if mime_type.startswith("image/") or lower.endswith((".png", ".jpg", ".jpeg", ".webp")):
        img_mime = mime_type if mime_type.startswith("image/") else "image/jpeg"
        return f"[Image attached: {file_name}]", {"mime_type": img_mime, "data": data}

    if lower.endswith(".pdf") or mime_type == "application/pdf":
        parts: List[str] = []
        with fitz.open(stream=data, filetype="pdf") as doc:
            for idx, page in enumerate(doc, start=1):
                txt = (page.get_text("text") or "").strip()
                if txt:
                    parts.append(f"--- {file_name} (Page {idx}) ---\n{txt}")
        return "\n\n".join(parts), None

    if lower.endswith(".pptx"):
        prs = Presentation(io.BytesIO(data))
        parts = []
        for idx, slide in enumerate(prs.slides, start=1):
            slide_lines: List[str] = []
            for shape in slide.shapes:
                if shape.has_text_frame:
                    t = shape.text_frame.text.strip()
                    if t:
                        slide_lines.append(t)
                if shape.has_table:
                    for row in shape.table.rows:
                        row_txt = " | ".join(c.text.strip() for c in row.cells if c.text.strip())
                        if row_txt:
                            slide_lines.append(row_txt)
            if slide_lines:
                parts.append(f"--- {file_name} (Slide {idx}) ---\n" + "\n".join(slide_lines))
        return "\n\n".join(parts), None

    if lower.endswith(".docx"):
        doc = Document(io.BytesIO(data))
        lines = [p.text.strip() for p in doc.paragraphs if p.text.strip()]
        return f"--- {file_name} ---\n" + "\n".join(lines), None

    if lower.endswith((".txt", ".md")) or mime_type.startswith("text/"):
        text = data.decode("utf-8", errors="ignore").strip()
        return f"--- {file_name} ---\n{text}", None

    return f"[Unsupported binary format skipped: {file_name}]", None
