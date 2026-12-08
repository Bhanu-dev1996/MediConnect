# 13 — Acceptance Criteria

Each feature is considered complete when all associated criteria pass automated tests and manual verification:

## AC-01: Authentication
- [ ] Entering an invalid email or password `< 6` chars blocks submission with field errors.
- [ ] Tapping **Continue as Demo Patient** signs in as Alex Morgan and navigates to `/home`.
- [ ] Signing out clears persisted session and returns to `/sign-in`.

## AC-02: Doctor Discovery
- [ ] Typing a doctor name or specialty filters the list dynamically.
- [ ] Selecting a specialty chip and/or `Telehealth Only` filters results accurately.
- [ ] When zero doctors match, an empty state with **Reset Filters** appears and restores the full list when tapped.
- [ ] Tapping a doctor card opens `/doctors/:id` with accurate bio, fee, rating, and slots.

## AC-03: Appointment Booking & Lifecycle
- [ ] Selecting visit type, available slot, and valid reason (`>= 5` chars) enables booking and creates a `confirmed` appointment.
- [ ] Attempting to book an already-occupied slot fails gracefully with an informative error.
- [ ] Upcoming appointments allow **Reschedule** (moves to selected open slot) and **Cancel** (prompts confirmation and moves to Past tab).

## AC-04: Medical Records
- [ ] Records filter accurately by category (`Lab Result`, `Visit Summary`, `Imaging`, `Vitals`) and search query.
- [ ] Tapping a record opens `/records/:id` showing structured findings and attachment info.
- [ ] Submitting the **Add Record** sheet validates inputs and adds the new record to the top of the list.

## AC-05: Prescriptions
- [ ] Active and History tabs partition prescriptions cleanly.
- [ ] Tapping **Request Refill** on an active prescription with `refillsRemaining > 0` decrements `refillsRemaining` by 1 and updates status to `Refill Requested`.
- [ ] Prescriptions with `0` refills or `Expired`/`Completed` status do not allow refill requests.

## AC-06: Consultation Interface
- [ ] Opening `/consultation/:appointmentId` displays doctor details, running timer, and initial consultation messages.
- [ ] Toggling Mic, Camera, and Speaker updates visual state immediately.
- [ ] Sending a chat message appends it to the thread and triggers a simulated doctor reply.
