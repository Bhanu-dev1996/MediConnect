# 06 — Screen Specifications

Every screen uses `SafeArea`, responsive padding, and `AsyncValueView` for consistent loading, empty, and error rendering.

1. **Splash Screen (`SplashScreen`):** Branded teal gradient, animated badge entrance, startup service initialization, and retryable error state if initialization fails.
2. **Onboarding Slides (`/onboarding` — `OnboardingScreen`):** 3-page `PageView` (`Find trusted doctors`, `Book appointments easily`, `Manage your health`) with full-width parallax illustrations, fade transitions, animated page indicators, top-right `Skip`, and smooth `Next` -> `Get Started` button transition leading to `/welcome`.
3. **Welcome (`/welcome` — `WelcomeScreen`):** Heading `"Your health journey starts here."`, **Create an Account**, **Log In**, **Demo Patient**, and **Terms / Privacy** links.
4. **Login (`/login` & `/sign-in` — `SignInScreen`):** `"Welcome back!"`, email/password with visibility toggle, **Remember me**, **Forgot Password?**, **Log In**, **Google OAuth (Demo)**, **Sign Up**, and **Demo Patient**.
5. **Create Account (`/register` — `RegisterScreen`):** Full name (2–80 chars), email, password (8–72 chars), confirm password, `PasswordStrengthIndicator`, required Terms & Privacy checkbox.
6. **Email Verification (`/verify-email` — `VerifyEmailScreen`):** `"Verify your email"`, `I've Verified My Email`, `Resend Verification Email` with 60-second cooldown, and `Change email address`.
7. **Forgot / Reset Password (`/forgot-password`, `/reset-password`, `/reset-success`):** Recovery email request with generic confirmation, recovery-session-guarded new password form with `PasswordStrengthIndicator`, and `"Password updated!"` success screen.
8. **Complete Profile (`/complete-profile` — `CompleteProfileScreen`):** Single-page Figma layout with no stepper, `HealoraBrandHeader` + Skip actions, demo photo picker sheet, prepopulated name, verified email pill, date of birth picker, modal-sheet gender selector, country code + phone input, blood group chip sheet, allergies field, and local privacy banner.
9. **Legal (`/terms` & `/privacy`):** Scrollable Terms of Service and Privacy Policy with reading progress indicator, jump-to-section sheet, portfolio disclaimer, and dark mode support.
10. **Phase 2 Home & Discovery (`P2-01`–`P2-12`):**
    - `P2-01` **Home Dashboard (`/home`):** Dynamic greeting, unread badge, global search trigger, hero banner, 4 quick actions, upcoming appointment, specialties strip, recommended doctors, medication reminders, health overview tiles, nearby facilities, and health tips.
    - `P2-02` **App Shell (`AppShell`):** 5-tab bottom bar (`< 840 px`) / `NavigationRail` (`>= 840 px`), offline banner, `PopScope` home-branch handling.
    - `P2-03` & `P2-04` **Global Search (`/search`) & Search Results (`/search/results`):** 350 ms debounced live suggestions (`>= 2` chars), recent & popular searches, 5 category tabs, filter/sort sheets, pagination, empty/error states.
    - `P2-05` **Notifications (`/notifications`):** Unread/category filters, date groups (`Today`, `Yesterday`, `Earlier`), swipe-to-delete with undo, mark one/all read, clear all.
    - `P2-06` **Healthcare Specialties (`/specialties`):** 15-item searchable grid/list, popular carousel, Pediatrics discovery-only notice.
    - `P2-07` & `P2-12` **Facilities (`/facilities`) & Details (`/facilities/:id`):** Manual city selector, permission-denied fallback, category/distance filters, simulated demo facility overview, quick actions, associated doctors, emergency notice.
    - `P2-08` **Health Overview (`/health-overview`):** 6 self-reported vital tiles, `fl_chart` 7D/30D/90D trend chart, add/edit/delete readings CRUD.
    - `P2-09` **Quick Actions (`/quick-actions`):** 9 grouped shortcuts, recently used persistence, offline scheduling guard.
    - `P2-10` & `P2-11` **Health Tips & Articles (`/articles`) & Details (`/articles/:id`):** Featured hero, category/read-time filters, saved bookmarks toggle, reading progress, text-size toggle, key takeaways, disclaimer, related reads.
5. **Forgot Password (`/forgot-password` — `ForgotPasswordScreen`):** Email verification + OTP + new password form.
6. **App Shell (`AppShell`):** 5-tab rounded mint bottom navigation bar (`Home`, `Doctors`, `Bookings`, `Records`, `Profile`).
7. **Home (`/home` — `HomeScreen`):** Greeting, notification badge bell, profile avatar, Next Appointment card, Health Overview grid, Popular Doctors carousel, Specialty chips, Quick Services.
8. **Explore Doctors (`/doctors` — `DoctorDiscoveryScreen`):** Search bar, `Telehealth` & `Open Slots` chips, Specialty chips, `DoctorCard` list, empty/error states.
9. **Doctor Profile (`/doctors/:id` — `DoctorDetailScreen`):** Experience, credentials, clinic info, fees, open slots, Patient Reviews card, Book CTA.
10. **Book Appointment (`/doctors/:id/book` — `BookAppointmentScreen`):** Visit type, slot picker, reason field, simulated payment method selector, Confirm & Pay CTA.
11. **Appointments (`/appointments` — `AppointmentsScreen`):** `Upcoming`, `Completed`, `Cancelled` tabs with Join Call, Reschedule, and Cancel actions.
12. **Medical Records (`/records` & `/records/:id`):** Category filters, search, Medical History sheet, Prescriptions shortcut, Add Record sheet, structured Findings detail.
13. **Prescriptions (`/prescriptions`) & Medications (`/medications`):** Active/History refill requests + daily dose schedules, reminder switches, and adherence tracking.
14. **Consultations (`/consultation/:appointmentId` — `ConsultationScreen`):** Simulated video stage, timer, media controls, and live doctor chat.
15. **Notifications (`/notifications` — `NotificationsScreen`):** Appointment & medication reminders, unread indicators, mark-all-read.
16. **Profile (`/profile` — `ProfileScreen`):** Editable personal details, Family Members add/remove, Notification toggles, Payments & Support links, Sign Out.
17. **Payments (`/payments` — `PaymentsScreen`):** Payment history list and Invoice detail bottom sheet.
18. **Help & Support (`/support` — `SupportScreen`):** Searchable FAQ `ExpansionTile`s and Contact Support ticket form.
