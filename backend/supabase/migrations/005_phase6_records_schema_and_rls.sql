-- Phase 6: Medical Records & Documents Schema & Row Level Security
-- Safe to run multiple times (idempotent).

-- 1. Extend existing medical_records table with Phase 6 metadata & optimistic locking
ALTER TABLE public.medical_records
  ADD COLUMN IF NOT EXISTS notes TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS tags JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS is_demo BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS version INTEGER NOT NULL DEFAULT 1;

CREATE INDEX IF NOT EXISTS idx_medical_records_user_status_date
  ON public.medical_records(user_id, status, recorded_date DESC);

-- 2. Canonical record categories lookup
CREATE TABLE IF NOT EXISTS public.record_categories (
  id TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  icon_key TEXT NOT NULL DEFAULT 'fileText',
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Ordered attachments linked to medical records
CREATE TABLE IF NOT EXISTS public.medical_record_attachments (
  id TEXT PRIMARY KEY,
  record_id TEXT NOT NULL REFERENCES public.medical_records(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  storage_path TEXT UNIQUE NOT NULL,
  original_filename TEXT NOT NULL,
  mime_type TEXT NOT NULL DEFAULT 'application/pdf',
  file_size_bytes BIGINT NOT NULL DEFAULT 0,
  checksum_sha256 TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_record_attachments_record_sort
  ON public.medical_record_attachments(record_id, sort_order);

-- 4. Durable upload sessions & staged files
CREATE TABLE IF NOT EXISTS public.record_upload_sessions (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  client_submission_id TEXT NOT NULL,
  record_id TEXT NULL,
  expected_attachment_count INTEGER NOT NULL DEFAULT 1,
  status TEXT NOT NULL DEFAULT 'created',
  reserved_bytes BIGINT NOT NULL DEFAULT 0,
  cleanup_status TEXT NOT NULL DEFAULT 'none',
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_upload_session_client UNIQUE (user_id, client_submission_id)
);
CREATE INDEX IF NOT EXISTS idx_upload_sessions_user_status
  ON public.record_upload_sessions(user_id, status);

CREATE TABLE IF NOT EXISTS public.record_upload_files (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES public.record_upload_sessions(id) ON DELETE CASCADE,
  client_attachment_id TEXT NOT NULL,
  file_name TEXT NOT NULL,
  mime_type TEXT NOT NULL,
  file_size_bytes BIGINT NOT NULL DEFAULT 0,
  storage_path TEXT NOT NULL,
  checksum_sha256 TEXT NOT NULL DEFAULT '',
  display_order INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'staged',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_upload_file_client UNIQUE (session_id, client_attachment_id)
);
CREATE INDEX IF NOT EXISTS idx_upload_files_session
  ON public.record_upload_files(session_id, display_order);

-- 5. Async record deletion & background storage cleanup tracking
CREATE TABLE IF NOT EXISTS public.medical_record_deletion_requests (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  record_id TEXT NOT NULL,
  record_title TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'pending',
  idempotency_key TEXT NULL,
  staged_documents INTEGER NOT NULL DEFAULT 0,
  deleted_documents INTEGER NOT NULL DEFAULT 0,
  remaining_documents INTEGER NOT NULL DEFAULT 0,
  staged_bytes BIGINT NOT NULL DEFAULT 0,
  released_bytes BIGINT NOT NULL DEFAULT 0,
  remaining_bytes BIGINT NOT NULL DEFAULT 0,
  requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ NULL
);
CREATE INDEX IF NOT EXISTS idx_record_deletions_user_status
  ON public.medical_record_deletion_requests(user_id, status);

CREATE TABLE IF NOT EXISTS public.medical_record_deletion_files (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES public.medical_record_deletion_requests(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  file_name TEXT NOT NULL,
  file_size_bytes BIGINT NOT NULL DEFAULT 0,
  cleanup_status TEXT NOT NULL DEFAULT 'pending',
  retry_count INTEGER NOT NULL DEFAULT 0,
  confirmed_deleted_at TIMESTAMPTZ NULL
);

-- 6. Per-patient cloud storage quota counters
CREATE TABLE IF NOT EXISTS public.patient_storage_quotas (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  quota_bytes BIGINT NOT NULL DEFAULT 250000000,
  active_bytes BIGINT NOT NULL DEFAULT 0,
  pending_cleanup_bytes BIGINT NOT NULL DEFAULT 0,
  staged_bytes BIGINT NOT NULL DEFAULT 0,
  reserved_bytes BIGINT NOT NULL DEFAULT 0,
  version INTEGER NOT NULL DEFAULT 1,
  last_reconciled_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Row Level Security policies
ALTER TABLE public.record_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.medical_record_attachments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.record_upload_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.record_upload_files ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.medical_record_deletion_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.medical_record_deletion_files ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_storage_quotas ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "record_categories_public_read" ON public.record_categories;
CREATE POLICY "record_categories_public_read" ON public.record_categories
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "medical_record_attachments_all_own" ON public.medical_record_attachments;
CREATE POLICY "medical_record_attachments_all_own" ON public.medical_record_attachments
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "record_upload_sessions_all_own" ON public.record_upload_sessions;
CREATE POLICY "record_upload_sessions_all_own" ON public.record_upload_sessions
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "record_upload_files_all_own" ON public.record_upload_files;
CREATE POLICY "record_upload_files_all_own" ON public.record_upload_files
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.record_upload_sessions s
      WHERE s.id = session_id AND s.user_id = auth.uid()
    )
  ) WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.record_upload_sessions s
      WHERE s.id = session_id AND s.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "medical_record_deletion_requests_all_own" ON public.medical_record_deletion_requests;
CREATE POLICY "medical_record_deletion_requests_all_own" ON public.medical_record_deletion_requests
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "medical_record_deletion_files_select_own" ON public.medical_record_deletion_files;
CREATE POLICY "medical_record_deletion_files_select_own" ON public.medical_record_deletion_files
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.medical_record_deletion_requests r
      WHERE r.id = request_id AND r.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "patient_storage_quotas_all_own" ON public.patient_storage_quotas;
CREATE POLICY "patient_storage_quotas_all_own" ON public.patient_storage_quotas
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
