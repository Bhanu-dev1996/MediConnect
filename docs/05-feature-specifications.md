# 05 — Feature Specifications

## Module 1: Onboarding (`onboarding`)
- **Animated Splash:** Branded native launch background + animated `SplashScreen` (`1.4s` minimum window) during cold-start session restoration.
- **Introduction Slides:** 3-slide `PageView` onboarding highlighting Specialist Discovery, Video/In-Person Consultations, and Records/Medication Tracking with `Skip`, `Next`, and `Get Started` controls persisted via `SharedPreferences`.

## Module 2: Authentication (`auth`)
- **Login:** Email + password validation and one-tap Demo Patient login (`Alex Morgan`).
- **Registration & OTP:** Multi-field account creation (`fullName`, `email`, `phone`, `password`) leading to 6-digit OTP verification (demo OTP `123456`).
- **Forgot Password:** Two-step email verification + OTP + new password reset flow.

## Module 3: Home (`home`)
- **Health Overview:** Next upcoming appointment spotlight with direct consultation launch, plus metric shortcuts for Upcoming Visits, Doses Left, Active Prescriptions, and Records.
- **Popular Doctors & Specialties:** Top-rated specialists carousel and specialty chips routing into filtered discovery.
- **Quick Access:** Unread notifications bell badge, profile avatar, and quick service shortcuts (Medications, Payments, Help & Support).

## Module 4: Explore Doctors (`doctors`)
- **Search & Filters:** Instant search across doctor name, specialty, and clinic, plus Specialty chips, `Telehealth` toggle, and `Open Slots` availability filter.

## Module 5: Doctor Profile (`doctors/:id`)
- **Clinician Details:** Experience years, credentials, clinic location, languages, consultation fee, selectable slots, and **Patient Reviews** list.

## Module 6: Appointment Booking (`doctors/:id/book`)
- **Booking & Simulated Checkout:** Choose visit type (`Video` / `In-Person`), open date/time slot, visit reason, and simulated payment method (`Card`, `UPI`, `Insurance Copay`); confirms appointment and issues a `PaymentInvoice`.

## Module 7: Appointments (`appointments`)
- **Status Views:** Segmented tabs for `Upcoming`, `Completed`, and `Cancelled`.
- **Actions:** Join Video Consultation, Reschedule to another open slot, or Cancel with confirmation.

## Module 8: Medical Records (`records`)
- **Records & History:** Search and filter by `Lab Result`, `Visit Summary`, `Imaging`, and `Vitals`; view structured findings and attachments; add new records; view **Medical History & Allergies** sheet; and jump to **Prescriptions**.

## Module 9: Medications (`medications` & `prescriptions`)
- **Prescriptions:** View `Active` vs `History` prescriptions and request refills when `refillsRemaining > 0`.
- **Medication Schedules & Reminders:** Daily schedule (`Morning`, `Afternoon`, `Evening`, `Bedtime`), adherence counter, reminder ON/OFF switches, and **Mark Taken** tracking.

## Module 10: Consultations (`consultation`)
- **Simulated Telehealth Room:** Elapsed session timer, mic/camera/speaker toggles, visit info sheet, and interactive chat with simulated doctor replies.

## Module 11: Notifications (`notifications`)
- **Reminders Center:** Appointment and medication reminders with unread badge count, mark-as-read, mark-all-read, and tap-to-navigate.

## Module 12: Profile (`profile`)
- **Personal Details, Family & Settings:** Edit personal profile details, add/remove family members, toggle appointment/medication notification settings, access Payments & Support, and sign out.

## Module 13: Payments (`payments`)
- **Simulated Checkout & Invoices:** View payment history, status badges, and full invoice details generated on appointment checkout.

## Module 14: Help & Support (`support`)
- **FAQs & Contact Support:** Searchable expandable FAQs and Contact Support request form generating a simulated support ticket ID (`SUP-...`).
