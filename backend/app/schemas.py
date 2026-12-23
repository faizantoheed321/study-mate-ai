from typing import List, Optional
from pydantic import BaseModel, Field


class AssignPersonaRequest(BaseModel):
    name: str = ""
    education_level: str = "University"
    institution: str = "Pakistan"
    program: str = "General Studies"
    interests: List[str] = Field(default_factory=list)


class AssignPersonaResponse(BaseModel):
    title: str
    specialty: str
    institution_context: str
    style_tag: str
    system_prompt: str
    greeting: str


class AttachedFileRef(BaseModel):
    id: Optional[str] = None
    file_name: str
    mime_type: str = "application/octet-stream"
    storage_path: str
    kind: str = "document"


class ChatRequest(BaseModel):
    session_id: str
    raw_prompt: str
    files: List[AttachedFileRef] = Field(default_factory=list)
    persona_specialty: Optional[str] = None
    persona_institution: Optional[str] = None
    persona_system_prompt: Optional[str] = None


class ChatResponse(BaseModel):
    polished_prompt: str
    answer: str
    files_used: List[str] = Field(default_factory=list)
    has_diagram_hint: bool = False
    diagram_title: Optional[str] = None
