"""Retrieval-augmented generation helpers.

Phase 1: deterministic character-based chunking and an in-memory keyword
retriever so the API contract is stable. Phase 2 swaps in pgvector embeddings
stored in Supabase.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Sequence

DEFAULT_CHUNK_SIZE = 1200
DEFAULT_OVERLAP = 200


@dataclass(frozen=True)
class Chunk:
    """A retrievable slice of a document."""

    index: int
    text: str
    score: float = 0.0


def chunk_text(
    text: str,
    chunk_size: int = DEFAULT_CHUNK_SIZE,
    overlap: int = DEFAULT_OVERLAP,
) -> list[str]:
    """Split text into overlapping chunks on paragraph boundaries where possible."""
    clean = re.sub(r"\n{3,}", "\n\n", text).strip()
    if not clean:
        return []
    if chunk_size <= 0:
        raise ValueError("chunk_size must be positive")
    if overlap < 0 or overlap >= chunk_size:
        raise ValueError("overlap must be >= 0 and < chunk_size")

    chunks: list[str] = []
    start = 0
    length = len(clean)

    while start < length:
        end = min(start + chunk_size, length)
        if end < length:
            # Prefer to break at a paragraph, then a sentence, then a space.
            window = clean[start:end]
            for sep in ("\n\n", ". ", " "):
                cut = window.rfind(sep)
                if cut > chunk_size // 2:
                    end = start + cut + len(sep)
                    break
        chunks.append(clean[start:end].strip())
        if end >= length:
            break
        start = max(end - overlap, start + 1)

    return [c for c in chunks if c]


def _terms(text: str) -> set[str]:
    return {t for t in re.findall(r"[a-z0-9']+", text.lower()) if len(t) > 2}


def retrieve(
    query: str,
    chunks: Sequence[str],
    top_k: int = 5,
) -> list[Chunk]:
    """Rank chunks by term overlap with the query (Phase 1 placeholder)."""
    query_terms = _terms(query)
    if not query_terms:
        return []

    scored: list[Chunk] = []
    for index, text in enumerate(chunks):
        terms = _terms(text)
        if not terms:
            continue
        overlap = len(query_terms & terms)
        if overlap:
            scored.append(Chunk(index=index, text=text, score=overlap / len(query_terms)))

    scored.sort(key=lambda c: c.score, reverse=True)
    return scored[:top_k]
