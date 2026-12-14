-- Healora (MediConnect) Phase 3 Schema & RLS Migration
-- Safe to run after 001_phase1_phase2_schema.sql, 002_rls_policies.sql, and 003_fastapi_backend_compat.sql.

-- 0. Extend profiles with token_version for session revocation
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS token_version INTEGER NOT NULL DEFAULT 1;

-- 1. Extend user_preferences with full Phase 3 typed preferences & version
ALTER TABLE public.user_preferences
  ADD COLUMN IF NOT EXISTS text_scale TEXT NOT NULL DEFAULT 'default',
  ADD COLUMN IF NOT EXISTS reduce_motion BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS language_code TEXT NOT NULL DEFAULT 'en',
  ADD COLUMN IF NOT EXISTS app_lock_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS auto_lock_timing TEXT NOT NULL DEFAULT 'immediately',
  ADD COLUMN IF NOT EXISTS notification_preferences JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS privacy_preferences JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS version INTEGER NOT NULL DEFAULT 1;

-- 2. Health Profile aggregate & normalized clinical sub-tables
CREATE TABLE IF NOT EXISTS public.health_profiles (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  height_cm DOUBLE PRECISION NULL,
  weight_kg DOUBLE PRECISION NULL,
  allergy_reporting_status TEXT NOT NULL DEFAULT 'not_provided',
  conditions_reporting_status TEXT NOT NULL DEFAULT 'not_provided',
  surgeries_reporting_status TEXT NOT NULL DEFAULT 'not_provided',
  family_reporting_status TEXT NOT NULL DEFAULT 'not_provided',
  lifestyle_notes TEXT NOT NULL DEFAULT '',
  version INTEGER NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.patient_allergies (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  allergen_name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Environmental',
  reaction TEXT NOT NULL DEFAULT 'Mild reaction',
  severity TEXT NOT NULL DEFAULT 'Mild',
  notes TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_patient_allergies_user ON public.patient_allergies(user_id);

CREATE TABLE IF NOT EXISTS public.patient_conditions (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  condition_name TEXT NOT NULL,
  reported_since TEXT NOT NULL DEFAULT '2024',
  status TEXT NOT NULL DEFAULT 'Ongoing',
  notes TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_patient_conditions_user ON public.patient_conditions(user_id);

CREATE TABLE IF NOT EXISTS public.patient_surgical_history (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  procedure_name TEXT NOT NULL,
  year TEXT NOT NULL DEFAULT '2020',
  hospital TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_patient_surgeries_user ON public.patient_surgical_history(user_id);

CREATE TABLE IF NOT EXISTS public.patient_family_history (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  condition_name TEXT NOT NULL,
  relationship TEXT NOT NULL DEFAULT 'Parent',
  notes TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_patient_family_history_user ON public.patient_family_history(user_id);

CREATE TABLE IF NOT EXISTS public.patient_lifestyle (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  physical_activity TEXT NOT NULL DEFAULT 'Prefer not to say',
  smoking_status TEXT NOT NULL DEFAULT 'Prefer not to say',
  alcohol_consumption TEXT NOT NULL DEFAULT 'Prefer not to say',
  dietary_preference TEXT NOT NULL DEFAULT 'Prefer not to say',
  average_sleep TEXT NOT NULL DEFAULT 'Prefer not to say',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Emergency Contacts (max 5 enforced at API + optional trigger; at most 1 primary per user)
CREATE TABLE IF NOT EXISTS public.emergency_contacts (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  relationship TEXT NOT NULL,
  phone_primary TEXT NOT NULL,
  phone_alternate TEXT NOT NULL DEFAULT '',
  email TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_emergency_contacts_user ON public.emergency_contacts(user_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_emergency_contacts_primary
  ON public.emergency_contacts(user_id) WHERE is_primary = TRUE;

-- 4. Saved Patient Addresses (max 5; at most 1 default per user)
CREATE TABLE IF NOT EXISTS public.patient_addresses (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Home',
  recipient_name TEXT NOT NULL DEFAULT '',
  house_building TEXT NOT NULL,
  street_road TEXT NOT NULL DEFAULT '',
  area_locality TEXT NOT NULL DEFAULT '',
  city TEXT NOT NULL,
  state_name TEXT NOT NULL DEFAULT '',
  country TEXT NOT NULL DEFAULT 'India',
  pincode TEXT NOT NULL,
  landmark TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '',
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_patient_addresses_user ON public.patient_addresses(user_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_patient_addresses_default
  ON public.patient_addresses(user_id) WHERE is_default = TRUE;

-- 5. Privacy Preference History, Data Exports, Account Deletion & Security Activity
CREATE TABLE IF NOT EXISTS public.privacy_preference_history (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  preference_key TEXT NOT NULL,
  title TEXT NOT NULL,
  enabled BOOLEAN NOT NULL,
  policy_version TEXT NOT NULL DEFAULT 'Policy v2.1',
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_privacy_history_user ON public.privacy_preference_history(user_id);

CREATE TABLE IF NOT EXISTS public.data_export_requests (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  format TEXT NOT NULL DEFAULT 'zip',
  format_label TEXT NOT NULL DEFAULT 'ZIP Archive',
  categories JSONB NOT NULL DEFAULT '[]'::jsonb,
  categories_count INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'ready',
  size_label TEXT NOT NULL DEFAULT '1.2 MB',
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
  downloaded_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_data_exports_user ON public.data_export_requests(user_id);

CREATE TABLE IF NOT EXISTS public.account_deletion_requests (
  id TEXT PRIMARY KEY,
  request_ref TEXT NOT NULL,
  user_id UUID NULL,
  reason TEXT NULL,
  feedback TEXT NULL,
  status TEXT NOT NULL DEFAULT 'completed',
  requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ NULL
);

CREATE TABLE IF NOT EXISTS public.account_deletion_steps (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES public.account_deletion_requests(id) ON DELETE CASCADE,
  step_key TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'completed',
  detail TEXT NOT NULL DEFAULT '',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.security_activity (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  event_type TEXT NOT NULL,
  description TEXT NOT NULL,
  device_label TEXT NOT NULL DEFAULT 'Healora Client',
  platform_label TEXT NOT NULL DEFAULT 'Mobile / Web',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_security_activity_user ON public.security_activity(user_id);

-- 6. Help Centre & Support Knowledge Base + Tickets + Feedback
CREATE TABLE IF NOT EXISTS public.help_categories (
  id TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  title TEXT NOT NULL,
  subtitle TEXT NOT NULL DEFAULT '',
  icon_name TEXT NOT NULL DEFAULT 'helpCircle',
  sort_order INTEGER NOT NULL DEFAULT 0,
  translations JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE IF NOT EXISTS public.help_articles (
  id TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  category_id TEXT NOT NULL REFERENCES public.help_categories(id) ON DELETE CASCADE,
  topic_label TEXT NOT NULL,
  title TEXT NOT NULL,
  summary TEXT NOT NULL,
  body TEXT NOT NULL,
  read_time TEXT NOT NULL DEFAULT '3 min read',
  updated_label TEXT NOT NULL DEFAULT '14 Dec 2026',
  content_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_popular BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.help_faqs (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL,
  topic_label TEXT NOT NULL,
  question TEXT NOT NULL,
  answer TEXT NOT NULL,
  translations JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_popular BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS public.help_faq_feedback (
  id TEXT PRIMARY KEY,
  faq_id TEXT NOT NULL REFERENCES public.help_faqs(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  helpful BOOLEAN NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_help_faq_feedback_user UNIQUE (faq_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.help_article_feedback (
  id TEXT PRIMARY KEY,
  article_id TEXT NOT NULL,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  helpful BOOLEAN NOT NULL,
  reasons JSONB NOT NULL DEFAULT '[]'::jsonb,
  comment TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_help_article_feedback_user UNIQUE (article_id, user_id)
);

ALTER TABLE public.support_tickets
  ADD COLUMN IF NOT EXISTS ticket_ref TEXT NULL,
  ADD COLUMN IF NOT EXISTS issue_type TEXT NOT NULL DEFAULT 'General Inquiry',
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'Open',
  ADD COLUMN IF NOT EXISTS last_snippet TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS unread_replies INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS attachment_count INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS device_info JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS rating INTEGER NULL,
  ADD COLUMN IF NOT EXISTS rating_comment TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS idempotency_key TEXT NULL,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE IF NOT EXISTS public.support_ticket_messages (
  id TEXT PRIMARY KEY,
  ticket_id TEXT NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  sender TEXT NOT NULL DEFAULT 'patient',
  body TEXT NOT NULL,
  attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_new BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_support_ticket_messages_ticket ON public.support_ticket_messages(ticket_id);

CREATE TABLE IF NOT EXISTS public.support_ticket_activities (
  id TEXT PRIMARY KEY,
  ticket_id TEXT NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  subtitle TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_support_ticket_activities_ticket ON public.support_ticket_activities(ticket_id);

CREATE TABLE IF NOT EXISTS public.app_feedback (
  id TEXT PRIMARY KEY,
  feedback_ref TEXT NOT NULL,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  experience_rating INTEGER NULL,
  feedback_type TEXT NOT NULL,
  module_name TEXT NOT NULL DEFAULT '',
  subject TEXT NOT NULL DEFAULT '',
  details TEXT NOT NULL,
  allow_follow_up BOOLEAN NOT NULL DEFAULT FALSE,
  include_technical_info BOOLEAN NOT NULL DEFAULT FALSE,
  device_info JSONB NOT NULL DEFAULT '{}'::jsonb,
  screenshots JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_app_feedback_user ON public.app_feedback(user_id);

-- 7. Row Level Security for all Phase 3 tables
ALTER TABLE public.health_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_allergies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_conditions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_surgical_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_family_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_lifestyle ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emergency_contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.patient_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.privacy_preference_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.data_export_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.security_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.help_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.help_articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.help_faqs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.help_faq_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.help_article_feedback ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_ticket_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_ticket_activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_feedback ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "health_profiles_all_own" ON public.health_profiles;
CREATE POLICY "health_profiles_all_own" ON public.health_profiles
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_allergies_all_own" ON public.patient_allergies;
CREATE POLICY "patient_allergies_all_own" ON public.patient_allergies
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_conditions_all_own" ON public.patient_conditions;
CREATE POLICY "patient_conditions_all_own" ON public.patient_conditions
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_surgical_history_all_own" ON public.patient_surgical_history;
CREATE POLICY "patient_surgical_history_all_own" ON public.patient_surgical_history
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_family_history_all_own" ON public.patient_family_history;
CREATE POLICY "patient_family_history_all_own" ON public.patient_family_history
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_lifestyle_all_own" ON public.patient_lifestyle;
CREATE POLICY "patient_lifestyle_all_own" ON public.patient_lifestyle
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "emergency_contacts_all_own" ON public.emergency_contacts;
CREATE POLICY "emergency_contacts_all_own" ON public.emergency_contacts
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "patient_addresses_all_own" ON public.patient_addresses;
CREATE POLICY "patient_addresses_all_own" ON public.patient_addresses
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "privacy_preference_history_all_own" ON public.privacy_preference_history;
CREATE POLICY "privacy_preference_history_all_own" ON public.privacy_preference_history
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "data_export_requests_all_own" ON public.data_export_requests;
CREATE POLICY "data_export_requests_all_own" ON public.data_export_requests
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "security_activity_select_own" ON public.security_activity;
CREATE POLICY "security_activity_select_own" ON public.security_activity
  FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "help_categories_public_read" ON public.help_categories;
CREATE POLICY "help_categories_public_read" ON public.help_categories
  FOR SELECT USING (true);
DROP POLICY IF EXISTS "help_articles_public_read" ON public.help_articles;
CREATE POLICY "help_articles_public_read" ON public.help_articles
  FOR SELECT USING (true);
DROP POLICY IF EXISTS "help_faqs_public_read" ON public.help_faqs;
CREATE POLICY "help_faqs_public_read" ON public.help_faqs
  FOR SELECT USING (true);
DROP POLICY IF EXISTS "help_faq_feedback_all_own" ON public.help_faq_feedback;
CREATE POLICY "help_faq_feedback_all_own" ON public.help_faq_feedback
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "help_article_feedback_all_own" ON public.help_article_feedback;
CREATE POLICY "help_article_feedback_all_own" ON public.help_article_feedback
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "support_ticket_messages_all_own" ON public.support_ticket_messages;
CREATE POLICY "support_ticket_messages_all_own" ON public.support_ticket_messages
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "support_ticket_activities_select_own" ON public.support_ticket_activities;
CREATE POLICY "support_ticket_activities_select_own" ON public.support_ticket_activities
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.support_tickets t
      WHERE t.id = ticket_id AND t.user_id = auth.uid()
    )
  );
DROP POLICY IF EXISTS "app_feedback_all_own" ON public.app_feedback;
CREATE POLICY "app_feedback_all_own" ON public.app_feedback
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
