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


class DiagramNode(BaseModel):
    label: str
    subtitle: str = ""


class ChatRequest(BaseModel):
    session_id: str
    raw_prompt: str
    files: List[AttachedFileRef] = Field(default_factory=list)
    persona_specialty: Optional[str] = None
    persona_institution: Optional[str] = None
    persona_system_prompt: Optional[str] = None
    generate_diagram: bool = True


class ChatResponse(BaseModel):
    polished_prompt: str
    answer: str
    files_used: List[str] = Field(default_factory=list)
    has_diagram_hint: bool = False
    diagram_title: Optional[str] = None
    diagram_image_base64: Optional[str] = None
    diagram_url: Optional[str] = None
    diagram_nodes: List[DiagramNode] = Field(default_factory=list)


class FlashcardSchema(BaseModel):
    question: str
    answer: str


class PracticeProblemSchema(BaseModel):
    prompt: str
    hint: str
    solution: str


class McqSchema(BaseModel):
    question: str
    options: List[str] = Field(default_factory=list)
    correct_index: int = 0
    explanation: str = ""


class StudyKitRequest(BaseModel):
    session_id: str
    topic: Optional[str] = None
    files: List[AttachedFileRef] = Field(default_factory=list)
    recent_chat_context: str = ""
    persona_specialty: Optional[str] = None
    persona_institution: Optional[str] = None


class StudyKitResponse(BaseModel):
    session_id: str
    topic: str
    flashcards: List[FlashcardSchema] = Field(default_factory=list)
    practice_problems: List[PracticeProblemSchema] = Field(default_factory=list)
    mcqs: List[McqSchema] = Field(default_factory=list)
    saved_to_db: bool = False


class DiagramRequest(BaseModel):
    session_id: Optional[str] = None
    topic: str
    context: str = ""


class DiagramResponse(BaseModel):
    diagram_title: str
    diagram_image_base64: Optional[str] = None
    diagram_url: Optional[str] = None
    diagram_nodes: List[DiagramNode] = Field(default_factory=list)
