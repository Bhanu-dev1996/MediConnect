-- Healora (MediConnect) Supabase Row-Level Security (RLS) Policies
-- Patient-specific data is strictly isolated to auth.uid() = user_id (or id for profiles).
-- Published discovery data is readable by authenticated users; writes require service_role.

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.family_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.health_readings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.article_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.specialties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.doctors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.doctor_specialties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.facilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.facility_doctors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.facility_specialties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.article_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.articles ENABLE ROW LEVEL SECURITY;

-- Profiles
CREATE POLICY "profiles_select_own" ON public.profiles
  FOR SELECT USING (auth.uid() = id);
CREATE POLICY "profiles_insert_own" ON public.profiles
  FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

-- Family members
CREATE POLICY "family_members_all_own" ON public.family_members
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- User preferences
CREATE POLICY "preferences_all_own" ON public.user_preferences
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Notifications
CREATE POLICY "notifications_all_own" ON public.notifications
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Health readings
CREATE POLICY "health_readings_all_own" ON public.health_readings
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Article bookmarks
CREATE POLICY "article_bookmarks_all_own" ON public.article_bookmarks
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Audit logs (read own only; inserts performed by backend service_role)
CREATE POLICY "audit_logs_select_own" ON public.audit_logs
  FOR SELECT USING (auth.uid() = user_id);

-- Discovery tables: authenticated read-only
CREATE POLICY "specialties_read_auth" ON public.specialties
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "doctors_read_auth" ON public.doctors
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "doctor_specialties_read_auth" ON public.doctor_specialties
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "facilities_read_auth" ON public.facilities
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "facility_doctors_read_auth" ON public.facility_doctors
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "facility_specialties_read_auth" ON public.facility_specialties
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "article_categories_read_auth" ON public.article_categories
  FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "articles_read_published_auth" ON public.articles
  FOR SELECT TO authenticated USING (status = 'published');
