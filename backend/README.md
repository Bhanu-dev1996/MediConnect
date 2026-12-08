# Healora (MediConnect) Backend — Phase 1 & Phase 2

FastAPI + Pydantic v2 + SQLAlchemy 2.0 backend with Supabase PostgreSQL schema & Row-Level Security (RLS) migrations.

## Features Implemented
- **Phase 1 Auth & Profile (`/api/v1`)**:
  - `POST /auth/register`, `POST /auth/login`, `POST /auth/demo-login`, `POST /auth/logout`
  - `POST /auth/verify-email`, `POST /auth/resend-verification`
  - `POST /auth/forgot-password` (anti-enumeration), `POST /auth/reset-password`
  - `GET /profile/me`, `POST /profile/complete`, `PATCH /profile/me`
  - `POST /profile/family`, `DELETE /profile/family/{member_id}`
  - `GET /preferences`, `PATCH /preferences`
- **Phase 2 Home Dashboard, Search & Discovery (`/api/v1`)**:
  - `GET /dashboard`
  - `GET /search/suggestions`, `GET /search`
  - `GET /specialties`, `GET /specialties/{id}`
  - `GET /doctors`, `GET /doctors/{id}`
  - `GET /facilities`, `GET /facilities/{id}`, `GET /facilities/{id}/doctors`
  - `GET /notifications`, `GET /notifications/unread-count`, `PATCH /notifications/{id}/read`, `PATCH /notifications/read-all`, `DELETE /notifications/{id}`
  - `GET /health/overview`, `GET /health/readings`, `POST /health/readings`, `PATCH /health/readings/{id}`, `DELETE /health/readings/{id}`
  - `GET /articles`, `GET /articles/categories`, `GET /articles/bookmarks`, `GET /articles/{id}`, `POST /articles/{id}/bookmark`, `DELETE /articles/{id}/bookmark`
- **Supabase PostgreSQL & RLS Migrations**:
  - `supabase/migrations/001_phase1_phase2_schema.sql`
  - `supabase/migrations/002_rls_policies.sql`
  - `supabase/seed.sql`

## Running Locally
```bash
cd backend
cp .env.example .env
uvicorn app.main:app --reload
```

## Running Tests
```bash
cd backend
pytest -v
```
