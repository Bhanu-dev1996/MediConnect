# 08 — Business Rules

## 1. Authentication & Access Rules
- **BR-01:** Unauthenticated users attempting to navigate to any protected route (`/home`, `/doctors`, `/appointments`, `/records`, `/prescriptions`, `/consultation/:id`) are redirected to `/sign-in`.
- **BR-02:** Email sign-in requires a valid email address pattern and password length `>= 6` characters.
- **BR-03:** Demo sign-in authenticates `patient-001` (`Alex Morgan`) without requiring password entry.

## 2. Doctor Discovery & Slot Rules
- **BR-04:** Only doctors with at least one future `availableSlots` entry display a "Next Available" badge; doctors with no open slots show "No slots available".
- **BR-05:** Search matches case-insensitively against `fullName`, `specialty`, and `clinicName`.

## 3. Appointment Booking & Lifecycle Rules
- **BR-06:** A booking requires: (a) a valid doctor, (b) an available `DateTime` slot not already occupied by an active (`confirmed` or `inProgress`) appointment for that doctor, (c) visit type (`video` or `inPerson`), and (d) `reason` of at least 5 trimmed characters.
- **BR-07:** Double-booking prevention: if a slot was claimed concurrently, `AppointmentRepository.bookAppointment` throws an `AppException` (`slotUnavailable`).
- **BR-08:** Rescheduling is permitted only for `confirmed` appointments and must target a different available slot.
- **BR-09:** Cancelling is permitted only for `confirmed` appointments; cancelled appointments move to the `Past` view and release their slot back to the doctor's available pool.
- **BR-10:** Consultation room entry is enabled for `confirmed` or `inProgress` video appointments.

## 4. Medical Records Rules
- **BR-11:** Creating a record requires a non-empty `title` (`>= 3` chars), valid `RecordCategory`, `providerName`, and `summary` (`>= 5` chars).
- **BR-12:** Record date cannot be in the future beyond the current calendar day.

## 5. Prescription & Refill Rules
- **BR-13:** Refill requests are allowed **only** when `status == PrescriptionStatus.active` AND `refillsRemaining > 0`.
- **BR-14:** On a successful refill request, `refillsRemaining` decrements by `1` and `status` transitions to `PrescriptionStatus.refillRequested`.
- **BR-15:** Expired or completed prescriptions and prescriptions with `0` refills cannot be refilled from the app; the UI prompts the patient to book a follow-up visit.
