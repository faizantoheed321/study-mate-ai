"""Pydantic request/response models shared across the API."""

from __future__ import annotations

from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field

StudyTool = Literal["persona_architect", "prompt_polisher", "subject_tutor", "visual_and_quiz"]


class HealthResponse(BaseModel):
    status: str = "ok"
    service: str = "studymate-ai-backend"
    version: str


class ChatMessage(BaseModel):
    role: Literal["user", "assistant", "system"]
    content: str = Field(min_length=1)


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=8000)
    session_id: Optional[str] = None
    history: list[ChatMessage] = Field(default_factory=list)


class ChatResponse(BaseModel):
    reply: str
    session_id: str
    created_at: datetime


class UploadResponse(BaseModel):
    document_id: str
    filename: str
    content_type: str
    size_bytes: int
    uploaded_at: datetime


class StudyToolRequest(BaseModel):
    tool: StudyTool
    document_id: Optional[str] = None
    prompt: str = Field(min_length=1, max_length=8000)


class StudyToolResponse(BaseModel):
    tool: StudyTool
    result: str
    created_at: datetime
