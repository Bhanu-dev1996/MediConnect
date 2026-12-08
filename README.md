# MediConnect

A patient-facing outpatient healthcare mobile app built with **Flutter (Android & iOS)** covering all 14 core patient modules: animated splash & onboarding slides, full auth (login, registration, OTP, forgot password), home dashboard, doctor discovery & profiles with reviews, appointment booking with simulated checkout, appointment management with QR check-in passes, medical records & vitals charts, prescriptions & medication reminders, simulated video/chat consultations, notifications, profile & family members, payments & invoices, and help & support.

---

## Repository Structure

```text
MediConnect/
├── frontend/    # Flutter mobile app (Android & iOS)
├── backend/     # FastAPI + Supabase PostgreSQL/RLS API server
└── docs/        # Product, UX, API, and database documentation
```

---

## Quick Start

### Frontend (`frontend/`)
- **Flutter SDK:** `3.41.2+` (Dart `3.11.0+`)
- **iOS / Android:** Xcode 15+ (macOS) or Android Studio / SDK (API 26+)

```bash
cd frontend

# 1. Install dependencies
flutter pub get

# 2. Run static analysis
flutter analyze

# 3. Run all automated unit and widget tests
flutter test

# 4. Run on connected device or emulator
flutter run
```

### Backend (`backend/`)
- **Python:** `3.11+` (FastAPI, SQLAlchemy, Pydantic, PyJWT, Supabase SQL/RLS)

```bash
cd backend

# 1. Install dependencies
pip install -r requirements.txt

# 2. Configure environment variables
cp .env.example .env

# 3. Run FastAPI dev server
uvicorn app.main:app --reload

# 4. Run automated API tests
pytest -v
```

On cold launch of the Flutter app, it displays the animated **Splash Screen** and **Onboarding Slides** (tap **Skip** or **Get Started**), then on Sign-In tap **Demo Patient Login (Alex Morgan)**—or register a new account with demo OTP `123456`.

---

## Technology Stack & Architecture

```mermaid
flowchart TD
    App["Flutter Mobile App (Android & iOS)"] --> StateNav["Riverpod + GoRouter (State & Navigation)"]
    StateNav --> RepoDio["Repository + Dio API Client"]
    RepoDio --> FastAPI["Python FastAPI"]
    FastAPI --> PG["PostgreSQL (Supabase Database)"]
    FastAPI --> SupaAuth["Supabase Auth"]
    FastAPI --> SupaStore["Supabase Storage"]
```

- **UI & Design System:** Material 3 + Custom Widgets, Light & Dark Mode (`Profile > Settings`), `Google Fonts (Plus Jakarta Sans)`, `Lucide Icons`, `FL Chart` (vitals trends), `QR Flutter` (clinic check-in passes).
- **Navigation & State:** `GoRouter` + `Riverpod` (`Notifier` / `AsyncNotifier` / `Provider`).
- **Networking & Storage:** `Dio` (`lib/core/network/api_client.dart`) + `Flutter Secure Storage` (`lib/core/storage/token_storage.dart`) + `SharedPreferences`; designed to plug directly into **Python FastAPI**, **Supabase PostgreSQL**, **Supabase Auth**, and **Supabase Storage**.
- **Testing & Tooling:** `Flutter Test` + `Integration Test`, Git + GitHub, Figma.

---

## Codebase Structure (`frontend/lib/`)

```text
lib/
├── app.dart                         # Root MaterialApp.router, light/dark themes & SplashScreen gate
├── main.dart                        # Entrypoint (ProviderScope)
├── core/
│   ├── errors/app_exception.dart    # Typed error model (network, validation, conflict, etc.)
│   ├── network/api_client.dart      # Dio HTTP client with auth interceptor for FastAPI
│   ├── router/app_router.dart       # Declarative GoRouter routes + onboarding/auth guards
│   ├── storage/token_storage.dart   # Flutter Secure Storage token wrapper
│   ├── theme/app_theme.dart         # Light/Dark Material 3 themes + Plus Jakarta Sans
│   ├── utils/date_formatters.dart   # Date/time/currency/timer formatters
│   └── widgets/                     # AsyncValueView, EmptyStateView, ErrorStateView, StatusBadge
├── domain/
│   └── models/                      # Pure Dart immutable models
├── data/
│   ├── repositories/                # Abstract repository contracts (swappable for FastAPI/Supabase)
│   ├── mock/                        # Seeded in-memory MockDataStore & mock implementations
│   └── providers/                   # Central Riverpod DI wiring
└── features/                        # All 14 modular feature directories
```

---

## Documentation (`docs/`)

Complete product, engineering, UX, database, API, compliance, testing, and roadmap documentation lives in [`docs/`](docs/README.md):
- [Product Overview](docs/01-product-overview.md) & [PRD](docs/02-prd.md)
- [SRS](docs/03-srs.md) & [User Personas](docs/04-user-personas.md)
- [Feature Specifications](docs/05-feature-specifications.md) & [Screen Specifications](docs/06-screen-specifications.md)
- [User Flows](docs/07-user-flows.md), [Business Rules](docs/08-business-rules.md), & [Edge Cases](docs/09-edge-cases.md)
- [Database Design](docs/10-database-design.md) & [API Specifications](docs/11-api-specifications.md)
- [UI/UX Guidelines](docs/12-ui-ux-guidelines.md) & [Acceptance Criteria](docs/13-acceptance-criteria.md)
- [Testing Plan](docs/14-testing-plan.md) & [Development Roadmap](docs/15-development-roadmap.md)
- [Compliance & Security Notes](docs/16-compliance-and-security.md)

---

## Assumptions, Limitations & Compliance Notes

> [!WARNING]
> **Do not deploy MediConnect v1 with real Protected Health Information (PHI).**
>
> - **Backend & Storage:** Current runtime uses seeded in-memory `MockDataStore` behind repository interfaces; connect `Dio` repositories to **Python FastAPI** + **Supabase PostgreSQL / Auth / Storage** over TLS 1.3 with BAA-covered hosting and immutable audit logging before handling live PHI.
> - **Consultations:** Video/audio toggles and doctor chat replies are simulated behind `ConsultationRepository`. Production requires an encrypted WebRTC/telehealth SDK (SRTP/DTLS).
> - **Payments & Pharmacy:** Checkout, invoices, and prescription refill requests are simulated locally without a live payment gateway or pharmacy EDI integration.
