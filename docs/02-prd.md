# 02 — Product Requirements Document (PRD)

## 1. Overview
This PRD defines the complete product requirements for **MediConnect v1.0** (Patient MVP).

## 2. Goals & Success Metrics (Target KPIs for Pilot Launch)
- **Booking Completion Rate:** >= 85% of users who select a doctor slot complete booking.
- **Time-to-Book:** <= 60 seconds from doctor discovery to booking confirmation.
- **Refill Request Success:** 100% deterministic status update and clear pharmacy/status feedback.
- **Reliability:** Zero unhandled exceptions across loading, empty, and error states; >= 90% automated test coverage on core business logic.

## 3. Target Audience
- **Primary (v1):** Adult patients managing routine outpatient care, specialist visits, lab results, and ongoing prescriptions.
- **Secondary (Phase 2):** Physicians, clinic coordinators, and pharmacists via separate role-gated views/services.

## 4. In-Scope Modules (v1)
1. **Authentication & Patient Session (`auth`)**: Email/password sign-in, quick demo patient login, sign-out, session persistence.
2. **Home Dashboard (`home`)**: Greeting, next upcoming appointment card with direct consultation launch, active prescriptions count, recent records snapshot, quick actions.
3. **Doctor Discovery (`doctors`)**: Keyword search (name, specialty, hospital), specialty filter chips, availability filter, doctor profile detail with biography, credentials, fee, rating, and bookable slots.
4. **Appointment Booking & Management (`appointments`)**: Visit type toggle (Video vs. In-Person), date/slot picker, visit reason input, confirmation flow, upcoming/past segmented list, reschedule and cancel actions.
5. **Medical Records (`records`)**: Categorized list (All, Lab Result, Visit Summary, Imaging, Vitals), search, detail view with clinical metrics and attachments, and "Add Record" form.
6. **Prescriptions (`prescriptions`)**: Active vs. Past prescriptions, dosage/frequency/duration/instructions, refills remaining counter, and one-tap refill request with status update.
7. **Consultation Interface (`consultation`)**: Simulated live consultation room tied to an appointment, live timer, mic/camera/speaker controls, real-time chat stream with simulated doctor responses, and shared visit summary sheet.

## 5. Out-of-Scope (Explicit Non-Goals for v1)
- Real-time WebRTC audio/video media streaming.
- Payment gateway / insurance claims processing.
- E-prescribing network integration (Surescripts / pharmacy EDI).
- Multi-dependent / family member profile switching.
- Push notifications (FCM/APNs) and SMS reminders.
- Multi-language localization beyond English.

## 6. Assumptions & Dependencies
- Users have iOS 13+ or Android 8.0+ (API 26+) devices.
- Seeded mock datasets reflect realistic outpatient clinics, doctors, lab panels, and prescriptions.
- Production backend integration assumes REST/JSON or FHIR R4-compatible APIs matching [11-api-specifications.md](11-api-specifications.md).
