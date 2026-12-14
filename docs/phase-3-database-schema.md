# Healora — Phase 3: Profile, Settings & Support

Portfolio demonstration only. Flutter/Dart, Riverpod, GoRouter, Dio, FastAPI, Supabase Auth/PostgreSQL/Storage. Use fictional data. No real clinical services or support agents.

This is a consolidated specification, not a verbatim archive or tested implementation. P3-23–26 are reconstructed proposals because their full earlier prompts are not visible.

## Logical schema (not executable migrations)
All private rows have owner UUID referencing auth.users unless a deletion retention design explicitly requires otherwise. UUID PKs and timestamps by default.

- **profiles**:  full_name, date_of_birth, gender, phone, phone_verified, preferred_contact, avatar_path, avatar_version, account_status, deletion_requested_at
- **health_profiles**:  unique user_id, blood_group, height_cm, height_measured_at, reporting statuses, notes, version
- **patient_allergies**:  health_profile_id, name, category, severity, reaction, notes
- **patient_conditions**:  health_profile_id, name, status, onset, notes
- **patient_surgical_history**:  health_profile_id, procedure, date, facility, notes
- **patient_family_history**:  health_profile_id, relationship, condition, notes
- **patient_lifestyle**:  health_profile_id unique, activity, smoking, alcohol, diet, sleep_hours
- **emergency_contacts**:  name, relationship, phone_number, alternate_phone, email, notes, is_primary, permission_acknowledged_at, version
- **patient_addresses**:  type, label, recipient, address lines, locality, city, state, postal_code, country_code, landmark, phone, is_default, version
- **user_preferences**:  user_id PK, notification_preferences JSONB, communication_preferences JSONB, privacy_preferences JSONB, version
- **privacy_preference_history**:  key, previous_value, new_value, policy_version, changed_at
- **data_export_requests**:  categories, format, status, storage_path, size, expiry, error_code
- **account_deletion_requests**:  nullable user_id, idempotency_key, status, reason, retry_count, next_retry_at, completed_at
- **account_deletion_steps**:  request_id, step_name, status, attempt_count, error_code
- **help_categories**:  slug, icon, sort_order, publication and feature flags
- **help_articles**:  category_id, slug, cover_path, reading_time, publication and feature flags
- **help_faqs**:  category_id, related_article_id, slug, publication and feature flags
- **help_category_translations**:  category_id, locale, name, description
- **help_article_translations**:  article_id, locale, title, summary, content_blocks JSONB, content_version, reviewed_at
- **help_faq_translations**:  faq_id, locale, question, answer, keywords
- **help_faq_feedback**:  faq_id, is_helpful
- **help_article_feedback**:  article_id, is_helpful, reason, comment
- **support_tickets (proposed)**:  reference, category, subject, status, idempotency_key
- **support_ticket_messages (proposed)**:  ticket_id, sender_type, body
- **support_ticket_attachments (proposed)**:  message_id, private storage_path, mime_type, size
- **app_feedback (proposed)**:  category, rating nullable, description
- **security_activity (optional)**:  event_type, event_status, description_key

## Constraints and policies
- Partial unique indexes for primary contact and default address per owner; unique normalized contact phone per owner. Enforce limits transactionally.
- Unique translation parent+locale; unique vote user+FAQ/article; unique deletion request+step; owner-scoped idempotency.
- RLS owner-only reads; trusted backend mutations for protected fields and support status. Child ownership checked through parent. Restrict deletion-pending accounts even with unexpired JWT.
- Private avatar, export and ticket attachment buckets; authorized signed URLs, content validation and orphan cleanup.
- Do not store credentials or tokens in application tables. Device theme/language stored locally.
