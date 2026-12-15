# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## Shared requirements
- Nine categories: Prescriptions, Lab Reports, Radiology, Discharge Summaries, Consultation Notes, Vaccinations, Health Checkups, Medical Certificates, Other Documents. Stable kebab-case slugs.
- PDF, JPEG, PNG, WEBP; 1–5 files, 10,000,000 bytes/file, 50,000,000 bytes/record. Validate actual signatures, size, nonempty readable files, duplicate checksums within draft. Server authoritative.
- Title required max 150; active category required; record date required, date-only, not future in patient timezone. Doctor/facility optional max 150 each; notes max 2000; tags max 10 × 30, case-insensitive deduplication.
- Private bucket `medical-records`; no real patient data, public URLs, automatic doctor sharing, clinical interpretation or OCR. Short-lived signed access (proposed 300 seconds), no sensitive logs. Account-scoped state; clear private resources on logout.
- Proposed quota 250,000,000 bytes; warning at 80%, critical 95%, full 100% allocated capacity. Decimal units. Local device cache separate.
- Metadata-only edits; individual attachment deletion, bulk actions, compression and subscriptions deferred. Explicit destructive confirmation; no offline queued mutations.
- Loading, empty, no-match, partial failure, offline, expired auth, retry, dark mode, English/Telugu/Hindi, accessible 48dp targets. Root Records tab only shows bottom navigation.

## Screen inventory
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

## Contract decisions to verify
Use `/records/new` rather than `/records/add`; `/upload-sessions` rather than `/uploads`; attachment fields `original_filename`, `sort_order`. Prefer private POST metadata search; retain page pagination for legacy collection and cursor for search/storage. Normalize sort aliases before coding.
