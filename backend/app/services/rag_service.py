import re
from typing import List


def chunk_text(text: str, chunk_size: int = 1600, overlap: int = 180) -> List[str]:
    clean = (text or "").strip()
    if not clean:
        return []
    if len(clean) <= chunk_size:
        return [clean]

    chunks: List[str] = []
    start = 0
    while start < len(clean):
        end = min(len(clean), start + chunk_size)
        chunks.append(clean[start:end])
        if end == len(clean):
            break
        start = max(0, end - overlap)
    return chunks


def select_relevant_context(full_text: str, query: str, max_chars: int = 18000) -> str:
    """Keep the most relevant slide/document chunks within token budget."""
    if len(full_text) <= max_chars:
        return full_text

    chunks = chunk_text(full_text)
    keywords = set(re.findall(r"[a-zA-Z0-9]{3,}", (query or "").lower()))

    scored = []
    for idx, ch in enumerate(chunks):
        low = ch.lower()
        hits = sum(1 for kw in keywords if kw in low)
        scored.append((hits, -idx, idx, ch))

    scored.sort(reverse=True)

    picked = []
    total = 0
    for _, _, orig_idx, ch in scored:
        if total + len(ch) > max_chars and picked:
            break
        picked.append((orig_idx, ch))
        total += len(ch)

    picked.sort(key=lambda item: item[0])
    return "\n\n".join(ch for _, ch in picked)
