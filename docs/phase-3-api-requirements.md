# Healora — Phase 3: Profile, Settings & Support

Portfolio demonstration only. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Use fictional data. No real clinical services or support agents.

This is a consolidated specification, not a verbatim archive or tested implementation. P3-23–26 are reconstructed proposals because their full earlier prompts are not visible.

## API contract
All private FastAPI endpoints under `/api/v1`; derive user from validated JWT, never client user ID. Return typed errors, paginate lists, validate feature availability, use optimistic versions for conflicting edits.

| Method | Path | Purpose |
|---|---|---|
| GET/PATCH | /profile/me | Profile read/update |
| GET | /profile/completion | Required-field completion |
| POST/DELETE | /profile/avatar | Private avatar upload/removal |
| GET/PUT | /health-profile | Aggregate atomic health profile |
| GET/POST | /emergency-contacts | List/create |
| GET/PATCH/DELETE | /emergency-contacts/{id} | Owner CRUD |
| PATCH | /emergency-contacts/{id}/primary | Set primary atomically |
| DELETE | /emergency-contacts/primary | Clear primary |
| GET/POST | /addresses | List/create |
| GET/PATCH/DELETE | /addresses/{id} | Owner CRUD |
| PATCH | /addresses/{id}/default | Set default atomically |
| DELETE | /addresses/default | Clear default |
| GET/PATCH | /preferences | Typed versioned preference merge |
| GET | /privacy/preference-history | Actual changes |
| GET/POST | /privacy/exports | Optional export list/create |
| GET | /privacy/exports/{id} | Export status |
| POST | /privacy/exports/{id}/download | Authorized short-lived link |
| GET | /account/deletion/summary | Deletion impact |
| POST | /account/deletion/authorize | Recent auth authorization |
| POST | /account/deletion/requests | Idempotent deletion request |
| GET | /account/deletion/requests/{id} | Secure status receipt required |
| GET | /account/status | Restriction status |
| GET | /support/home | Published help content |
| GET | /support/categories | Categories |
| GET | /support/faqs | Filter/search/page |
| GET | /support/articles/{slug} | Published article |
| GET | /support/search | Search public help |
| GET/PUT/DELETE | /support/faqs/{id}/feedback | Optional owner vote |
| GET/PUT/DELETE | /support/articles/{id}/feedback | Optional owner vote |
| GET/POST | /support/tickets | Proposed owner list/create |
| GET | /support/tickets/summary | Proposed active count |
| GET | /support/tickets/{id} | Proposed detail |
| POST | /support/tickets/{id}/messages | Proposed permitted reply |
| POST | /support/feedback | Proposed independent feedback |

## Authentication
Supabase handles password/email changes and sign-out scopes local/others/global. Verify provider-specific reauthentication. Offline logout requires tested local credential removal, not merely local scope. No new password/token tables.
