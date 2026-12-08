# 03 — Software Requirements Specification (SRS)

## 1. Purpose
This SRS defines the functional and non-functional software requirements, technology stack, and architecture for **MediConnect** (Android & iOS).

## 2. Technology Stack

| Category | Technology | Status in Current Workspace |
|----------|------------|-----------------------------|
| Mobile Framework | Flutter (`3.41.2`) | Active |
| Programming Language | Dart (`3.11.0`) | Active |
| UI Components | Material 3 + Custom Widgets | Active |
| Navigation | GoRouter (`go_router`) | Active |
| State Management | Riverpod (`flutter_riverpod`) | Active |
| API Integration | Dio (`dio`) via `ApiClient` | Active (`lib/core/network/api_client.dart`) |
| Backend | Python FastAPI | Target Backend (REST contract in `docs/11-api-specifications.md`) |
| Database | Supabase PostgreSQL | Target Database (Schema in `docs/10-database-design.md`) |
| Authentication | Supabase Auth | Target Auth (Swappable via `AuthRepository`) |
| File Storage | Supabase Storage | Target Object Storage (Lab PDFs / Attachments) |
| Local Storage | Hive + SharedPreferences | `shared_preferences` active; `hive` planned for offline cache |
| Secure Storage | Flutter Secure Storage (`flutter_secure_storage`) | Active (`lib/core/storage/token_storage.dart`) |
| Animations | Flutter Animations + Lottie + Rive | Flutter Animations active; Lottie/Rive planned |
| Forms & Validation | Flutter Form + FormBuilder | Flutter `Form` active; `flutter_form_builder` optional |
| Icons | Lucide Icons (`lucide_icons_flutter`) | Active |
| Typography | Google Fonts — Plus Jakarta Sans (`google_fonts`) | Active |
| Charts | FL Chart (`fl_chart`) | Active (`VitalsTrendCard`) |
| Notifications | Flutter Local Notifications | Planned for native scheduled reminders |
| Image Caching | Cached Network Image | Planned when remote doctor avatars go live |
| QR Code | QR Flutter (`qr_flutter`) | Active (Clinic Check-In QR Pass) |
| Image Uploads | Image Picker | Planned for camera/gallery record upload |
| PDF Viewer | PDFx | Planned for remote PDF lab reports |
| Testing | Flutter Test + Integration Test | Active (`test/` + `integration_test/`) |
| Version Control | Git + GitHub | Active |
| UI/UX Design | Figma | Design reference |

## 3. Application Architecture

```mermaid
flowchart TD
    App["Flutter Mobile App (Android & iOS)"] --> StateNav["Riverpod + GoRouter (State & Navigation)"]
    StateNav --> RepoDio["Repository + Dio API Client"]
    RepoDio --> FastAPI["Python FastAPI"]
    FastAPI --> PG["PostgreSQL (Supabase Database)"]
    FastAPI --> SupaAuth["Supabase Auth"]
    FastAPI --> SupaStore["Supabase Storage"]
```

### Codebase Layering (`lib/`)
```text
lib/
├── core/        # Theme, router, Dio ApiClient, SecureTokenStorage, error types, formatters
├── domain/      # Immutable Dart data models & enums (no Flutter UI dependencies)
├── data/        # Abstract repository contracts + mock implementations + Riverpod providers
└── features/    # 14 feature modules (onboarding, auth, home, doctors, appointments, records, medications, prescriptions, consultation, notifications, profile, payments, support)
```

### Dependency Rule
- `features/` depends on `domain/`, `core/`, and `data/providers/`.
- `features/` **never** directly instantiates `Mock*Repository` or `Dio` clients; all data access goes through Riverpod-provided repository interfaces.

## 4. Functional & Non-Functional Requirements
- **FR-01 .. FR-14:** Covers all 14 patient modules listed in [05-feature-specifications.md](05-feature-specifications.md).
- **NFR-01 Responsiveness:** UI actions complete locally within `< 200 ms` (excluding intentional simulated network latency).
- **NFR-02 Reliability & Error Recovery:** Every async view exposes loading, empty, and retryable error states via `AsyncValueView`.
- **NFR-03 Accessibility:** Minimum touch targets of `48x48 dp`, semantic labels on navigation and actions, light & dark mode contrast compliance.
- **NFR-04 Compliance Readiness:** PHI handling boundaries are documented and isolated; see [16-compliance-and-security.md](16-compliance-and-security.md).
