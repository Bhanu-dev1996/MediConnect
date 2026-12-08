# 14 — Testing Plan

## 1. Automated Testing Strategy
All automated tests live under `test/` and run via `flutter test` without external network or hardware dependencies.

### Unit Tests (`test/unit/`)
1. `auth_controller_test.dart`:
   - Email/password validation errors.
   - Demo patient sign-in, session persistence in `SharedPreferences`, and sign-out reset.
2. `doctor_discovery_test.dart`:
   - Search query matching (name, specialty, clinic).
   - Specialty chip + telehealth filter combination and filter reset.
3. `appointment_booking_test.dart`:
   - Successful booking creates appointment and removes slot from available pool.
   - Double-booking the same slot throws `AppException`.
   - Rescheduling updates time and frees old slot; cancelling transitions status and frees slot.
4. `medical_records_test.dart`:
   - Category and keyword filtering.
   - Adding a record validates required fields and prepends to state.
5. `prescription_refill_test.dart`:
   - Refill decrements count and changes status to `refillRequested`.
   - Requesting refill when `refillsRemaining == 0` throws validation `AppException`.
6. `consultation_controller_test.dart`:
   - Initial message load, sending patient message, simulated doctor reply, and mic/camera/speaker state toggles.

### Widget Tests (`test/widget/`)
1. `sign_in_screen_test.dart`: Form validation messages and Demo Login navigation callback/state update.
2. `doctor_discovery_screen_test.dart`: Search input filtering, empty state + Reset Filters button.
3. `book_appointment_flow_test.dart`: Slot selection, visit type toggle, reason validation, and successful booking submission.
4. `records_and_prescriptions_screen_test.dart`: Category chip filtering, Add Record sheet, and Prescription refill button state update.
5. `consultation_screen_test.dart`: Control bar toggles (mute/camera) and sending a live chat message.

## 2. Static Analysis & Build Verification
- `flutter analyze` must pass with 0 issues.
- `flutter test` must pass 100% of unit and widget tests.

## 3. Manual & Usability Checklist (Device / Emulator)
- Verify Android & iOS screen safe areas (notch / home indicator).
- Verify small viewport (`320x568`) and large text scaling (`1.3x`) for zero overflow.
- Verify TalkBack / VoiceOver focus order on Sign-In, Booking, and Consultation controls.
