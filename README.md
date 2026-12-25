# StudyMate AI

A multi-agent AI study companion designed for Pakistani school, college, and university students — built with **Flutter**, **Python FastAPI**, **Supabase**, and **Gemini**.

Instead of dumping raw prompts into a generic chat box, StudyMate AI assigns each student a personalized subject tutor, accepts messy real-world lecture files (including legacy binary `.ppt` decks, scanned PDFs, Excel sheets, code, and camera photos), quietly refines casual English questions into structured academic prompts, and turns those exact slides into visual concept maps, flashcards, worked practice problems, and MCQs.

---

## Core Flow

1. **Splash & Auth**: Minimalist warm-editorial splash screen, Email/Password sign-in/sign-up, and Google OAuth via Supabase.
2. **3-Step Pakistan Onboarding**:
   - Name & education level (`School`, `College`, `University`, `Other`)
   - Searchable Pakistan schools/colleges/universities directory + manual entry
   - Level-filtered programs/courses and study interests
3. **Agent 1 — Persona Architect**: Generates and stores a field-matched tutor persona calibrated to the student's institution and degree (e.g., BS Data Science tutor).
4. **Universal Multi-File Upload**: Attach up to **10 files of any type** in parallel to private Supabase Storage (`study-uploads`), or snap notes directly with the camera.
5. **Agent 2 — Prompt Polisher**: Silently rewrites simple English student questions into crisp, exam-focused instructions covering **every attached file**.
6. **Agent 3 — Master Subject Tutor**: Explains each file completely in its own dedicated section using plain English, concrete examples, and clean Unicode math symbols (`→, ≤, ≥, ≠, ×, ∑`).
7. **Agent 4 — Visual Maps & Live Study Kit**:
   - Generates inline visual concept maps (Gemini/Nano Banana image generation with dynamic 4-node flow fallback).
   - Generates session-specific **Flashcards**, **Practice Problems** (hints + solutions), and **MCQs** (answer keys + explanations), persisted in Supabase `study_items`.

---

## Supported File Types

- **Presentations**: `.pptx`, `.ppsx`, `.potx` (including speaker notes) and legacy binary **`.ppt`** (LibreOffice conversion if available, plus built-in pure-Python PowerPoint OLE2 record parser)
- **Documents & Spreadsheets**: `.pdf` (with scanned-page image rendering fallback for Gemini Vision), `.docx`, `.doc`, `.xlsx`, `.xlsm`, `.xls`, `.csv`, `.tsv`, `.rtf`
- **Images**: `.png`, `.jpg`, `.jpeg`, `.webp`, `.gif`, `.bmp`, `.tif`, `.heic`
- **Notebooks, Web & Code**: `.ipynb`, `.html`, `.xml`, `.json`, `.jsonl`, `.md`, `.txt`, `.tex`, `.py`, `.js`, `.ts`, `.dart`, `.sql`, `.java`, `.c`, `.cpp`, and readable-text fallback for other formats

---

## Architecture

```text
Flutter Mobile / Web (Riverpod + Supabase Flutter)
        │
        ├── Auth & Private Storage (Supabase)
        │     ├── institutions, courses, profiles, ai_personas
        │     ├── study_sessions, study_files, chat_messages, study_items
        │     └── Private bucket: study-uploads (RLS-protected)
        │
        └── Python FastAPI Multi-Agent Backend
              ├── POST /onboarding/assign-persona   (Agent 1)
              ├── POST /chat                        (Agent 2 → Agent 3 → optional Agent 4 diagram)
              ├── POST /diagrams/generate           (Agent 4 visual map)
              ├── POST /study-kit/generate          (Agent 4 → saves to study_items)
              └── GET  /study-kit/{session_id}      (Fetches saved study items)
```

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| Mobile & Web Frontend | Flutter `3.50.3` (Dart `3.14.3`), Riverpod 3, `file_picker`, `image_picker`, `flutter_markdown` |
| Backend API | Python `3.12`, FastAPI, Uvicorn, `httpx`, Pydantic |
| AI Orchestration | Google Gemini (`google-genai` SDK) — `gemini-3.5-flash-lite` + `gemini-2.5-flash-image` |
| File Parsing | PyMuPDF (`fitz`), `python-pptx`, `python-docx`, `openpyxl`, `olefile`, Pillow |
| Database, Auth & Storage | Supabase (PostgreSQL + RLS + Google OAuth + Private Storage) |

---

## Local Setup

### 1. Backend (`backend/`)
```bash
cd backend
python -m venv .venv
# Windows:
.venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
```

Fill in your local `backend/.env` (never commit `.env` to Git):
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`
- `GEMINI_API_KEY`
- `GEMINI_MODEL=gemini-3.5-flash-lite`
- `GEMINI_IMAGE_MODEL=gemini-2.5-flash-image`

Run the server:
```bash
# For local Chrome testing:
python -m uvicorn app.main:app --reload --port 8000

# For real Android device testing on the same Wi-Fi:
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

### 2. Mobile / Web (`mobile/`)
```bash
cd mobile
flutter pub get

# Run in Chrome:
flutter run -d chrome

# Build Android APK pointing to your local PC Wi-Fi IP:
flutter build apk --release --dart-define=BACKEND_URL=http://<YOUR_PC_IP>:8000
```

### 3. Database
Run `supabase_setup.sql` in the Supabase SQL Editor to create all 8 tables, RLS policies, grants, profile trigger, and the private `study-uploads` bucket.

---

## Security Notes

- All API secrets (`GEMINI_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY`) live strictly in local `backend/.env` and are excluded via `.gitignore`.
- Every backend endpoint validates the user's Supabase JWT before accessing private Storage or generating content.
- Storage downloads enforce strict `<user_id>/` prefix isolation.
- Row-Level Security (RLS) restricts student profiles, sessions, files, messages, and study items to their owners.

---

## Design System

Calm, low-saturation warm-editorial aesthetic inspired by thoughtful reading apps:
- Warm off-white canvas (`#F4F3EE`), flat hairline cards (`#FFFFFF`), inner wells (`#F6F5F0`), soft borders (`#E4E2DA`)
- Muted olive primary actions (`#50574A`) and soft charcoal ink (`#2C2E2B`)
- Subtle terracotta (`#C86A50`), plum (`#7E7B9C`), and dusty blue (`#6B8AA3`) accents with serif typography for reading areas

---

## Repository

`https://github.com/faizantoheed321/study-mate-ai`
