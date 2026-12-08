-- Seed discovery catalogs for Healora Phase 2 in Supabase PostgreSQL
-- Run after 001_phase1_phase2_schema.sql and 002_rls_policies.sql

INSERT INTO public.specialties (id, name, description, icon_name, is_popular, is_discovery_only, sort_order) VALUES
  ('spec-01', 'General Practice', 'Primary care & preventive wellness visits', 'stethoscope', TRUE, FALSE, 1),
  ('spec-02', 'Cardiology', 'Heart & cardiovascular health specialists', 'heartPulse', TRUE, FALSE, 2),
  ('spec-03', 'Dermatology', 'Skin, hair & dermatologic care', 'sparkles', TRUE, FALSE, 3),
  ('spec-04', 'Neurology', 'Brain, nerve & migraine care', 'brain', TRUE, FALSE, 4),
  ('spec-05', 'Orthopedics', 'Bone, joint & sports mobility care', 'bone', FALSE, FALSE, 5),
  ('spec-06', 'Dentistry', 'Preventive oral & dental care', 'smile', FALSE, FALSE, 6),
  ('spec-07', 'Ophthalmology', 'Eye & vision health examinations', 'eye', FALSE, FALSE, 7),
  ('spec-08', 'Pediatrics', 'Discovery directory (no child accounts in Phase 2)', 'baby', FALSE, TRUE, 8),
  ('spec-09', 'ENT', 'Ear, nose & throat evaluations', 'ear', FALSE, FALSE, 9),
  ('spec-10', 'Gynecology', 'Women preventive & reproductive health', 'heartHandshake', FALSE, FALSE, 10),
  ('spec-11', 'Psychiatry', 'Mental health & behavioral consultations', 'messageCircleHeart', TRUE, FALSE, 11),
  ('spec-12', 'Pulmonology', 'Respiratory & lung care', 'wind', FALSE, FALSE, 12),
  ('spec-13', 'Gastroenterology', 'Digestive wellness & gut health', 'activity', FALSE, FALSE, 13),
  ('spec-14', 'Urology', 'Urinary & kidney wellness specialists', 'droplets', FALSE, FALSE, 14),
  ('spec-15', 'Physiotherapy', 'Guided rehabilitation & movement therapy', 'dumbbell', FALSE, FALSE, 15)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.article_categories (id, name, slug) VALUES
  ('cat-01', 'Heart Health', 'heart-health'),
  ('cat-02', 'Sleep', 'sleep'),
  ('cat-03', 'Healthy Habits', 'healthy-habits'),
  ('cat-04', 'Fitness', 'fitness'),
  ('cat-05', 'Mental Well-being', 'mental-well-being'),
  ('cat-06', 'Preventive Care', 'preventive-care'),
  ('cat-07', 'Nutrition', 'nutrition'),
  ('cat-08', 'General Wellness', 'general-wellness')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.facilities (id, name, category, description, address, city, distance_km, rating, operating_hours, phone, services, specialties, amenities) VALUES
  ('fac-001', 'Healora Medical Centre', 'hospital', 'Full-service simulated multispecialty hospital with cardiology and digital imaging.', '410 Medical Pkwy, Suite 300, Austin, TX', 'Austin, TX', 1.2, 4.9, 'Open 24 Hours (Demo)', '(512) 555-0101 (Demo)', '["Emergency Triage", "Cardiology Clinic", "Digital Imaging"]', '["Cardiology", "General Practice", "Neurology"]', '["Wheelchair Accessible", "On-site Parking"]'),
  ('fac-002', 'Greenleaf Family Clinic', 'clinic', 'Neighborhood primary care and family wellness center.', '1250 Lamar Blvd, Suite 110, Austin, TX', 'Austin, TX', 2.4, 4.8, 'Mon-Sat 8:00 AM - 7:00 PM (Demo)', '(512) 555-0148 (Demo)', '["Annual Wellness Visits", "Immunizations"]', '["General Practice", "Pediatrics", "Dermatology"]', '["Free Parking", "Telehealth Rooms"]'),
  ('fac-003', 'Nova Diagnostics', 'diagnostic_center', 'Simulated laboratory and diagnostic imaging lab.', '780 Congress Ave, Floor 4, Austin, TX', 'Austin, TX', 3.1, 4.7, 'Mon-Fri 6:30 AM - 5:00 PM (Demo)', '(512) 555-0192 (Demo)', '["Comprehensive Blood Panels", "ECG"]', '["Cardiology", "General Practice"]', '["Same-Day Digital Reports"]')
ON CONFLICT (id) DO NOTHING;
