# Healora — Phase 3: Profile, Settings & Support

Portfolio demonstration only. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Use fictional data. No real clinical services or support agents.

This is a consolidated specification, not a verbatim archive or tested implementation. P3-23–26 are reconstructed proposals because their full earlier prompts are not visible.

## Master navigation
```mermaid
flowchart TD
 P[Profile] --> Personal
 P --> Health
 P --> Contacts
 P --> Addresses
 P --> Settings
 P --> Support
 P --> About
 P --> Logout
 Personal --> Edit --> Avatar
 Health --> EditHealth
 Contacts --> ContactForm
 Addresses --> AddressForm
 Settings --> Notifications
 Settings --> Appearance
 Settings --> Language
 Settings --> Security
 Security --> Password
 Security --> Email
 Settings --> Privacy
 Privacy --> DeleteAccount
 Support --> FAQ
 Support --> Article
 Support --> ContactSupport --> Tickets --> TicketDetails
 Support --> Feedback
 About --> Licenses
 About --> Disclaimer
 Logout -->|Cancel| P
 Logout -->|Confirm| Cleanup --> Login
```

## Route registry
- P3-01: `/profile` — My Profile Dashboard
- P3-02: `/profile/personal-details` — Personal Details
- P3-03: `/profile/edit` — Edit Profile
- P3-04: `/profile/avatar` — Change Profile Picture
- P3-05: `/profile/health` — Health Profile
- P3-06: `/profile/health/edit` — Edit Health Profile
- P3-07: `/profile/emergency-contacts` — Emergency Contacts
- P3-08: `/profile/emergency-contacts/new` — Add / Edit Emergency Contact
- P3-09: `/profile/addresses` — Manage Addresses
- P3-10: `/profile/addresses/new` — Add / Edit Address
- P3-11: `/settings` — Settings
- P3-12: `/settings/notifications` — Notification Preferences
- P3-13: `/settings/appearance` — Appearance & Theme
- P3-14: `/settings/language` — Language Preferences
- P3-15: `/settings/security` — Account & Security
- P3-16: `/settings/security/password` — Change Password
- P3-17: `/settings/security/email` — Change Email Address
- P3-18: `/settings/privacy` — Privacy & Data Management
- P3-19: `/settings/privacy/delete-account` — Delete Account
- P3-20: `/support` — Help Centre
- P3-21: `/support/faqs` — Frequently Asked Questions
- P3-22: `/support/articles/:articleId` — Help Article Details
- P3-23: `/support/contact` — Contact Support
- P3-24: `/support/tickets` — My Support Tickets
- P3-25: `/support/tickets/:ticketId` — Support Ticket Details
- P3-26: `/support/feedback` — Send Feedback
- P3-27: `/about` — About Healora
- P3-28: `modal → /login` — Logout Confirmation

Edit contact/address routes append `/:id/edit` to collection. Use `/settings/security/password` consistently (replaces earlier change-password variant). Article route parameter resolves slug; feedback uses UUID.
