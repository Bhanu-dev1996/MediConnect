# Healora — Phase 3: Profile, Settings & Support

Portfolio demonstration only. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Use fictional data. No real clinical services or support agents.

This is a consolidated specification, not a verbatim archive or tested implementation. P3-23–26 are reconstructed proposals because their full earlier prompts are not visible.

## Shared prompt (prepend to every screen)
Design a premium accessible patient-facing Flutter interface at 390 × 844. Plus Jakarta Sans; Noto Sans Telugu/Devanagari fallback. Primary #087F72, secondary #14B8A6, mint #CCFBF1, background #F8FAFC, surface #FFFFFF, text #0F172A, muted #64748B, border #E2E8F0. Dark background #0F172A, surface #1E293B, accent #2DD4BF, text #F8FAFC, muted #94A3B8. Padding 24dp, buttons 56dp/radius16, inputs radius12, cards radius20, touch targets48. Support light/dark, large text, reduced motion and EN/TE/HI. Hide bottom navigation on nested screens. Generate edge-to-edge screens, not device mockups.

## P3-01 — My Profile Dashboard
Design `/profile`. Account summary, grouped navigation, completion based on required fields; optional medical data never mandatory.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-02 — Personal Details
Design `/profile/personal-details`. Read-only identity, computed age, contact and actual verification status.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-03 — Edit Profile
Design `/profile/edit`. Name required; optional DOB, gender, E.164 phone; email read-only; changed fields only; discard confirmation.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-04 — Change Profile Picture
Design `/profile/avatar`. Camera/gallery, square crop, preview, remove; validate image, strip metadata, private storage; preserve old photo until commit.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-05 — Health Profile
Design `/profile/health`. Self-reported blood group, height, allergies, conditions, surgery, family history and lifestyle; latest weight from readings; no diagnosis.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-06 — Edit Health Profile
Design `/profile/health/edit`. Optional sections, explicit unknown versus none, atomic versioned save; preserve draft on conflict.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-07 — Emergency Contacts
Design `/profile/emergency-contacts`. Maximum five proposed, optional primary, masked demo numbers, simulated calls.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-08 — Add / Edit Emergency Contact
Design `/profile/emergency-contacts/new`. Name, relationship, E.164 phone, optional alternate/email/notes, permission acknowledgement; atomic primary replacement.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-09 — Manage Addresses
Design `/profile/addresses`. Maximum five proposed, optional default, edit/copy/remove; no real maps or delivery.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-10 — Add / Edit Address
Design `/profile/addresses/new`. Country-aware address validation, recipient, optional phone, preview; India PIN six digits; atomic default replacement.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-11 — Settings
Design `/settings`. Grouped preferences, security, support and legal; local search.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-12 — Notification Preferences
Design `/settings/notifications`. Category toggles, reminder intervals, quiet hours and generic previews; unsupported channels marked coming soon.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-13 — Appearance & Theme
Design `/settings/appearance`. Light/dark/system, text size, reduced motion; local preview then apply.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-14 — Language Preferences
Design `/settings/language`. System/English/Telugu/Hindi; reviewed bundled translations, English fallback; no automatic clinical translation.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-15 — Account & Security
Design `/settings/security`. Actual identity and verification, provider-aware credentials, optional local App Lock; distinct session scopes.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-16 — Change Password
Design `/settings/security/password`. Current credential verification, new/confirm, provider policy, optional other-session revocation; no password logging.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-17 — Change Email Address
Design `/settings/security/email`. Reauth, new/confirm, provider verification links, pending state, confirmed email refresh; preserve user UUID.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-18 — Privacy & Data Management
Design `/settings/privacy`. Optional analytics off, OS permissions, cache clearing, optional authorized data export and history.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-19 — Delete Account
Design `/settings/privacy/delete-account`. Recent server reauth, explicit confirmation, idempotent persistent deletion job, restricted access, verified completion.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-20 — Help Centre
Design `/support`. Search published guides and FAQs, categories, quick help, ticket summary; public content offline.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-21 — Frequently Asked Questions
Design `/support/faqs`. Search, categories, single expanded accordion, related guide, optional helpfulness vote.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-22 — Help Article Details
Design `/support/articles/:articleId`. Structured content, TOC, reading progress, troubleshooting, related guides and optional feedback.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-23 — Contact Support
Design `/support/contact`. Proposed consolidated workflow: category, subject, description, optional safe screenshots, privacy warning, idempotent simulated ticket submission.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-24 — My Support Tickets
Design `/support/tickets`. Proposed consolidated workflow: owner-only list, status filters, pagination, empty and error states.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-25 — Support Ticket Details
Design `/support/tickets/:ticketId`. Proposed consolidated workflow: conversation, status, safe attachments, replies where permitted; simulated support only.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-26 — Send Feedback
Design `/support/feedback`. Proposed consolidated workflow: category, optional rating, description, privacy warning, confirmation; separate from tickets.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-27 — About Healora
Design `/about`. Brand, mission, features, actual version, developer, licenses, disclaimer; offline bundled content.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.

## P3-28 — Logout Confirmation
Design `modal → /login`. Current session default, cancel preserves draft, secure cleanup, offline fallback, reset navigation; no server data deletion.
Show relevant default, loading, empty, error, offline and confirmation states. Use accessible labels and preserve origin on Back.