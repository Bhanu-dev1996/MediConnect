# 01 — Product Overview

## 1. Product Idea
**MediConnect** is a cross-platform mobile healthcare application (iOS and Android via Flutter) designed to unify fragmented outpatient care into a single, calm, patient-first experience. Patients can discover verified specialists, book video or in-person appointments, manage medical records, track prescriptions and request refills, and join telehealth consultations from one interface.

## 2. Problem Statement
Outpatient healthcare workflows are typically fragmented across separate portals:
- Patients use one directory to search for doctors, a phone call or third-party portal to book slots, separate PDFs/emails for lab reports, pharmacy portals for prescriptions, and external links for video visits.
- Poor visibility into appointment availability, unclear medication schedules, and scattered health records cause missed follow-ups and low patient adherence.

## 3. Product Objectives (v1 MVP)
1. **Unified Care Hub:** Consolidate discovery, booking, records, prescriptions, and consultation access in a 4-tab mobile shell.
2. **Low-Friction Booking:** Enable a patient to go from specialty search to confirmed appointment in under 4 taps.
3. **Clear Health Continuity:** Present lab results, clinical notes, and active prescriptions in plain, readable language.
4. **Swappable Production Foundation:** Isolate all mock/local data behind clean repository interfaces so REST/FHIR backends and real WebRTC media SDKs can be integrated without rewriting the UI.

## 4. Confirmed v1 Scope & Key Tradeoffs

| Area | v1 MVP Choice | Alternative Deferred | Tradeoff Summary |
|------|---------------|----------------------|------------------|
| Platforms | iOS & Android (Flutter) | Web / Desktop | Single mobile codebase maximizes delivery speed and native UX fidelity. |
| Target Users | Patient-only app | Dual Patient + Doctor portal | Keeps v1 cohesive and focused; clinician workflows join in Phase 2. |
| Data Storage | Seeded local repositories behind abstract interfaces | Cloud DB (Supabase/Firebase) or encrypted SQLite | Enables instant offline execution and deterministic tests; requires real encrypted backend before storing live PHI. |
| Consultations | Interactive simulated chat + video/audio call controls | Live WebRTC / Agora / Twilio SDK | Reliable on emulators/simulators without signaling servers or keys; swappable via `ConsultationRepository`. |
| Authentication | Local demo/email sign-in via `AuthRepository` | OAuth2/OIDC + MFA | Zero-credential onboarding for evaluation; production requires MFA, short-lived JWTs, and `flutter_secure_storage`. |

## 5. Healthcare Compliance Notice
> [!WARNING]
> **MediConnect v1 uses non-encrypted local mock data for demonstration.** It must **not** be used to store or transmit real Protected Health Information (PHI) in production without implementing the controls detailed in [16-compliance-and-security.md](16-compliance-and-security.md).
