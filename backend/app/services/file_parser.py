import csv
import html
from html.parser import HTMLParser
import io
import json
import os
import re
import shutil
import struct
import subprocess
import tempfile
from typing import Dict, List, Optional, Tuple

import fitz  # PyMuPDF
from docx import Document
from pptx import Presentation

try:
    import openpyxl
except ImportError:
    openpyxl = None

try:
    import olefile
except ImportError:
    olefile = None


IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".tif", ".tiff", ".heic")
TEXT_CODE_EXTS = (
    ".txt", ".md", ".rst", ".log", ".ini", ".cfg", ".conf", ".yaml", ".yml",
    ".toml", ".tex", ".bib", ".srt", ".vtt", ".sql", ".py", ".js", ".ts",
    ".tsx", ".jsx", ".dart", ".java", ".c", ".cpp", ".h", ".hpp", ".cs",
    ".go", ".rs", ".php", ".rb", ".swift", ".kt", ".r", ".m", ".sh", ".bat",
    ".ps1", ".css", ".scss", ".env",
)


class _HTMLTextExtractor(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self._skip = False
        self.parts: List[str] = []

    def handle_starttag(self, tag: str, attrs) -> None:
        if tag.lower() in ("script", "style", "noscript"):
            self._skip = True

    def handle_endtag(self, tag: str) -> None:
        if tag.lower() in ("script", "style", "noscript"):
            self._skip = False
        if tag.lower() in ("p", "div", "br", "li", "tr", "h1", "h2", "h3", "h4"):
            self.parts.append("\n")

    def handle_data(self, data: str) -> None:
        if not self._skip:
            txt = data.strip()
            if txt:
                self.parts.append(txt + " ")


def _convert_with_libreoffice(data: bytes, src_ext: str, target_ext: str) -> Optional[bytes]:
    """Convert legacy Office files (.ppt/.doc/.xls) via LibreOffice if available."""
    soffice = shutil.which("soffice") or shutil.which("libreoffice")
    if not soffice:
        return None
    try:
        with tempfile.TemporaryDirectory() as tmp:
            src_path = os.path.join(tmp, f"input{src_ext}")
            with open(src_path, "wb") as f:
                f.write(data)
            res = subprocess.run(
                [soffice, "--headless", "--convert-to", target_ext.lstrip("."), "--outdir", tmp, src_path],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=30,
                check=False,
            )
            if res.returncode != 0:
                return None
            out_path = os.path.join(tmp, f"input{target_ext}")
            if os.path.exists(out_path):
                with open(out_path, "rb") as f:
                    return f.read()
    except Exception:
        return None
    return None


def _extract_pptx_bytes(file_name: str, data: bytes) -> str:
    prs = Presentation(io.BytesIO(data))
    parts: List[str] = []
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
        if slide.has_notes_slide and slide.notes_slide.notes_text_frame:
            notes = slide.notes_slide.notes_text_frame.text.strip()
            if notes:
                slide_lines.append(f"[Speaker Notes] {notes}")
        if slide_lines:
            parts.append(f"--- {file_name} (Slide {idx}) ---\n" + "\n".join(slide_lines))
    return "\n\n".join(parts)


def _walk_ppt_records(buf: bytes, start: int, end: int, out: List[str], depth: int = 0) -> None:
    """Recursively walk PowerPoint 97-2003 binary records to extract text atoms."""
    if depth > 12:
        return
    pos = start
    buf_len = min(end, len(buf))
    while pos + 8 <= buf_len:
        rec_ver_inst, rec_type, rec_len = struct.unpack_from("<HHI", buf, pos)
        pos += 8
        rec_end = pos + rec_len
        if rec_end > buf_len:
            break
        rec_ver = rec_ver_inst & 0x0F

        if rec_ver == 0x0F:
            # Container record — recurse inside
            _walk_ppt_records(buf, pos, rec_end, out, depth + 1)
        elif rec_type == 0x0FA0:  # TextCharsAtom (UTF-16LE)
            txt = buf[pos:rec_end].decode("utf-16-le", errors="ignore")
            txt = txt.replace("\r", "\n").replace("\x0b", "\n").strip()
            if txt:
                out.append(txt)
        elif rec_type == 0x0FA8:  # TextBytesAtom (Latin-1 / ASCII)
            txt = buf[pos:rec_end].decode("latin-1", errors="ignore")
            txt = txt.replace("\r", "\n").replace("\x0b", "\n").strip()
            if txt:
                out.append(txt)
        elif rec_type == 0x0FBA:  # CString (UTF-16LE)
            txt = buf[pos:rec_end].decode("utf-16-le", errors="ignore").strip()
            if txt:
                out.append(txt)
        pos = rec_end


def _dedupe_clean_lines(lines: List[str]) -> List[str]:
    cleaned: List[str] = []
    seen = set()
    noise_tokens = {
        "click to edit master title style",
        "click to edit master text styles",
        "second level",
        "third level",
        "fourth level",
        "fifth level",
        "times new roman",
        "arial",
        "calibri",
        "cambria",
    }
    for raw in lines:
        for line in raw.splitlines():
            s = re.sub(r"[\x00-\x08\x0e-\x1f]+", " ", line).strip()
            if len(s) < 2:
                continue
            low = s.lower()
            if low in noise_tokens:
                continue
            if low.startswith("___ppt") or low == "*":
                continue
            if low in seen:
                continue
            seen.add(low)
            cleaned.append(s)
    return cleaned


def _extract_legacy_ppt_pure_python(file_name: str, data: bytes) -> str:
    """Extract text from legacy binary .ppt (OLE2 PowerPoint 97-2003) without LibreOffice."""
    extracted: List[str] = []
    if olefile is not None:
        try:
            with olefile.OleFileIO(io.BytesIO(data)) as ole:
                if ole.exists("PowerPoint Document"):
                    stream = ole.openstream("PowerPoint Document").read()
                    _walk_ppt_records(stream, 0, len(stream), extracted)
        except Exception:
            pass

    if not extracted:
        # Fallback: scan UTF-16LE printable runs directly from the binary stream
        extracted = _extract_printable_strings(data)

    lines = _dedupe_clean_lines(extracted)
    if not lines:
        return f"--- {file_name} ---\n[No readable text found inside legacy .ppt binary.]"

    # Group into logical slide-sized chunks for clean reading & RAG scoring
    chunk_size = 18
    parts: List[str] = []
    for idx in range(0, len(lines), chunk_size):
        section = "\n".join(lines[idx : idx + chunk_size])
        sec_num = (idx // chunk_size) + 1
        parts.append(f"--- {file_name} (Section {sec_num}) ---\n{section}")
    return "\n\n".join(parts)


def _extract_printable_strings(data: bytes) -> List[str]:
    results: List[str] = []
    # UTF-16LE printable runs
    utf16_matches = re.findall(rb"(?:[\x20-\x7e]\x00){5,}", data)
    for m in utf16_matches:
        s = m.decode("utf-16-le", errors="ignore").strip()
        if s:
            results.append(s)
    # ASCII printable runs (filter out very noisy tokens)
    ascii_matches = re.findall(rb"[A-Za-z0-9][A-Za-z0-9 ,.:;!?()'\"/\-\[\]{}=+*<>%@#$&_]{10,}", data)
    for m in ascii_matches:
        s = m.decode("ascii", errors="ignore").strip()
        if s and any(ch == " " for ch in s):
            results.append(s)
    return results


def _extract_docx_bytes(file_name: str, data: bytes) -> str:
    doc = Document(io.BytesIO(data))
    lines: List[str] = []
    for p in doc.paragraphs:
        t = p.text.strip()
        if t:
            lines.append(t)
    for table in doc.tables:
        for row in table.rows:
            row_txt = " | ".join(c.text.strip() for c in row.cells if c.text.strip())
            if row_txt:
                lines.append(row_txt)
    return f"--- {file_name} ---\n" + "\n".join(lines)


def _extract_xlsx_bytes(file_name: str, data: bytes) -> str:
    if openpyxl is None:
        return f"--- {file_name} ---\n[openpyxl not installed for .xlsx parsing.]"
    wb = openpyxl.load_workbook(io.BytesIO(data), data_only=True, read_only=True)
    parts: List[str] = []
    for sheet_name in wb.sheetnames:
        ws = wb[sheet_name]
        rows_txt: List[str] = []
        for idx, row in enumerate(ws.iter_rows(values_only=True), start=1):
            vals = [str(v).strip() for v in row if v is not None and str(v).strip()]
            if vals:
                rows_txt.append(" | ".join(vals))
            if idx >= 400:
                rows_txt.append("... [sheet truncated at 400 rows]")
                break
        if rows_txt:
            parts.append(f"--- {file_name} (Sheet: {sheet_name}) ---\n" + "\n".join(rows_txt))
    wb.close()
    return "\n\n".join(parts)


def _extract_ipynb(file_name: str, data: bytes) -> str:
    try:
        nb = json.loads(data.decode("utf-8", errors="ignore"))
        cells = nb.get("cells", [])
        parts: List[str] = []
        for idx, cell in enumerate(cells, start=1):
            ctype = cell.get("cell_type", "cell").upper()
            src = "".join(cell.get("source", [])).strip()
            if src:
                parts.append(f"[{ctype} Cell {idx}]\n{src}")
        return f"--- {file_name} ---\n" + "\n\n".join(parts)
    except Exception:
        return f"--- {file_name} ---\n" + data.decode("utf-8", errors="ignore")


def _extract_html(file_name: str, data: bytes) -> str:
    raw = data.decode("utf-8", errors="ignore")
    parser = _HTMLTextExtractor()
    parser.feed(raw)
    cleaned = html.unescape("".join(parser.parts))
    cleaned = re.sub(r"\n{3,}", "\n\n", cleaned).strip()
    return f"--- {file_name} ---\n{cleaned}"


def _extract_rtf(file_name: str, data: bytes) -> str:
    raw = data.decode("latin-1", errors="ignore")
    text = re.sub(r"\\[a-zA-Z]+-?\d* ?", " ", raw)
    text = re.sub(r"[{}]", "", text)
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text).strip()
    return f"--- {file_name} ---\n{text}"


def _extract_csv_tsv(file_name: str, data: bytes, delimiter: str) -> str:
    raw = data.decode("utf-8", errors="ignore")
    reader = csv.reader(io.StringIO(raw), delimiter=delimiter)
    lines: List[str] = []
    for idx, row in enumerate(reader, start=1):
        line = " | ".join(c.strip() for c in row if c.strip())
        if line:
            lines.append(line)
        if idx >= 500:
            lines.append("... [table truncated at 500 rows]")
            break
    return f"--- {file_name} ---\n" + "\n".join(lines)


def parse_file_bytes(file_name: str, mime_type: str, data: bytes) -> Tuple[str, List[Dict]]:
    """
    Universal parser supporting ALL file types.
    Returns (extracted_text, list_of_image_dicts).
    Each image dict is {"mime_type": str, "data": bytes}.
    """
    lower = file_name.lower()
    mime = (mime_type or "").lower()

    # 1. Images -> direct Gemini Vision
    if mime.startswith("image/") or lower.endswith(IMAGE_EXTS):
        img_mime = mime if mime.startswith("image/") else "image/jpeg"
        return f"[Image attached: {file_name}]", [{"mime_type": img_mime, "data": data}]

    # 2. PDF -> PyMuPDF text, plus image rendering fallback for scanned PDFs
    if lower.endswith(".pdf") or mime == "application/pdf":
        parts: List[str] = []
        rendered_images: List[Dict] = []
        with fitz.open(stream=data, filetype="pdf") as doc:
            for idx, page in enumerate(doc, start=1):
                txt = (page.get_text("text") or "").strip()
                if txt:
                    parts.append(f"--- {file_name} (Page {idx}) ---\n{txt}")
            total_text_len = sum(len(p) for p in parts)
            # Scanned / image-heavy PDF fallback: render up to 6 pages as PNG for Gemini Vision
            if total_text_len < 120:
                for page_idx in range(min(6, len(doc))):
                    pix = doc[page_idx].get_pixmap(dpi=150)
                    rendered_images.append({"mime_type": "image/png", "data": pix.tobytes("png")})
                parts.append(f"[Scanned PDF rendered as {len(rendered_images)} page image(s): {file_name}]")
        return "\n\n".join(parts), rendered_images

    # 3. Modern PowerPoint (.pptx / .ppsx / .potx)
    if lower.endswith((".pptx", ".ppsx", ".potx")):
        return _extract_pptx_bytes(file_name, data), []

    # 4. Legacy binary PowerPoint (.ppt) -> LibreOffice if present, else pure-Python OLE2 record walker!
    if lower.endswith(".ppt") or mime == "application/vnd.ms-powerpoint":
        converted = _convert_with_libreoffice(data, ".ppt", ".pptx")
        if converted:
            try:
                return _extract_pptx_bytes(file_name, converted), []
            except Exception:
                pass
        return _extract_legacy_ppt_pure_python(file_name, data), []

    # 5. Modern Word (.docx)
    if lower.endswith(".docx"):
        return _extract_docx_bytes(file_name, data), []

    # 6. Legacy binary Word (.doc)
    if lower.endswith(".doc") or mime == "application/msword":
        converted = _convert_with_libreoffice(data, ".doc", ".docx")
        if converted:
            try:
                return _extract_docx_bytes(file_name, converted), []
            except Exception:
                pass
        lines = _dedupe_clean_lines(_extract_printable_strings(data))
        return f"--- {file_name} ---\n" + "\n".join(lines), []

    # 7. Excel (.xlsx / .xlsm / .xltx)
    if lower.endswith((".xlsx", ".xlsm", ".xltx")):
        return _extract_xlsx_bytes(file_name, data), []

    # 8. Legacy Excel (.xls)
    if lower.endswith(".xls") or mime == "application/vnd.ms-excel":
        converted = _convert_with_libreoffice(data, ".xls", ".xlsx")
        if converted:
            try:
                return _extract_xlsx_bytes(file_name, converted), []
            except Exception:
                pass
        lines = _dedupe_clean_lines(_extract_printable_strings(data))
        return f"--- {file_name} ---\n" + "\n".join(lines), []

    # 9. Jupyter Notebook (.ipynb)
    if lower.endswith(".ipynb"):
        return _extract_ipynb(file_name, data), []

    # 10. CSV / TSV
    if lower.endswith(".csv"):
        return _extract_csv_tsv(file_name, data, ","), []
    if lower.endswith(".tsv"):
        return _extract_csv_tsv(file_name, data, "\t"), []

    # 11. HTML / XML
    if lower.endswith((".html", ".htm", ".xhtml")):
        return _extract_html(file_name, data), []
    if lower.endswith((".xml", ".svg")):
        text = data.decode("utf-8", errors="ignore").strip()
        return f"--- {file_name} ---\n{text}", []

    # 12. RTF
    if lower.endswith(".rtf"):
        return _extract_rtf(file_name, data), []

    # 13. JSON / JSONL
    if lower.endswith((".json", ".jsonl")):
        text = data.decode("utf-8", errors="ignore").strip()
        return f"--- {file_name} ---\n{text}", []

    # 14. All text, markdown, code, and config files
    if lower.endswith(TEXT_CODE_EXTS) or mime.startswith("text/"):
        text = data.decode("utf-8", errors="ignore").strip()
        return f"--- {file_name} ---\n{text}", []

    # 15. Universal fallback: decode readable UTF-8 or extract printable strings from any binary
    try:
        decoded = data.decode("utf-8")
        printable_ratio = sum(1 for c in decoded[:2000] if c.isprintable() or c in "\n\r\t") / max(1, min(len(decoded), 2000))
        if printable_ratio > 0.85:
            return f"--- {file_name} ---\n{decoded.strip()}", []
    except Exception:
        pass

    fallback_lines = _dedupe_clean_lines(_extract_printable_strings(data))
    if fallback_lines:
        return f"--- {file_name} (Extracted text) ---\n" + "\n".join(fallback_lines[:350]), []

    return f"--- {file_name} ---\n[File received ({len(data)} bytes), but no readable text was detected.]", []
