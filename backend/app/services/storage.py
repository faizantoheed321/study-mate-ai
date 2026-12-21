"""Supabase Storage helpers for study documents."""

from __future__ import annotations

import os
import uuid
from typing import Optional

DEFAULT_BUCKET = os.getenv("SUPABASE_STORAGE_BUCKET", "documents")


def _client():
    from supabase import create_client

    url = os.getenv("SUPABASE_URL")
    key = os.getenv("SUPABASE_SERVICE_ROLE_KEY")
    if not url or not key:
        raise RuntimeError(
            "SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set to use storage."
        )
    return create_client(url, key)


def build_object_path(user_id: str, filename: str) -> str:
    """Namespaced storage key: <user_id>/<uuid>-<filename>."""
    safe_name = os.path.basename(filename).replace(" ", "_")
    return f"{user_id}/{uuid.uuid4().hex}-{safe_name}"


def upload_document(
    user_id: str,
    filename: str,
    data: bytes,
    content_type: Optional[str] = None,
    bucket: str = DEFAULT_BUCKET,
) -> str:
    """Upload bytes and return the storage object path."""
    path = build_object_path(user_id, filename)
    _client().storage.from_(bucket).upload(
        path,
        data,
        file_options={"content-type": content_type or "application/octet-stream"},
    )
    return path


def download_document(path: str, bucket: str = DEFAULT_BUCKET) -> bytes:
    """Download a stored object as bytes."""
    return _client().storage.from_(bucket).download(path)


def delete_document(path: str, bucket: str = DEFAULT_BUCKET) -> None:
    """Remove a stored object."""
    _client().storage.from_(bucket).remove([path])
