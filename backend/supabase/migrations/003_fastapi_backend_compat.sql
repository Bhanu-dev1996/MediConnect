-- Compatibility patch when running the standalone FastAPI auth + SQLAlchemy backend
-- against the Supabase schema created by 001_phase1_phase2_schema.sql.
-- Safe to run multiple times (idempotent).

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_id_fkey;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS password_hash TEXT NOT NULL DEFAULT '';

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS verification_otp TEXT NULL;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS recovery_token TEXT NULL;

ALTER TABLE public.profiles
  ALTER COLUMN date_of_birth TYPE TEXT USING date_of_birth::TEXT;
