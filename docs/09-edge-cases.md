# 09 — Edge Cases

## 1. Loading States
- **Async Startup / Auth Check:** Displays a centered branded loading indicator while `AuthController` restores persisted session state.
- **Repository Fetches:** `AsyncValueView` renders a centered `CircularProgressIndicator` with descriptive label during initial doctor, appointment, record, and prescription loads.
- **Action Submissions:** Booking, refill request, and record creation buttons disable and show inline progress indicators to prevent duplicate submissions.

## 2. Empty States
- **No Doctors Found:** When search query + specialty/telehealth filters return zero matches, displays an empty state illustration, clear message, and a **Reset Filters** button.
- **No Upcoming / Past Appointments:** Displays context-appropriate empty state with a **Find a Doctor** CTA on the Upcoming tab.
- **No Medical Records:** Displays an empty state with **Clear Search** or **Add Record** CTA.
- **No Prescriptions in Tab:** Displays an empty state explaining no active or historical prescriptions exist.
- **No Available Slots for Doctor:** Disables the **Confirm Booking** action and informs the user to select another doctor.

## 3. Error States
- **Repository / Network Failure Simulation:** Repositories support error handling via typed `AppException` (`network`, `validation`, `conflict`, `notFound`, `unauthorized`). `ErrorStateView` displays a friendly non-technical message and a **Retry** button that invalidates/reloads the Riverpod provider.
- **Slot Already Taken:** Shows an inline error banner or `SnackBar` without discarding the user's entered visit reason.
- **Invalid Form Inputs:** Field-level validation messages appear beneath email/password, booking reason, and add-record inputs on submit.
- **Invalid Route Parameter (e.g., unknown `/doctors/unknown-id` or `/consultation/bad-id`):** Shows a safe "Not Found" error view with a button back to Home instead of crashing.

## 4. Boundary & Interaction Cases
- **Very Long Names/Notes:** All cards use `maxLines` + `TextOverflow.ellipsis` in list views and full wrapping in detail views to prevent `RenderFlex` overflow on small viewports (e.g., 320dp width).
- **Rapid Double-Taps:** Submitting state guards against duplicate appointment bookings or double refill decrements.
- **Empty Chat Input:** Send button ignores whitespace-only messages in the consultation room.
