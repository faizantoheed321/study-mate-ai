"""Service layer: parsing, storage and retrieval."""

from .file_parser import extract_text
from .rag import chunk_text, retrieve
from .storage import download_document, upload_document

__all__ = [
    "extract_text",
    "chunk_text",
    "retrieve",
    "upload_document",
    "download_document",
]
