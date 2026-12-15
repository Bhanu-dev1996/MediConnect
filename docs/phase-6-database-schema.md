# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## Logical schema (not executable migration)
| Table | Fields / constraints |
|---|---|
| record_categories | id UUID PK, slug unique, name, description, icon_key, sort_order, is_active, created_at |
| medical_records | id UUID PK, user_id FK, category_id FK, title varchar150, record_date DATE, doctor_name/facility_name varchar150 nullable, notes, tags text[], status active/deletion_pending, is_demo, version, timestamps |
| medical_record_attachments | id UUID PK, record_id FK, storage_path unique, original_filename, mime_type, file_size_bytes bigint, checksum_sha256, sort_order, created_at |
| record_upload_sessions | id UUID PK, user_id, client_submission_id, record_id nullable unique, expected_attachment_count, status, reserved_bytes, cleanup_status, expires_at, timestamps; unique user_id/client_submission_id |
| record_upload_files | id UUID PK, session_id FK, client_attachment_id, file_name, mime_type, file_size_bytes, storage_path, checksum_sha256, display_order, status, created_at; unique session/client_attachment_id and session/checksum |
| medical_record_deletion_requests | proposed id, user_id, record_id reference or tombstone ID, status, requested_at, updated_at, idempotency key |
| medical_record_deletion_files | proposed id, request_id, storage_path, file_size_bytes, cleanup status, retry metadata, confirmed deletion timestamp |
| patient_storage_quotas | user_id PK, quota_bytes default 250000000, active_bytes, pending_cleanup_bytes, staged_bytes, reserved_bytes, version, last_reconciled_at, timestamps; nonnegative counters |

## Storage and transactions
Private bucket path `medical-records/users/{user_id}/uploads/{upload_session_id}/{attachment_uuid}.ext`; stable after finalize. RLS owner-scoped reads, backend-controlled mutations. Service role never in client. Index active records by user/category/date/created_at; attachments by record_id/sort_order; optional GIN tags and trigram metadata indexes.

Physical usage = active + staged + pending cleanup. Allocated = physical + reserved. Available = max(0, quota - allocated). Lock quota row before reservation. Transfer reservation to staged bytes as files arrive; finalize transfers staged to active; cancel/delete transfers physical bytes to pending; release only confirmed physical cleanup. Durable idempotent jobs, reconciliation with active operations, no automatic orphan deletion without ownership/reference checks. Expired sessions release eligible reservations and retain physical bytes until cleanup.

## Migration review
Deletion table fields above are proposed logical fields; verify original P6-19 contract. Add quota reservation fields and cleanup states to existing upload schema. Do not create duplicate tables or counters. Reconcile physical objects before trusting initial counters.
