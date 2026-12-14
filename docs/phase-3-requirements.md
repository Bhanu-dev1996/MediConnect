# Healora — Phase 3: Profile, Settings & Support

Portfolio demonstration only. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Use fictional data. No real clinical services or support agents.

This is a consolidated specification, not a verbatim archive or tested implementation. P3-23–26 are reconstructed proposals because their full earlier prompts are not visible.

## Screen inventory

### P3-01 — My Profile Dashboard
Route: `/profile`

Account summary, grouped navigation, completion based on required fields; optional medical data never mandatory.

### P3-02 — Personal Details
Route: `/profile/personal-details`

Read-only identity, computed age, contact and actual verification status.

### P3-03 — Edit Profile
Route: `/profile/edit`

Name required; optional DOB, gender, E.164 phone; email read-only; changed fields only; discard confirmation.

### P3-04 — Change Profile Picture
Route: `/profile/avatar`

Camera/gallery, square crop, preview, remove; validate image, strip metadata, private storage; preserve old photo until commit.

### P3-05 — Health Profile
Route: `/profile/health`

Self-reported blood group, height, allergies, conditions, surgery, family history and lifestyle; latest weight from readings; no diagnosis.

### P3-06 — Edit Health Profile
Route: `/profile/health/edit`

Optional sections, explicit unknown versus none, atomic versioned save; preserve draft on conflict.

### P3-07 — Emergency Contacts
Route: `/profile/emergency-contacts`

Maximum five proposed, optional primary, masked demo numbers, simulated calls.

### P3-08 — Add / Edit Emergency Contact
Route: `/profile/emergency-contacts/new`

Name, relationship, E.164 phone, optional alternate/email/notes, permission acknowledgement; atomic primary replacement.

### P3-09 — Manage Addresses
Route: `/profile/addresses`

Maximum five proposed, optional default, edit/copy/remove; no real maps or delivery.

### P3-10 — Add / Edit Address
Route: `/profile/addresses/new`

Country-aware address validation, recipient, optional phone, preview; India PIN six digits; atomic default replacement.

### P3-11 — Settings
Route: `/settings`

Grouped preferences, security, support and legal; local search.

### P3-12 — Notification Preferences
Route: `/settings/notifications`

Category toggles, reminder intervals, quiet hours and generic previews; unsupported channels marked coming soon.

### P3-13 — Appearance & Theme
Route: `/settings/appearance`

Light/dark/system, text size, reduced motion; local preview then apply.

### P3-14 — Language Preferences
Route: `/settings/language`

System/English/Telugu/Hindi; reviewed bundled translations, English fallback; no automatic clinical translation.

### P3-15 — Account & Security
Route: `/settings/security`

Actual identity and verification, provider-aware credentials, optional local App Lock; distinct session scopes.

### P3-16 — Change Password
Route: `/settings/security/password`

Current credential verification, new/confirm, provider policy, optional other-session revocation; no password logging.

### P3-17 — Change Email Address
Route: `/settings/security/email`

Reauth, new/confirm, provider verification links, pending state, confirmed email refresh; preserve user UUID.

### P3-18 — Privacy & Data Management
Route: `/settings/privacy`

Optional analytics off, OS permissions, cache clearing, optional authorized data export and history.

### P3-19 — Delete Account
Route: `/settings/privacy/delete-account`

Recent server reauth, explicit confirmation, idempotent persistent deletion job, restricted access, verified completion.

### P3-20 — Help Centre
Route: `/support`

Search published guides and FAQs, categories, quick help, ticket summary; public content offline.

### P3-21 — Frequently Asked Questions
Route: `/support/faqs`

Search, categories, single expanded accordion, related guide, optional helpfulness vote.

### P3-22 — Help Article Details
Route: `/support/articles/:articleId`

Structured content, TOC, reading progress, troubleshooting, related guides and optional feedback.

### P3-23 — Contact Support
Route: `/support/contact`

Proposed consolidated workflow: category, subject, description, optional safe screenshots, privacy warning, idempotent simulated ticket submission.

### P3-24 — My Support Tickets
Route: `/support/tickets`

Proposed consolidated workflow: owner-only list, status filters, pagination, empty and error states.

### P3-25 — Support Ticket Details
Route: `/support/tickets/:ticketId`

Proposed consolidated workflow: conversation, status, safe attachments, replies where permitted; simulated support only.

### P3-26 — Send Feedback
Route: `/support/feedback`

Proposed consolidated workflow: category, optional rating, description, privacy warning, confirmation; separate from tickets.

### P3-27 — About Healora
Route: `/about`

Brand, mission, features, actual version, developer, licenses, disclaimer; offline bundled content.

### P3-28 — Logout Confirmation
Route: `modal → /login`

Current session default, cancel preserves draft, secure cleanup, offline fallback, reset navigation; no server data deletion.

## Cross-cutting requirements
Owner-only access; JWT validation; RLS; no service role in client. Preserve drafts on recoverable errors; no automatic offline submission of sensitive mutations. Handle loading, empty, error, offline, expired session and version conflict. Hide unimplemented features. Device appearance/language retained on logout; private caches cleared.
