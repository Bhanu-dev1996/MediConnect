# 15 — Development Roadmap

## Overview

MediConnect follows a 7-phase delivery roadmap totaling an estimated **50 screens** across patient onboarding, core outpatient workflows, care continuity, and Phase 7 AI/advanced capabilities.

## Roadmap Summary

| Phase | Implementation | Screens (est.) | Current Status |
|---|---|---|---|
| Phase 1 | Splash, onboarding, authentication | 8 | Implemented (MVP core screens) |
| Phase 2 | Home, doctor discovery, specialties | 7 | Implemented (MVP core screens) |
| Phase 3 | Doctor profile and appointment booking | 8 | Implemented (MVP core screens) |
| Phase 4 | Appointments and consultations | 6 | Implemented (MVP core screens) |
| Phase 5 | Medical records and medications | 7 | Implemented (MVP core screens) |
| Phase 6 | Profile, settings and notifications | 8 | Implemented (MVP core screens) |
| Phase 7 | AI assistant and advanced features | 6 | Planned |
| **Total** | | **50** | |

---

## Phase Breakdown

### Phase 1 — Splash, Onboarding, Authentication (8 Screens est.)
- Animated native launch background + Flutter `SplashScreen`, 3-slide `OnboardingScreen`, `SignInScreen`, `RegisterScreen`, `OtpScreen`, `ForgotPasswordScreen`, and password-reset confirmation / session restore flows.
- Target Phase 2 backend upgrade: connect `AuthRepository` via `Dio` to **Python FastAPI** + **Supabase Auth** (`Flutter Secure Storage` JWT persistence).

### Phase 2 — Home, Doctor Discovery, Specialties (7 Screens est.)
- `HomeScreen` (health overview, popular doctors, next appointment spotlight), `DoctorDiscoveryScreen` (search, telehealth & open-slot filters, specialty chips), specialty directory views, and loading/empty/retry states.

### Phase 3 — Doctor Profile & Appointment Booking (8 Screens est.)
- `DoctorDetailScreen` (experience, qualifications, fees, open slots, patient reviews), `BookAppointmentScreen` (visit type, slot selection, reason for visit, simulated checkout), invoice confirmation, and `PaymentsScreen` history/invoice detail modals.

### Phase 4 — Appointments & Consultations (6 Screens est.)
- `AppointmentsScreen` (`Upcoming`, `Completed`, `Cancelled` tabs), reschedule slot sheet, cancellation confirmation, clinic Check-In QR pass (`qr_flutter`), and `ConsultationScreen` (simulated video stage, media toggles, live chat, visit info).
- Target upgrade: live encrypted WebRTC/telehealth SDK behind `ConsultationRepository`.

### Phase 5 — Medical Records & Medications (7 Screens est.)
- `RecordsScreen` (category filters, search, 7-day `FL Chart` vitals trend), `RecordDetailScreen`, `AddRecordSheet`, Medical History & Allergies sheet, `PrescriptionsScreen` (`Active`/`History`, refill requests), and `MedicationsScreen` (daily schedules, reminder switches, dose adherence).
- Target upgrade: **Supabase Storage** signed PDFs with `PDFx` viewer, `Image Picker` uploads, and `Hive` encrypted offline cache.

### Phase 6 — Profile, Settings & Notifications (8 Screens est.)
- `ProfileScreen` (personal details editor, family members add/remove, light/dark mode toggle, notification preferences), `NotificationsScreen` (appointment & medication reminders, mark-all-read), `PaymentsScreen`, and `SupportScreen` (searchable FAQs & support ticket submission).
- Target upgrade: `Flutter Local Notifications` + FCM/APNs push alerts.

### Phase 7 — AI Assistant & Advanced Features (6 Screens est.)
- AI Symptom Triage & Pre-Visit Prep Assistant (with strict non-diagnostic disclaimers and clinician handoff).
- Smart Medication Interaction & Adherence Insights.
- Clinician Portal views, HL7 FHIR R4 EHR sync, multi-language localization (`l10n`), and HIPAA/SOC 2 production audit hardening (see [16-compliance-and-security.md](16-compliance-and-security.md)).
