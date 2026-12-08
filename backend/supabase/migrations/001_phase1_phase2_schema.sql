-- Healora (MediConnect) Phase 1 & Phase 2 Supabase PostgreSQL Schema
-- Portfolio & demonstration healthcare platform

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Shared updated_at trigger
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- Phase 1: Profiles (linked to auth.users.id in Supabase)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) >= 2),
  email TEXT NOT NULL UNIQUE,
  phone TEXT NOT NULL DEFAULT '',
  date_of_birth DATE NULL,
  gender TEXT NULL,
  blood_group TEXT NOT NULL DEFAULT 'O+',
  allergies JSONB NOT NULL DEFAULT '[]'::jsonb,
  avatar_url TEXT NULL,
  is_email_verified BOOLEAN NOT NULL DEFAULT FALSE,
  is_profile_completed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.family_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  relationship TEXT NOT NULL,
  blood_group TEXT NOT NULL DEFAULT 'O+',
  age INTEGER NULL CHECK (age IS NULL OR (age >= 0 AND age <= 130)),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_family_members_user ON public.family_members(user_id);

-- Phase 2: Discovery Catalogs
CREATE TABLE IF NOT EXISTS public.specialties (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  description TEXT NOT NULL,
  icon_name TEXT NOT NULL,
  is_popular BOOLEAN NOT NULL DEFAULT FALSE,
  is_discovery_only BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS public.doctors (
  id TEXT PRIMARY KEY,
  full_name TEXT NOT NULL,
  specialty TEXT NOT NULL,
  clinic_name TEXT NOT NULL,
  clinic_address TEXT NOT NULL,
  experience_years INTEGER NOT NULL CHECK (experience_years >= 0),
  rating NUMERIC(3,2) NOT NULL CHECK (rating >= 0 AND rating <= 5),
  review_count INTEGER NOT NULL DEFAULT 0,
  consultation_fee NUMERIC(8,2) NOT NULL CHECK (consultation_fee >= 0),
  supports_telehealth BOOLEAN NOT NULL DEFAULT TRUE,
  bio TEXT NOT NULL,
  credentials JSONB NOT NULL DEFAULT '[]'::jsonb,
  languages JSONB NOT NULL DEFAULT '[]'::jsonb,
  available_slots JSONB NOT NULL DEFAULT '[]'::jsonb
);
CREATE INDEX IF NOT EXISTS idx_doctors_specialty ON public.doctors(specialty);

CREATE TABLE IF NOT EXISTS public.doctor_specialties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id TEXT NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  specialty_id TEXT NOT NULL REFERENCES public.specialties(id) ON DELETE CASCADE,
  UNIQUE (doctor_id, specialty_id)
);

CREATE TABLE IF NOT EXISTS public.facilities (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  category TEXT NOT NULL,
  description TEXT NOT NULL,
  address TEXT NOT NULL,
  city TEXT NOT NULL,
  distance_km NUMERIC(6,2) NOT NULL CHECK (distance_km >= 0),
  rating NUMERIC(3,2) NOT NULL CHECK (rating >= 0 AND rating <= 5),
  operating_hours TEXT NOT NULL,
  phone TEXT NOT NULL,
  services JSONB NOT NULL DEFAULT '[]'::jsonb,
  specialties JSONB NOT NULL DEFAULT '[]'::jsonb,
  amenities JSONB NOT NULL DEFAULT '[]'::jsonb
);
CREATE INDEX IF NOT EXISTS idx_facilities_city_category ON public.facilities(city, category);

CREATE TABLE IF NOT EXISTS public.facility_doctors (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id TEXT NOT NULL REFERENCES public.facilities(id) ON DELETE CASCADE,
  doctor_id TEXT NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  UNIQUE (facility_id, doctor_id)
);

CREATE TABLE IF NOT EXISTS public.facility_specialties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id TEXT NOT NULL REFERENCES public.facilities(id) ON DELETE CASCADE,
  specialty_id TEXT NOT NULL REFERENCES public.specialties(id) ON DELETE CASCADE,
  UNIQUE (facility_id, specialty_id)
);

-- Phase 2: Patient Notifications
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  category TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  read_at TIMESTAMPTZ NULL,
  action_route TEXT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread_created
  ON public.notifications(user_id, is_read, created_at DESC);

-- Phase 2: Self-Reported Health Overview Readings
CREATE TABLE IF NOT EXISTS public.health_readings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  metric_type TEXT NOT NULL CHECK (
    metric_type IN ('heart_rate', 'blood_pressure', 'weight', 'blood_oxygen', 'temperature', 'glucose')
  ),
  unit TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'self_reported',
  value NUMERIC(8,2) NOT NULL CHECK (value > 0),
  secondary_value NUMERIC(8,2) NULL CHECK (secondary_value IS NULL OR secondary_value > 0),
  measurement_context TEXT NULL,
  notes TEXT NULL,
  measured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_health_readings_user_metric_measured
  ON public.health_readings(user_id, metric_type, measured_at DESC);

CREATE TRIGGER trg_health_readings_updated_at
  BEFORE UPDATE ON public.health_readings
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Phase 2: Health Tips & Educational Articles
CREATE TABLE IF NOT EXISTS public.article_categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  slug TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS public.articles (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL REFERENCES public.article_categories(id) ON DELETE RESTRICT,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  summary TEXT NOT NULL,
  content TEXT NOT NULL,
  cover_image_url TEXT NULL,
  author_name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'published' CHECK (status IN ('draft', 'published', 'archived')),
  reading_time_minutes INTEGER NOT NULL CHECK (reading_time_minutes > 0),
  is_featured BOOLEAN NOT NULL DEFAULT FALSE,
  published_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_articles_status_published
  ON public.articles(status, published_at DESC);

CREATE TRIGGER trg_articles_updated_at
  BEFORE UPDATE ON public.articles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.article_bookmarks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  article_id TEXT NOT NULL REFERENCES public.articles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, article_id)
);
CREATE INDEX IF NOT EXISTS idx_article_bookmarks_user
  ON public.article_bookmarks(user_id, created_at DESC);

-- Phase 2: User Preferences & Phase 1/2 Audit Logs
CREATE TABLE IF NOT EXISTS public.user_preferences (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  theme_mode TEXT NOT NULL DEFAULT 'light',
  selected_city TEXT NOT NULL DEFAULT 'Austin, TX',
  appointment_reminders BOOLEAN NOT NULL DEFAULT TRUE,
  medication_reminders BOOLEAN NOT NULL DEFAULT TRUE,
  recent_searches JSONB NOT NULL DEFAULT '[]'::jsonb,
  recent_quick_actions JSONB NOT NULL DEFAULT '[]'::jsonb,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_user_preferences_updated_at
  BEFORE UPDATE ON public.user_preferences
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NULL,
  action TEXT NOT NULL,
  resource_type TEXT NOT NULL,
  resource_id TEXT NULL,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_audit_logs_user_time ON public.audit_logs(user_id, occurred_at DESC);
