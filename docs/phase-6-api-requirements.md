# Healora — Phase 6: Medical Records & Documents

Portfolio only; fictional data. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Consolidated implementation specification, not verbatim prompts or tested code. P6-07–12 and P6-16–19 are condensed/reconstructed from available workflow context; verify against original prompts before implementation.

## API conventions
Prefix `/api/v1/records`. JWT owner validation; private no-store responses; no sensitive logs. 401 auth, generic 404 ownership/not found, 409 conflict/quota, 422 validation, 429 rate limit, 503 unavailable. UUID identifiers, UTC timestamps, date-only medical date.

| Method | Relative endpoint | Contract |
|---|---|---|
| GET | /dashboard | summary, categories, recent records, storage |
| GET | /summary | active record/attachment counts and bytes |
| GET | /categories | all nine categories, counts, descriptions, icon keys |
| GET | / | collection, page/limit, sort, category/MIME filters |
| POST | /search | query, filters, scope, sort, cursor, limit; items and next_cursor |
| POST | /search/suggestions | query, scoped suggestions |
| GET | /filter-options | supported filters |
| POST | /filter-options/search | type, query, cursor, limit |
| POST | /filter-count | query, scope, filters; matching_count |
| GET | /upload-config | limits, MIME types, expiry |
| POST | /upload-sessions | client_submission_id, expected_attachment_count, proposed expected_total_bytes for reservation |
| GET | /upload-sessions | incomplete sessions |
| GET | /upload-sessions/{id} | status, staged attachments, record_id |
| POST | /upload-sessions/{id}/attachments | multipart file, client_attachment_id, display_order |
| DELETE | /upload-sessions/{id}/attachments/{attachmentId} | remove staged attachment, track cleanup |
| POST | /upload-sessions/{id}/finalize | metadata, ordered attachment_ids; idempotent publish |
| DELETE | /upload-sessions/{id} | cancel eligible session, 202 cleanup pending |
| GET | /{recordId} | full metadata, ordered attachments, version |
| PATCH | /{recordId} | changed metadata, expected_version; null clears optional fields |
| POST | /{recordId}/attachments/{attachmentId}/access | purpose view/download/share; short-lived URL |
| DELETE | /{recordId} | idempotent deletion acceptance, 202 |
| GET | /deletions/{requestId} | cleanup status and remaining bytes |
| GET | /storage/summary | quota and counters |
| GET | /storage/breakdown | group_by category/file_type, include_empty |
| GET | /storage/documents | sort, MIME, size bounds, cursor, limit |
| POST | /storage/documents/search | private filename/title search |
| GET | /storage/pending-cleanup | deletion requests and remaining bytes |

Timeline may reuse collection/search with medical-date ordering; dedicated endpoint not confirmed. Share/download use attachment access and native device actions, not public share links.

## Example storage summary
```json
{"quota_bytes":250000000,"used_bytes":24000000,"active_document_bytes":15800000,"pending_cleanup_bytes":8200000,"staged_upload_bytes":0,"reserved_bytes":0,"allocated_bytes":24000000,"available_bytes":226000000,"usage_percentage":9.6,"allocated_percentage":9.6,"storage_status":"normal","active_record_count":5,"active_attachment_count":7,"pending_deletion_count":1,"incomplete_upload_count":0}
```
## Record contract
Record: id, title, category {slug,name,icon_key}, record_date, doctor_name, facility_name, notes, tags, attachment_count, total_size_bytes, file_types, attachments, status, is_demo, version, created_at, updated_at. Attachment: id, original_filename, mime_type, file_size_bytes, sort_order. Access response: attachment_id, original_filename, mime_type, file_size_bytes, access_url, expires_in, expires_at. Verify owner, active status and attachment relationship on each request. Purpose is descriptive, not a technical restriction on signed URL.
