# 10 — Database Design

While MediConnect v1 runs on repository-isolated local/mock data sources (with `Hive` + `SharedPreferences` for local caching and `Flutter Secure Storage` for tokens), this relational schema defines the target **Supabase PostgreSQL** persistence model accessed via **Python FastAPI**.

## 1. Entity-Relationship Diagram

```mermaid
erDiagram
    PATIENTS ||--o{ APPOINTMENTS : books
    DOCTORS ||--o{ APPOINTMENTS : conducts
    DOCTORS ||--o{ DOCTOR_SLOTS : offers
    PATIENTS ||--o{ MEDICAL_RECORDS : owns
    DOCTORS ||--o{ MEDICAL_RECORDS : authors
    PATIENTS ||--o{ PRESCRIPTIONS : receives
    DOCTORS ||--o{ PRESCRIPTIONS : prescribes
    APPOINTMENTS ||--o{ CONSULTATION_MESSAGES : contains
    PATIENTS ||--o{ AUDIT_LOGS : triggers

    PATIENTS {
        uuid id PK
        string full_name
        string email UK
        date date_of_birth
        string phone
        string blood_group
        text allergies
        timestamp created_at
    }

    DOCTORS {
        uuid id PK
        string full_name
        string specialty
        string clinic_name
        string clinic_address
        int experience_years
        decimal rating
        int review_count
        decimal consultation_fee
        boolean supports_telehealth
        text bio
    }

    DOCTOR_SLOTS {
        uuid id PK
        uuid doctor_id FK
        timestamp start_time
        boolean is_booked
    }

    APPOINTMENTS {
        uuid id PK
        uuid patient_id FK
        uuid doctor_id FK
        timestamp scheduled_at
        string visit_type
        string status
        text reason
        decimal fee_amount
        timestamp created_at
        timestamp updated_at
    }

    MEDICAL_RECORDS {
        uuid id PK
        uuid patient_id FK
        uuid doctor_id FK
        string category
        string title
        string provider_name
        string facility_name
        date recorded_date
        text summary
        jsonb findings_json
        string attachment_label
        timestamp created_at
    }

    PRESCRIPTIONS {
        uuid id PK
        uuid patient_id FK
        uuid doctor_id FK
        string medication_name
        string dosage
        string frequency
        string instructions
        int refills_remaining
        string status
        date issued_date
        date expiry_date
    }

    CONSULTATION_MESSAGES {
        uuid id PK
        uuid appointment_id FK
        string sender_role
        string sender_name
        text content
        timestamp sent_at
    }

    AUDIT_LOGS {
        uuid id PK
        uuid actor_id
        string actor_role
        string action
        string resource_type
        uuid resource_id
        timestamp occurred_at
    }
```

## 2. Key Indexes & Constraints
- `UNIQUE (doctor_id, scheduled_at)` on `APPOINTMENTS` WHERE `status IN ('confirmed', 'in_progress')` — enforces double-booking protection at the database level.
- `INDEX idx_records_patient_date ON MEDICAL_RECORDS (patient_id, recorded_date DESC)`.
- `INDEX idx_rx_patient_status ON PRESCRIPTIONS (patient_id, status)`.
- `INDEX idx_messages_appt_time ON CONSULTATION_MESSAGES (appointment_id, sent_at ASC)`.

## 3. Phase 1 & Phase 2 Implemented SQL Migrations
Production Supabase PostgreSQL DDL and Row-Level Security (RLS) migrations are implemented in:
- [001_phase1_phase2_schema.sql](file:///e:/flutter_projects/MediConnect/backend/supabase/migrations/001_phase1_phase2_schema.sql): `profiles`, `family_members`, `specialties`, `doctors`, `doctor_specialties`, `facilities`, `facility_doctors`, `facility_specialties`, `notifications`, `health_readings`, `article_categories`, `articles`, `article_bookmarks`, `user_preferences`, and `audit_logs`, with `set_updated_at()` triggers and composite indexes.
- [002_rls_policies.sql](file:///e:/flutter_projects/MediConnect/backend/supabase/migrations/002_rls_policies.sql): Strict `auth.uid() = user_id` (or `id` on `profiles`) isolation for patient-owned records, and authenticated read-only access for discovery tables.
- [seed.sql](file:///e:/flutter_projects/MediConnect/backend/supabase/seed.sql): Curated demo specialties, facilities, and wellness article categories.

## 4. Compliance Note
All tables containing PHI (`PATIENTS`, `APPOINTMENTS`, `MEDICAL_RECORDS`, `PRESCRIPTIONS`, `CONSULTATION_MESSAGES`) require AES-256 encryption at rest, column/row-level access controls, and immutable `AUDIT_LOGS` retention in production.
