# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## Implementation order
- [ ] P6-01 Medical Records Dashboard: Summary, nine category shortcuts, recent five records, upload/scan/timeline/storage actions; independent loading and errors.
- [ ] P6-02 All Medical Records: Paginated list/grid, category chips, metadata search, filters, sort, attachment counts and record actions; preserve scroll.
- [ ] P6-03 Record Categories: Nine category cards with owner-scoped counts, local category search, list/grid and preselected add action.
- [ ] P6-04 Search Medical Records: Metadata-only search, minimum two characters, 350 ms debounce, cancel stale requests, suggestions and cursor pagination; no OCR.
- [ ] P6-05 Filter & Sort Records: Draft filters, apply/reset/cancel, category/date/MIME/provider/tags, OR within groups and AND across groups; preserve locked scope.
- [ ] P6-06 Add Medical Record: Documents → Information → Review → Complete; select 1–5 files, validate, preview and explicitly submit.
- [ ] P6-07 Upload Source Selection: Browse files, camera or gallery; contextual permission, native picker cancellation is not an error.
- [ ] P6-08 Document Camera & Capture: Camera framing, flash, capture, retake, use photo and add page; permission alternatives; no OCR in MVP.
- [ ] P6-09 Document Preview Before Upload: Local PDF/image preview, zoom/pan/rotation, remove or return; do not share unfinished drafts.
- [ ] P6-10 Medical Record Information: Title, category, medical date, optional doctor/facility/notes/tags; validate and review selected files.
- [ ] P6-11 Upload Progress: Actual byte progress, per-file status, retry/reconcile, finalizing separately, explicit cancellation.
- [ ] P6-12 Upload Success: Show confirmed record only after server finalize; view record or return to dashboard; prevent duplicate submit.
- [ ] P6-13 Medical Record Details: Overview, ordered attachments, metadata, notes/tags, actual timestamps, privacy, view/edit/share/download/delete actions.
- [ ] P6-14 PDF Document Viewer: Protected download, page navigation, zoom, fit, rotate, thumbnails, local text search if supported, export original bytes.
- [ ] P6-15 Image Document Viewer: Protected image gallery, fit/pinch/pan, view-only rotation, thumbnails, dimensions, original-byte export.
- [ ] P6-16 Edit Medical Record: Metadata-only MVP; prefill, validate, changed fields and expected version, preserve draft on conflict, discard confirmation.
- [ ] P6-17 Share & Download Record: Explicit attachment selection, privacy warning, native share/save, original bytes, temporary file leases; no public links or delivery claims.
- [ ] P6-18 Medical Record Timeline: Group active records by medical date, chronological ordering, filters, pagination, open details; distinguish upload date.
- [ ] P6-19 Delete Record Confirmation: Explain all attachments removed, explicit confirmation, idempotent deletion acceptance, hide active record, track physical cleanup separately.
- [ ] P6-20 Storage & Document Management: Quota, active/pending/staged/reserved bytes, category/MIME charts, large documents, recent uploads, cleanup and local temporary files.

## Shared architecture
- [ ] Feature-first `lib/features/medical_records/{data,domain,presentation}`; models, repository, services, providers, screens, widgets and sheets.
- [ ] Shared authenticated Dio; separate signed-storage client without auth headers; HTTPS host allowlist, no redirects, size/signature checks.
- [ ] Riverpod account-scoped dashboard, collection, categories, search, draft/upload, details, viewer, timeline, storage, cleanup providers.
- [ ] Packages: file_picker, image_picker, camera, permission_handler, path_provider, path, mime, crypto, uuid, pdfrx, photo_view, share_plus, fl_chart, intl, freezed, json_serializable, connectivity_plus. Verify versions/platform support.
- [ ] Shared file-size formatter, protected temporary file registry and leases; cleanup after viewer release; preserve drafts and original files.
- [ ] FastAPI endpoints, Pydantic validation, SQLAlchemy/Alembic migrations, RLS, durable upload/deletion/reconciliation workers.
## Acceptance tests
- [ ] Cross-account access denied; expired auth hides private content; stale requests cannot cross account boundary.
- [ ] Empty, loading, partial error, offline, retry and no-match states.
- [ ] Invalid MIME/signature, zero-byte, oversized, duplicate and sixth attachment rejected.
- [ ] Concurrent reservations cannot exceed quota; retries do not duplicate records or counters.
- [ ] Finalize/cancel races, expired sessions, unknown outcomes and interrupted cleanup reconciled.
- [ ] Metadata edit conflict preserves draft; optional clearing works; attachment bytes unchanged.
- [ ] PDF/image viewer errors, zoom/rotation, original export, signed URL expiry and safe cleanup.
- [ ] Delete acceptance differs from physical completion; no restore; no double-counted bytes.
- [ ] Category and MIME totals match active bytes; local cache cleanup does not affect cloud quota.
- [ ] Light/dark, English/Telugu/Hindi, large text, screen readers, tablet and landscape.
- [ ] All 20 design deliverables reviewed against original prompts; implementation and tests still pending.
