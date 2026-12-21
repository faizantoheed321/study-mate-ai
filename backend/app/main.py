"""StudyMate AI — FastAPI application entrypoint."""

import os

from dotenv import load_dotenv
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

load_dotenv()

app = FastAPI(
    title="StudyMate AI API",
    description="Backend for the StudyMate AI study assistant.",
    version="0.1.0",
)

# Comma-separated list in .env, e.g. CORS_ORIGINS=http://localhost:3000,http://localhost:8080
_origins = os.getenv("CORS_ORIGINS", "*")
allow_origins = [o.strip() for o in _origins.split(",") if o.strip()] or ["*"]

app.add_middleware(
    CORSMiddleware,
    allow_origins=allow_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
async def health() -> dict:
    """Liveness probe used by clients and deployment platforms."""
    return {
        "status": "ok",
        "service": "studymate-ai-backend",
        "version": app.version,
    }
