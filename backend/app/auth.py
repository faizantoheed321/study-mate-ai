"""Authentication helpers.

Verifies Supabase-issued JWTs for protected routes. Wired up in a later phase.
"""

from __future__ import annotations

import os
from dataclasses import dataclass
from typing import Annotated, Optional

from fastapi import Depends, Header, HTTPException, status


@dataclass(frozen=True)
class CurrentUser:
    """Minimal authenticated-user identity."""

    id: str
    email: Optional[str] = None
    role: str = "authenticated"


def get_supabase_client():
    """Return a service-role Supabase client.

    Imported lazily so the app can boot (and /health can answer) even before
    Supabase credentials are configured.
    """
    url = os.getenv("SUPABASE_URL")
    key = os.getenv("SUPABASE_SERVICE_ROLE_KEY")
    if not url or not key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Supabase is not configured on the server.",
        )

    from supabase import create_client

    return create_client(url, key)


async def get_current_user(
    authorization: Annotated[Optional[str], Header()] = None,
) -> CurrentUser:
    """Validate the `Authorization: Bearer <jwt>` header via Supabase."""
    if not authorization or not authorization.lower().startswith("bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing or malformed Authorization header.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = authorization.split(" ", 1)[1].strip()
    client = get_supabase_client()

    try:
        response = client.auth.get_user(token)
    except Exception as exc:  # noqa: BLE001 - surface as 401
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    user = getattr(response, "user", None)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return CurrentUser(id=str(user.id), email=getattr(user, "email", None))


CurrentUserDep = Annotated[CurrentUser, Depends(get_current_user)]
