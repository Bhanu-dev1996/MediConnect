# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## Common design prompt
Design premium patient-facing Healora mobile UI, 390×844 reference, Plus Jakarta Sans, 24dp padding, 56dp inputs/buttons, 16dp button radius, 12dp input radius, 20dp cards, 28dp sheets. Light: primary #087F72, secondary #14B8A6, mint #CCFBF1, background #F8FAFC, surface #FFFFFF, text #0F172A, muted #64748B, border #E2E8F0. Dark: background #0F172A, surface #1E293B, accent #2DD4BF, mint #134E4A, text #F8FAFC, muted #94A3B8, border #334155. Use fictional documents, generic file icons, no diagnostic results. Generate default, loading, empty, error, offline, dark, large text and relevant modal states. Preserve existing navigation and reusable components.

## Shared requirements
- Nine categories: Prescriptions, Lab Reports, Radiology, Discharge Summaries, Consultation Notes, Vaccinations, Health Checkups, Medical Certificates, Other Documents. Stable kebab-case slugs.
- PDF, JPEG, PNG, WEBP; 1–5 files, 10,000,000 bytes/file, 50,000,000 bytes/record. Validate actual signatures, size, nonempty readable files, duplicate checksums within draft. Server authoritative.
- Title required max 150; active category required; record date required, date-only, not future in patient timezone. Doctor/facility optional max 150 each; notes max 2000; tags max 10 × 30, case-insensitive deduplication.
- Private bucket `medical-records`; no real patient data, public URLs, automatic doctor sharing, clinical interpretation or OCR. Short-lived signed access (proposed 300 seconds), no sensitive logs. Account-scoped state; clear private resources on logout.
- Proposed quota 250,000,000 bytes; warning at 80%, critical 95%, full 100% allocated capacity. Decimal units. Local device cache separate.
- Metadata-only edits; individual attachment deletion, bulk actions, compression and subscriptions deferred. Explicit destructive confirmation; no offline queued mutations.
- Loading, empty, no-match, partial failure, offline, expired auth, retry, dark mode, English/Telugu/Hindi, accessible 48dp targets. Root Records tab only shows bottom navigation.

## Individual screen prompts
### P6-01 — Medical Records Dashboard
Route: `/records`

Summary, nine category shortcuts, recent five records, upload/scan/timeline/storage actions; independent loading and errors.

### P6-02 — All Medical Records
Route: `/records/all`

Paginated list/grid, category chips, metadata search, filters, sort, attachment counts and record actions; preserve scroll.

### P6-03 — Record Categories
Route: `/records/categories`

Nine category cards with owner-scoped counts, local category search, list/grid and preselected add action.

### P6-04 — Search Medical Records
Route: `/records/search`

Metadata-only search, minimum two characters, 350 ms debounce, cancel stale requests, suggestions and cursor pagination; no OCR.

### P6-05 — Filter & Sort Records
Route: `Shared sheets`

Draft filters, apply/reset/cancel, category/date/MIME/provider/tags, OR within groups and AND across groups; preserve locked scope.

### P6-06 — Add Medical Record
Route: `/records/new`

Documents → Information → Review → Complete; select 1–5 files, validate, preview and explicitly submit.

### P6-07 — Upload Source Selection
Route: `Shared sheet`

Browse files, camera or gallery; contextual permission, native picker cancellation is not an error.

### P6-08 — Document Camera & Capture
Route: `/records/new/camera`

Camera framing, flash, capture, retake, use photo and add page; permission alternatives; no OCR in MVP.

### P6-09 — Document Preview Before Upload
Route: `/records/new/preview/:attachmentId`

Local PDF/image preview, zoom/pan/rotation, remove or return; do not share unfinished drafts.

### P6-10 — Medical Record Information
Route: `/records/new/information`

Title, category, medical date, optional doctor/facility/notes/tags; validate and review selected files.

### P6-11 — Upload Progress
Route: `/records/new/upload`

Actual byte progress, per-file status, retry/reconcile, finalizing separately, explicit cancellation.

### P6-12 — Upload Success
Route: `/records/new/success`

Show confirmed record only after server finalize; view record or return to dashboard; prevent duplicate submit.

### P6-13 — Medical Record Details
Route: `/records/:recordId`

Overview, ordered attachments, metadata, notes/tags, actual timestamps, privacy, view/edit/share/download/delete actions.

### P6-14 — PDF Document Viewer
Route: `/records/:recordId/pdf/:attachmentId`

Protected download, page navigation, zoom, fit, rotate, thumbnails, local text search if supported, export original bytes.

### P6-15 — Image Document Viewer
Route: `/records/:recordId/image/:attachmentId`

Protected image gallery, fit/pinch/pan, view-only rotation, thumbnails, dimensions, original-byte export.

### P6-16 — Edit Medical Record
Route: `/records/:recordId/edit`

Metadata-only MVP; prefill, validate, changed fields and expected version, preserve draft on conflict, discard confirmation.

### P6-17 — Share & Download Record
Route: `Shared sheet`

Explicit attachment selection, privacy warning, native share/save, original bytes, temporary file leases; no public links or delivery claims.

### P6-18 — Medical Record Timeline
Route: `/records/timeline`

Group active records by medical date, chronological ordering, filters, pagination, open details; distinguish upload date.

### P6-19 — Delete Record Confirmation
Route: `Shared dialog`

Explain all attachments removed, explicit confirmation, idempotent deletion acceptance, hide active record, track physical cleanup separately.

### P6-20 — Storage & Document Management
Route: `/records/storage`

Quota, active/pending/staged/reserved bytes, category/MIME charts, large documents, recent uploads, cleanup and local temporary files.

## Detailed frame guidance
- Dashboard: teal digital health locker hero, three stats, quick actions, category grid, recent cards, privacy note.
- Upload: pinned step indicator, dashed picker, selected file cards with size and status, review summary, real progress and server-confirmed success.
- Details: category hero, quick actions, attachment list, provider/notes/tags/activity cards, sticky view/share actions. PDF and image viewers full screen with neutral canvas and private metadata bar; original content unchanged.
- Edit: show existing attachments read-only, save only valid changes, conflict comparison/reload and unsaved changes dialog.
- Share: attachment selection, export confirmation and native handoff; do not claim recipient delivery.
- Timeline: date groups, category icons, record titles and attachment metadata; empty and filtered states.
- Delete: destructive confirmation, accepted versus completed states, pending cleanup status without deleted titles.
- Storage: teal quota hero, 2×2 summary, quick actions, donut chart toggle, largest files, recent uploads, pending cleanup, incomplete uploads, device storage, privacy. Include large-document collection, options, cleanup details, cancel upload and clear temporary files sheets; empty/warning/critical/full states. Example active 15.8 MB + pending 8.2 MB = 24 MB used; 226 MB available; local 6.4 MB separate.
